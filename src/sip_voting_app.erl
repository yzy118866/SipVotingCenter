-module(sip_voting_app).
-behaviour(application).

-export([start/2, stop/1]).
-export([start/0, restart/0]).

-spec start(normal | {takeover, node()}, term()) -> {ok, pid()} | {ok, pid(), term()} | {error, term()}.
start(normal, _StartArgs) ->
    {ok, _} = application:ensure_all_started(lager),
    io:format("sip_voting_app: init normal~n"),
    mnesia:wait_for_tables([vote, vote_count, error_count, metric], 5000),
    {ok, Pid} = sip_voting_server_sup:start_link(),
    sip_voting_client_sup:start_link(),
    sip_voting_monitor_sup:start_link(),
    sip_voting_monitor:start_monitor(),
    {ok, Pid};

start({takeover, _OtherNode}, _StartArgs) ->
    {ok, _} = application:ensure_all_started(lager),
    io:format("sip_voting_app: init takeover~n"),
    mnesia:wait_for_tables([vote, vote_count, error_count, metric], 5000),
    {ok, Pid} = sip_voting_server_sup:start_link(),
    sip_voting_client_sup:start_link(),
    sip_voting_monitor_sup:start_link(),
    sip_voting_monitor:start_monitor(),
    {ok, Pid}.

-spec stop(term()) -> ok.
stop(_State) ->
    nkservice:stop(sip_voting_server),
    nkservice:stop(sip_voting_client_1),
    nkservice:stop(sip_voting_client_2),
    ok.

%% API

-spec start() -> {[{node(), term()}], [node()]}.
start() ->
    rpc:multicall(application, ensure_all_started, [sip_voting_app]).

-spec restart() -> {[{node(), term()}], [node()]}.
restart() ->
    mnesia:start(),
    mnesia:change_config(extra_db_nodes, nodes()),
    rpc:multicall(application, ensure_all_started, [sip_voting_app]).