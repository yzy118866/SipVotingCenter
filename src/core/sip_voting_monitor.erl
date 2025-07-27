-module(sip_voting_monitor).
-behaviour(gen_server).

-export([start_link/0, start_monitor/0, stop_monitor/0, health_check/0, verify_consistency/0]).
-export([log_metric/2, get_metrics/0, generate_monitor_report/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include_lib("nkserver/include/nkserver_module.hrl").

-define(CHECK_INTERVAL, 60000).

-record(state, {
    timer_ref :: reference() | undefined,
    interval :: integer()
}).

-record(metric, {key :: string(), value :: integer(), timestamp :: string()}).

%% API

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec start_monitor() -> ok.
start_monitor() ->
    gen_server:cast(?MODULE, start_monitor).

-spec stop_monitor() -> ok.
stop_monitor() ->
    gen_server:cast(?MODULE, stop_monitor).

-spec health_check() -> {ok, [{node(), pong | pang}]} | {error, term()}.
health_check() ->
    try
        Nodes = [node() | nodes()],
        Results = [{Node, net_adm:ping(Node)} || Node <- Nodes],
        log_info("Health check results: ~p", [Results]),
        {ok, Results}
    catch
        _:Error ->
            log_error("Health check failed: ~p", [Error]),
            {error, Error}
    end.

-spec verify_consistency() -> {ok, boolean()} | {error, term()}.
verify_consistency() ->
    try
        F = fun() ->
            LocalData = sip_voting_db:get_all_data(),
            Nodes = [node() | nodes()],
            {RemoteResults, BadNodes} = rpc:multicall(Nodes, sip_voting_db, get_all_data, []),
            case BadNodes of
                [] -> ok;
                _ -> log_warning("Nodes with errors during multicall: ~p", [BadNodes])
            end,
            Consistent = lists:all(fun(RemoteData) -> RemoteData =:= LocalData end, RemoteResults),
            log_info("Consistency check: ~p", [Consistent]),
            {ok, Consistent and (BadNodes == [])}
        end,
        mnesia:activity(transaction, F)
    catch
        _:Error ->
            log_error("Consistency check failed: ~p", [Error]),
            {error, consistency_check_failed}
    end.

-spec log_metric(string(), integer()) -> ok.
log_metric(Key, Value) ->
    gen_server:cast(?MODULE, {log_metric, Key, Value}).

-spec get_metrics() -> #{string() => integer()}.
get_metrics() ->
    gen_server:call(?MODULE, get_metrics).

-spec generate_monitor_report(string()) -> ok | {error, term()}.
generate_monitor_report(File) ->
    gen_server:call(?MODULE, {generate_report, File}).

-spec init(term()) -> {ok, #state{}}.
init([]) ->
    log_info("Starting monitor"),
    ok = init_metrics_table(),
    {ok, Config} = sip_voting_config:read_config(),
    Interval = maps:get(monitor_interval_ms, Config, ?CHECK_INTERVAL),
    {ok, #state{timer_ref = undefined, interval = Interval}}.

-spec handle_call(term(), {pid(), term()}, #state{}) -> {reply, term(), #state{}}.
handle_call(get_metrics, _From, State) ->
    Metrics = mnesia:activity(transaction, fun() ->
        mnesia:foldl(fun(#metric{key=K, value=V}, Acc) -> [{K, V} | Acc] end, [], metric)
    end),
    {reply, maps:from_list(Metrics), State};
handle_call({generate_report, File}, _From, State) ->
    Result = generate_report(File),
    {reply, Result, State};
handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

-spec handle_cast(term(), #state{}) -> {noreply, #state{}}.
handle_cast(start_monitor, #state{timer_ref = undefined, interval = Interval} = State) ->
    {ok, TRef} = timer:send_interval(Interval, check),
    log_info("Monitor started with interval ~p ms", [Interval]),
    {noreply, State#state{timer_ref = TRef}};
handle_cast(start_monitor, State) ->
    log_warning("Monitor already running"),
    {noreply, State};
handle_cast(stop_monitor, #state{timer_ref = undefined} = State) ->
    log_warning("Monitor not running"),
    {noreply, State};
handle_cast(stop_monitor, #state{timer_ref = TRef} = State) ->
    timer:cancel(TRef),
    log_info("Monitor stopped"),
    {noreply, State#state{timer_ref = undefined}};
handle_cast({log_metric, Key, Value}, State) ->
    Timestamp = httpd_util:rfc1123_date(),
    mnesia:activity(transaction, fun() ->
        mnesia:write(#metric{key = Key, value = Value, timestamp = Timestamp})
    end),
    log_info("Metric logged: ~s=~p", [Key, Value]),
    {noreply, State}.

-spec handle_info(term(), #state{}) -> {noreply, #state{}}.
handle_info(check, State) ->
    case health_check() of
        {ok, HealthResults} ->
            case verify_consistency() of
                {ok, true} ->
                    log_info("All nodes consistent: ~p", [HealthResults]);
                {ok, false} ->
                    log_warning("Inconsistency detected: ~p", [HealthResults]);
                {error, Reason} ->
                    log_error("Consistency check error: ~p", [Reason])
            end;
        {error, Reason} ->
            log_error("Health check error: ~p", [Reason])
    end,
    {ok, ActiveConnections} = nksip:get_all_connections(),
    log_metric("sip_active_connections", length(ActiveConnections)),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

-spec terminate(term(), #state{}) -> ok.
terminate(_Reason, #state{timer_ref = TRef}) ->
    case TRef of
        undefined -> ok;
        _ -> timer:cancel(TRef)
    end,
    log_info("Monitor terminated"),
    ok.

-spec code_change(term(), #state{}, term()) -> {ok, #state{}}.
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

init_metrics_table() ->
    mnesia:create_table(metric, [
        {attributes, record_info(fields, metric)},
        {disc_copies, [node() | nodes()]}
    ]),
    ok.

generate_report(File) ->
    Metrics = mnesia:activity(transaction, fun() ->
        mnesia:foldl(fun(#metric{key=K, value=V, timestamp=T}, Acc) ->
            [{K, V, T} | Acc]
        end, [], metric)
    end),
    Votes = sip_voting_db:get_all_votes(),
    Errors = sip_voting_db:get_all_errors(),
    Nodes = [node() | nodes()],
    Content = io_lib:format(
        "[~s] Monitor Metrics: ~p~n[~s] Votes: ~p~n[~s] Errors: ~p~n[~s] Cluster Nodes: ~p~n",
        [httpd_util:rfc1123_date(), Metrics,
         httpd_util:rfc1123_date(), Votes,
         httpd_util:rfc1123_date(), Errors,
         httpd_util:rfc1123_date(), Nodes]
    ),
    file:write_file(File, Content).

log_info(Msg) ->
    log_info(Msg, []).

log_info(Format, Args) ->
    try_log(info, Format, Args).

log_warning(Msg) ->
    log_warning(Msg, []).

log_warning(Format, Args) ->
    try_log(warning, Format, Args).

log_error(Msg) ->
    log_error(Msg, []).

log_error(Format, Args) ->
    try_log(error, Format, Args).

try_log(Level, Format, Args) ->
    try
        case application:get_application(lager) of
            {ok, _} ->
                case Level of
                    info -> lager:info(Format, Args);
                    warning -> lager:warning(Format, Args);
                    error -> lager:error(Format, Args)
                end;
            undefined ->
                io:format("[~s] " ++ Format ++ "~n", [Level | Args])
        end
    catch
        _:_ ->
            io:format("[~s] " ++ Format ++ "~n", [Level | Args])
    end.