-module(sip_voting_report).

-export([generate_report/1, write_report/2]).

-type vote_count() :: {string(), integer()}.
-type error_count() :: {integer(), integer()}.
-type file_path() :: string().

-spec generate_report(file_path()) -> ok | {error, term()}.
generate_report(ReportFile) ->
    Votes = sip_voting_db:get_all_votes(),
    Errors = sip_voting_db:get_all_errors(),
    Timestamp = httpd_util:rfc1123_date(),
    VoteStr = format_votes(Votes),
    ErrorStr = format_errors(Errors),
    ReportContent = io_lib:format("[~s] Votes: ~s~n[~s] Errors: ~s~n",
                                [Timestamp, VoteStr, Timestamp, ErrorStr]),
    write_report(ReportFile, ReportContent).

-spec write_report(file_path(), iolist()) -> ok | {error, term()}.
write_report(ReportFile, ReportContent) ->
    file:write_file(ReportFile, ReportContent).

-spec format_votes([vote_count()]) -> string().
format_votes(Votes) ->
    string:join([V ++ "=" ++ integer_to_list(C) || {V, C} <- lists:sort(Votes)], ", ").

-spec format_errors([error_count()]) -> string().
format_errors(Errors) ->
    string:join([integer_to_list(C) ++ "=" ++ integer_to_list(N) || {C, N} <- lists:sort(Errors)], ", ").