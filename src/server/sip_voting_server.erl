-module(sip_voting_server).

-export([sip_message/2, srv_init/2, srv_handle_call/4]).
-export([write_report/0]).
-export([sip_get_user_pass/4, sip_authorize/3]).

-include_lib("nkserver/include/nkserver_module.hrl").

-spec sip_message(nksip:request(), term()) -> {reply, {nksip:response_code(), nksip:headers()}}.
sip_message(Req, _Call) ->
    {ok, Body} = nksip_request:body(Req),
    case Body of
        <<>> ->
            sip_voting_db:log_error(400),
            {reply, {400, [{add, "error", "Empty Message Body"}]}};
        Body when is_binary(Body) ->
            case parse_vote(Body) of
                {ok, Id, Vote} ->
                    process_vote(Req, Id, Vote);
                error ->
                    sip_voting_db:log_error(404),
                    {reply, {404, [{add, "error", "Invalid Vote Format"}]}}
            end
    end.

-spec sip_get_user_pass(binary(), binary(), term(), term()) -> binary() | false.
sip_get_user_pass(_User, <<"nksip">>, _Req, _Call) ->
    <<"1234">>;
sip_get_user_pass(_User, _Realm, _Req, _Call) ->
    false.

-spec sip_authorize(nksip:auth(), nksip:request(), term()) -> ok | forbidden | {proxy_authenticate, binary()}.
sip_authorize(Auth, Req, _Call) ->
    {ok, _Method} = nksip_request:method(Req),
    %lager:log(info, self(), "Request ~p auth data: ~p", [Method, Auth]),
    %lager:info("Request ~p auth data: ~p", [Method, Auth]),
    case lists:member(register, Auth) orelse lists:member(dialog, Auth) of
        true ->
            ok;
        false ->
            case nklib_util:get_value({digest, <<"nksip">>}, Auth) of
                true -> ok;
                false -> forbidden;
                undefined -> {proxy_authenticate, <<"nksip">>}
            end
    end.

-spec srv_init(term(), term()) -> {ok, term()} | {stop, term()}.
srv_init(_Service, State) ->
    sip_voting_db:init_error_counts(),
    case sip_voting_config:read_config() of
        {ok, Config} ->
            nkserver:put(?MODULE, config, Config),
            nkserver:put(?MODULE, started, httpd_util:rfc1123_date()),
            {ok, State};
        {error, Reason} ->
            {stop, {config_error, Reason}}
    end.

-spec srv_handle_call(get_results | clear_data, term(), term(), term()) -> {reply, term(), term()}.
srv_handle_call(get_results, _From, _Service, State) ->
    write_report(),
    Results = get_results(),
    {reply, {ok, Results}, State};

srv_handle_call(clear_data, _From, _Service, State) ->
    case sip_voting_db:clear_data() of
        ok ->
            write_report(),
            {reply, ok, State};
        {error, Reason} ->
            {reply, {error, Reason}, State}
    end.

-spec parse_vote(binary()) -> {ok, string(), string()} | error.
parse_vote(Body) ->
    try
        case binary:split(Body, <<"#">>) of
            [Id, Vote] ->
                {ok, binary_to_list(Id), binary_to_list(Vote)};
            _ ->
                error
        end
    catch
        _:_ -> error
    end.

-spec process_vote(nksip:request(), string(), string()) -> {reply, {nksip:response_code(), nksip:headers()}}.
process_vote(Req, Id, Vote) ->
    #{vote_options := VoteOptions, participant_mask := ParticipantMask} = nkserver:get(?MODULE, config),
    case lists:member(Vote, VoteOptions) of
        false ->
            sip_voting_db:log_error(404),
            {reply, {404, [{add, "error", "Invalid Vote Option"}]}};
        true ->
            case match_mask(Id, ParticipantMask) of
                false ->
                    sip_voting_db:log_error(403),
                    {reply, {403, [{add, "error", "Invalid Participant Mask"}]}};
                true ->
                    {ok, [From]} = nksip_request:header(<<"from">>, Req),
                    [{_Scheme, User, _Domain}] = nksip_parse:aors(From),
                    Participant = binary_to_list(User),
                    case sip_voting_db:add_vote(Participant, Vote) of
                        {ok, vote_accepted} ->
                            {reply, {200, [{add, "status", "accepted"}]}};
                        {error, duplicate_vote} ->
                            sip_voting_db:log_error(483),
                            {reply, {483, [{add, "error", "Duplicate Vote"}]}};
                        {aborted, _Reason} ->
                            sip_voting_db:log_error(500),
                            {reply, {500, []}}
                    end
            end
    end.

-spec match_mask(string(), string()) -> boolean().
match_mask(Id, Mask) ->
    case re:run(Id, "^" ++ re:replace(Mask, "\\*", ".*", [{return, list}]) ++ "$") of
        {match, _} -> true;
        nomatch -> false
    end.

-spec write_report() -> ok | {error, term()}.
write_report() ->
    #{report_file := File} = nkserver:get(?MODULE, config),
    case sip_voting_report:generate_report(File) of
        ok -> ok;
        {error, Reason} ->
            error_logger:error_msg("Failed to generate report: ~p~n", [Reason]),
            {error, Reason}
    end.

-spec get_results() -> #{votes => list(), errors => list()}.
get_results() ->
    Votes = sip_voting_db:get_all_votes(),
    Errors = sip_voting_db:get_all_errors(),
    #{votes => Votes, errors => Errors}.