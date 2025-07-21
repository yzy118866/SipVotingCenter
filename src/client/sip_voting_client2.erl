-module(sip_voting_client2).

-export([send_vote/2, send_vote/4]).
-export([register_user/1]).

-include_lib("nkserver/include/nkserver_module.hrl").

register_user(Uri) ->
    {ok, Code, Meta} = nksip_uac:register(sip_voting_client2, Uri, [
        {sip_pass, <<"1234">>}, contact, {meta, [reason_phrase]}
    ]),
    {ok, Code, Meta}.

-spec send_vote(binary() | string(), binary() | string()) -> {ok, integer(), list()}.
send_vote(Uri, Vote) ->
    send_vote(sip_voting_client2, Uri, Vote, [{get_meta, [reason_phrase, <<"error">>]}]).

-spec send_vote(atom(), binary() | string(), binary() | string(), list()) -> {ok, integer(), list()}.
send_vote(SrvId, Uri, Vote, Options) ->
    VoteBin = case is_list(Vote) of
                  true -> list_to_binary(Vote);
                  false -> Vote
              end,
    {ok, Code, Meta} = nksip_uac:message(SrvId, Uri, [{body, VoteBin} | Options]),
    {ok, Code, Meta}.
