-module(sip_voting_client).

-export([send_vote/3, send_vote/4]).
-export([register_user/2]).

-include_lib("nkserver/include/nkserver_module.hrl").

-spec register_user(SrvId :: term(), Uri :: term()) ->
    {ok, integer(), map()} | {async, reference()} | {error, term()} | {error, exception, term()}.
register_user(SrvId, Uri) ->
    try nksip_uac:register(SrvId, Uri, [
        {sip_pass, <<"1234">>}, contact, {meta, [reason_phrase]}
    ]) of
        {ok, Code, Meta} -> {ok, Code, Meta};
        {async, Handle} -> {async, Handle};
        {error, Reason} -> {error, Reason}
    catch
        Exception ->
            {error, {exception, Exception}}
    end.

-spec send_vote(atom(), string() | binary(), binary() | string()) -> {ok, integer(), list()} | {error, term()}.
send_vote(SrvId, Uri, Vote) ->
    send_vote(SrvId, Uri, Vote, [{get_meta, [reason_phrase]}]).

-spec send_vote(atom(), string() | binary(), binary() | string(), list()) -> {ok, integer(), list()} | {error, term()}.
send_vote(SrvId, Uri, Vote, Options) ->
    VoteBin = case is_list(Vote) of
                  true -> list_to_binary(Vote);
                  false -> Vote
              end,
    {ok, Code, Meta} = nksip_uac:message(SrvId, Uri, [{body, VoteBin} | Options]),
    {ok, Code, Meta}.