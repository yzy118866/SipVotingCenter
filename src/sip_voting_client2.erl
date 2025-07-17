-module(sip_voting_client2).

-export([send_vote/3, send_vote/4, sip_options/2]).

-include_lib("nkserver/include/nkserver_module.hrl").

send_vote(SrvId, Uri, Vote) ->
    send_vote(SrvId, Uri, Vote, [{get_meta, [reason_phrase, <<"x-voting-error-reason">>]}]).

send_vote(SrvId, Uri, Vote, Options) ->
    VoteBin = case is_list(Vote) of
                  true -> list_to_binary(Vote);
                  false -> Vote
              end,
    {ok, Code, Meta} = nksip_uac:message(SrvId, Uri, [{body, VoteBin} | Options]),
    {ok, Code, Meta}.
