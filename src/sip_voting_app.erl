-module(sip_voting_app).
-behaviour(application).

-export([start/2, stop/1]).
-export([start/0]).

start(normal, _StartArgs) ->
    {ok, _} = application:ensure_all_started(lager),
    io:format("sip_voting_app: init normal~n"),
    mnesia:wait_for_tables([vote, vote_count, error_count], 5000),
    sip_voting_sup:start_link();

start({takeover, _OtherNode}, _StartArgs) ->
    {ok, _} = application:ensure_all_started(lager),
    io:format("sip_voting_app: init takeover~n"),
    mnesia:wait_for_tables([vote, vote_count, error_count], 5000),
    sip_voting_sup:start_link().

stop(_State) ->
    nkservice:stop(sip_voting_server),
    nkservice:stop(sip_voting_client),
    nkservice:stop(sip_voting_client2),
    ok.

%% API

start() ->
    rpc:multicall(application, ensure_all_started, [sip_voting_app]).