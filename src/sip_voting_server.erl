-module(sip_voting_server).

-export([sip_message/2, srv_init/2, srv_handle_call/3]).

-include_lib("nkserver/include/nkserver_module.hrl").

sip_message(Req, _Call) ->
    {ok, Body} = nksip_request:body(Req),
    case Body of
        <<>> ->
            sip_voting_db:log_error(400),
            {reply, {400, [{add, "x-voting-error-reason", "Empty Message Body"}]}};
        Body when is_binary(Body) ->
            case parse_vote(Body) of
                {ok, Id, Vote} ->
                    process_vote(Req, Id, Vote);
                error ->
                    sip_voting_db:log_error(404),
                    {reply, {404, [{add, "x-voting-error-reason", "Invalid Vote Format"}]}}
            end
    end.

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

srv_handle_call(get_results, _From, State) ->
    write_report(),
    Results = get_results(),
    {reply, {ok, Results}, State};

srv_handle_call(clear_data, _From, State) ->
    case sip_voting_db:clear_data() of
        ok ->
            write_report(),
            {reply, ok, State};
        {error, Reason} ->
            {reply, {error, Reason}, State}
    end.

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

process_vote(Req, Id, Vote) ->
    #{vote_options := VoteOptions, participant_mask := ParticipantMask} = nkserver:get(?MODULE, config),
    case lists:member(Vote, VoteOptions) of
        false ->
            sip_voting_db:log_error(404),
            {reply, {404, [{add, "x-voting-error-reason", "Invalid Vote Option"}]}};
        true ->
            case match_mask(Id, ParticipantMask) of
                false ->
                    sip_voting_db:log_error(403),
                    {reply, {403, [{add, "x-voting-error-reason", "Invalid Participant ID"}]}};
                true ->
                    {ok, [From]} = nksip_request:header(<<"from">>, Req),
                    [{_Scheme, User, _Domain}] = nksip_parse:aors(From),
                    Participant = binary_to_list(User),
                    case sip_voting_db:add_vote(Participant, Vote) of
                        {ok, vote_accepted} ->
                            {reply, {200, [{add, "x-voting-status", "accepted"}]}};
                        {error, duplicate_vote} ->
                            sip_voting_db:log_error(483),
                            {reply, {483, [{add, "x-voting-error-reason", "Duplicate Vote"}]}};
                        {aborted, _Reason} ->
                            sip_voting_db:log_error(500),
                            {reply, {500, []}}
                    end
            end
    end.

match_mask(Id, Mask) ->
    case re:run(Id, "^" ++ re:replace(Mask, "\\*", ".*", [{return, list}]) ++ "$") of
        {match, _} -> true;
        nomatch -> false
    end.

write_report() ->
    #{report_file := File} = nkserver:get(?MODULE, config),
    case sip_voting_report:generate_report(File) of
        {error, Reason} ->
            error_logger:error_msg("Failed to generate report: ~p~n", [Reason]);
        ReportContent ->
            sip_voting_report:write_report(File, ReportContent)
    end.

get_results() ->
    case {sip_voting_db:get_all_votes(), sip_voting_db:get_all_errors()} of
        {{atomic, Votes}, {atomic, Errors}} ->
            #{votes => Votes, errors => Errors};
        _ ->
            #{votes => [], errors => []}
    end.
