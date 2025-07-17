-module(sip_voting_report).

-export([generate_report/1, write_report/2]).

generate_report(_ReportFile) ->
    case {sip_voting_db:get_all_votes(), sip_voting_db:get_all_errors()} of
        {{atomic, Votes}, {atomic, Errors}} ->
            Timestamp = httpd_util:rfc1123_date(),
            VoteStr = format_votes(Votes),
            ErrorStr = format_errors(Errors),
            io_lib:format("[~s] Votes: ~s~n[~s] Errors: ~s~n", 
                         [Timestamp, VoteStr, Timestamp, ErrorStr]);
        _ ->
            {error, cannot_generate_report}
    end.

write_report(ReportFile, ReportContent) ->
    file:write_file(ReportFile, ReportContent).

format_votes(Votes) ->
    string:join([V ++ "=" ++ integer_to_list(C) || {V, C} <- lists:sort(Votes)], ", ").

format_errors(Errors) ->
    string:join([integer_to_list(C) ++ "=" ++ integer_to_list(N) || {C, N} <- lists:sort(Errors)], ", ").