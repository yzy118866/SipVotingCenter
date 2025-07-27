-module(sip_voting_monitor_tests).
-include_lib("eunit/include/eunit.hrl").

test_start() ->
    sip_voting_db:init_for_tests(),
    mnesia:wait_for_tables([vote, vote_count, error_count, metric], 5000),
    sip_voting_db:init_error_counts(),
    sip_voting_monitor:start_link(),
    ok.

test_stop(_) ->
    mnesia:stop(),
    mnesia:delete_schema([node()]),
    ok.

monitor_test_() ->
    {setup,
     fun test_start/0,
     fun test_stop/1,
     {inorder,
      [
       fun test_log_metric/0,
       fun test_get_metrics/0,
       fun test_generate_report/0,
       fun test_health_check/0,
       fun test_verify_consistency/0,
       fun test_start_stop_monitor/0
      ]
     }}.

test_log_metric() ->
    ?assertEqual(ok, sip_voting_monitor:log_metric("test_metric", 42)),
    Metrics = sip_voting_monitor:get_metrics(),
    ?assertMatch(#{<<"test_metric">> := 42}, Metrics).

test_get_metrics() ->
    ?assertEqual(ok, sip_voting_monitor:log_metric("metric1", 10)),
    ?assertEqual(ok, sip_voting_monitor:log_metric("metric2", 20)),
    Metrics = sip_voting_monitor:get_metrics(),
    ?assertMatch(#{<<"metric1">> := 10, <<"metric2">> := 20}, Metrics).

test_generate_report() ->
    ?assertEqual(ok, sip_voting_monitor:log_metric("metric1", 10)),
    ?assertEqual(ok, sip_voting_monitor:generate_monitor_report("/app/monitor_report.txt")),
    {ok, Content} = file:read_file("/app/monitor_report.txt"),
    ?assertNotEqual(nomatch, string:find(Content, "metric1")).

test_health_check() ->
    {ok, Results} = sip_voting_monitor:health_check(),
    ?assert(is_list(Results)),
    ?assert(lists:member({node(), pong}, Results)).

test_verify_consistency() ->
    {ok, Consistent} = sip_voting_monitor:verify_consistency(),
    ?assertEqual(true, Consistent).

test_start_stop_monitor() ->
    ?assertEqual(ok, sip_voting_monitor:start_monitor()),
    ?assertEqual(ok, sip_voting_monitor:stop_monitor()),
    ?assertEqual(ok, sip_voting_monitor:start_monitor()).