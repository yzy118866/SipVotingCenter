-module(sip_voting_db_tests).
-include_lib("eunit/include/eunit.hrl").

test_start() ->
    sip_voting_db:init_for_tests(),
    mnesia:wait_for_tables([vote, vote_count, error_count], 5000),
    sip_voting_db:init_error_counts(),
    ok.

test_stop(_) ->
    mnesia:stop(),
    mnesia:delete_schema([node()]),
    ok.

db_test_() ->
    {setup,
     fun test_start/0,
     fun test_stop/1,
     {inorder,
      [
       fun test_initial_state/0,
       fun test_add_vote/0,
       fun test_duplicate_vote/0,
       fun test_get_vote/0,
       fun test_increment_vote_count/0,
       fun test_get_vote_count/0,
       fun test_log_error/0,
       fun test_get_error_count/0,
       fun test_get_all_votes/0,
       fun test_get_all_errors/0,
       fun test_get_all_voters/0,
       fun test_clear_data/0
      ]}}.

test_initial_state() ->
    ?assertEqual(undefined, sip_voting_db:get_vote("user1")),
    ?assertEqual(0, sip_voting_db:get_vote_count("option1")),
    ?assertEqual(0, sip_voting_db:get_error_count(400)),
    ?assertEqual([], sip_voting_db:get_all_votes()),
    ?assertEqual([], sip_voting_db:get_all_voters()).

test_add_vote() ->
    ?assertEqual({ok, vote_accepted}, sip_voting_db:add_vote("user1", "option1")),
    ?assertEqual({ok, vote_accepted}, sip_voting_db:add_vote("user2", "option2")).

test_duplicate_vote() ->
    ?assertEqual({error, duplicate_vote}, sip_voting_db:add_vote("user1", "option2")).

test_get_vote() ->
    ?assertEqual("option1", sip_voting_db:get_vote("user1")),
    ?assertEqual(undefined, sip_voting_db:get_vote("unknown_user")).

test_increment_vote_count() ->
    ?assertEqual(ok, sip_voting_db:increment_vote_count("option3")),
    ?assertEqual(1, sip_voting_db:get_vote_count("option3")).

test_get_vote_count() ->
    ?assertEqual(1, sip_voting_db:get_vote_count("option1")),
    ?assertEqual(1, sip_voting_db:get_vote_count("option2")),
    ?assertEqual(1, sip_voting_db:get_vote_count("option3")),
    ?assertEqual(0, sip_voting_db:get_vote_count("unknown_option")).

test_log_error() ->
    ?assertEqual(ok, sip_voting_db:log_error(400)),
    ?assertEqual(ok, sip_voting_db:log_error(404)),
    ?assertEqual(ok, sip_voting_db:log_error(400)).

test_get_error_count() ->
    ?assertEqual(2, sip_voting_db:get_error_count(400)),
    ?assertEqual(1, sip_voting_db:get_error_count(404)),
    ?assertEqual(0, sip_voting_db:get_error_count(403)).

test_get_all_votes() ->
    Votes = sip_voting_db:get_all_votes(),
    ?assert(lists:member({"option1", 1}, Votes)),
    ?assert(lists:member({"option2", 1}, Votes)),
    ?assert(lists:member({"option3", 1}, Votes)).

test_get_all_errors() ->
    Errors = sip_voting_db:get_all_errors(),
    ?assert(lists:member({400, 2}, Errors)),
    ?assert(lists:member({404, 1}, Errors)).

test_get_all_voters() ->
    Voters = sip_voting_db:get_all_voters(),
    ?assert(lists:member("user1", Voters)),
    ?assert(lists:member("user2", Voters)).

test_clear_data() ->
    ?assertEqual(ok, sip_voting_db:clear_data()),
    ?assertEqual([], sip_voting_db:get_all_votes()),
    ?assertEqual([], sip_voting_db:get_all_voters()),
    ?assertEqual(0, sip_voting_db:get_error_count(400)).