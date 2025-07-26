-module(sip_voting_config_tests).
-include_lib("eunit/include/eunit.hrl").

read_config_test_() ->
    {setup,
     fun setup/0,
     fun cleanup/1,
     fun(_) ->
         {"Test reading config from test.json",
          ?_test(begin
              {ok, Config} = sip_voting_config:read_config(),
              ?assertMatch(#{
                  vote_options := ["Opt1", "Opt2", "Opt3", "Opt4"],
                  participant_mask := "4444",
                  report_file := "/app/voting_report.txt"
              }, Config)
          end)}
     end}.

setup() ->
    OrigFile = "priv/voting_config.json",
    case file:read_file_info(OrigFile) of
        {ok, _} -> file:rename(OrigFile, OrigFile ++ ".bak");
        _ -> ok
    end,
    file:copy("priv/test.json", OrigFile).

cleanup(_) ->
    OrigFile = "priv/voting_config.json",
    file:delete(OrigFile),
    case file:read_file_info(OrigFile ++ ".bak") of
        {ok, _} -> file:rename(OrigFile ++ ".bak", OrigFile);
        _ -> ok
    end.