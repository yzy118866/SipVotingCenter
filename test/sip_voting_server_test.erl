-module(sip_voting_server_test).
-include_lib("eunit/include/eunit.hrl").

test_start() ->
    sip_voting_db:init_for_tests(),
    mnesia:wait_for_tables([vote, vote_count, error_count], 5000),
    sip_voting_db:init_error_counts(),
    sip_voting_app:start(),
    ok.

test_stop(_) ->
    mnesia:stop(),
    mnesia:delete_schema([node()]),
    sip_voting_app:stop(stop),
    ok.

server_test_() ->
    {setup,
     fun test_start/0,
     fun test_stop/1,
     {inorder,
      [
       fun test_registration/0,
       fun test_first_client/0,
       fun test_second_client/0
      ]
     }
    }.

test_registration() ->
    ?assertEqual(
     {ok, 407, []}, sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "4805#Nsk", [{get_meta}])
    ),
    ?assertEqual(
     {ok, 200, []}, sip_voting_client:register_user(sip_voting_client_1, "sip:172.17.0.1:5060")
    ),
    ?assertEqual(
     {ok, 407, [{reason_phrase, <<"Proxy Authentication Required">>}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Nsk")
    ),
    ?assertEqual(
     {ok, 200, []}, sip_voting_client:register_user(sip_voting_client_2, "sip:172.17.0.1:5060")
    ).

test_first_client() ->
    ?assertEqual(
     {ok, 200, [{reason_phrase, <<"OK">>}]},
     sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "4805#Nsk")
    ),
    ?assertEqual(
     {ok, 483, [{reason_phrase, <<"Too Many Hops">>}]},
     sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "4805#Nsk")
    ),
    ?assertEqual(
     {ok, 404, [{reason_phrase, <<"Not Found">>}]},
     sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "4805#Invalid")
    ),
    ?assertEqual(
     {ok, 403, [{reason_phrase, <<"Forbidden">>}]},
     sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "5807#Nsk")
    ),
    ?assertEqual(
     {ok, 400, [{reason_phrase, <<"Bad Request">>}]},
     sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "")
    ).

test_second_client() ->
    ?assertEqual(
     {ok, 200, [{<<"status">>, [<<"accepted">>]}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Nsk", [{get_meta, [<<"status">>]}])
    ),
    ?assertEqual(
     {ok, 483, [{<<"error">>, [<<"Duplicate Vote">>]}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Nsk", [{get_meta, [<<"error">>]}])
    ),
    ?assertEqual(
     {ok, 404, [{<<"error">>, [<<"Invalid Vote Option">>]}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Invalid", [{get_meta, [<<"error">>]}])
    ),
    ?assertEqual(
     {ok, 403, [{<<"error">>, [<<"Invalid Participant Mask">>]}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "5807#Nsk", [{get_meta, [<<"error">>]}])
    ),
    ?assertEqual(
     {ok, 400, [{<<"error">>, [<<"Empty Message Body">>]}]},
     sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "", [{get_meta, [<<"error">>]}])
    ).