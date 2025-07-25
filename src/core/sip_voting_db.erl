-module(sip_voting_db).
-include_lib("stdlib/include/ms_transform.hrl").

-export([install/0, init_error_counts/0, init/1, init_for_test/0]).
-export([add_vote/2, get_vote/1, increment_vote_count/1, get_vote_count/1, get_all_voters/0,
        log_error/1, get_error_count/1, get_all_votes/0, get_all_errors/0, clear_data/0]).
-export([init_for_tests/0]).

-record(vote, {user_id, option}).
-record(vote_count, {option, count}).
-record(error_count, {code, count}).

-type user_id() :: string().
-type vote_option() :: string().
-type error_code() :: 400 | 403 | 404| 483 | 500.
-type vote_result() :: {ok, vote_accepted} | {error, duplicate_vote} | {aborted, term()}.

%% Init func

-spec install() -> [atom()] | {error, term()}.
install() ->
        Nodes = [node() | nodes()],
        ok = mnesia:create_schema(Nodes),
        init(Nodes).

-spec init_for_test() -> ok | {error, term()}.
init_for_test() ->
    application:start(mnesia),

    mnesia:create_table(vote, [
            {attributes, record_info(fields, vote)},
            {disc_copies}
        ]),
        mnesia:create_table(vote_count, [
            {attributes, record_info(fields, vote_count)},
            {disc_copies}
        ]),
        mnesia:create_table(error_count, [
            {attributes, record_info(fields, error_count)},
            {disc_copies}
        ]),

    application:stop(mnesia).

-spec init([node()]) -> {[term()], [node()]}.
init(Nodes) ->
    rpc:multicall(Nodes, application, start, [mnesia]),

        mnesia:create_table(vote, [
            {attributes, record_info(fields, vote)},
            {disc_copies, Nodes}
        ]),
        mnesia:create_table(vote_count, [
            {attributes, record_info(fields, vote_count)},
            {disc_copies, Nodes}
        ]),
        mnesia:create_table(error_count, [
            {attributes, record_info(fields, error_count)},
            {disc_copies, Nodes}
        ]),

        rpc:multicall(Nodes, application, stop, [mnesia]).

-spec init_for_tests() -> ok.
init_for_tests() ->
    mnesia:create_schema([node()]),
    mnesia:start(),
    mnesia:create_table(vote, [
        {attributes, record_info(fields, vote)},
        {ram_copies, [node()]}
    ]),
    mnesia:create_table(vote_count, [
            {attributes, record_info(fields, vote_count)},
            {ram_copies, [node()]}
    ]),
    mnesia:create_table(error_count, [
            {attributes, record_info(fields, error_count)},
            {ram_copies, [node()]}
    ]),
    ok.

-spec init_error_counts() -> ok | {error, term()}.
init_error_counts() ->
    F = fun() ->
        lists:foreach(fun(Code) ->
            case mnesia:read(error_count, Code) of
                [] -> mnesia:write(#error_count{code = Code, count = 0});
                _ -> ok
            end
        end, [400, 404, 403, 483])
    end,
    mnesia:activity(transaction, F).

%% Transaction func

-spec add_vote(user_id(), vote_option()) -> vote_result().
add_vote(User_id, Option) ->
    F = fun() ->
        case mnesia:read(vote, User_id) of
            [] ->
                mnesia:write(#vote{user_id = User_id, option = Option}),
                increment_vote_count(Option),
                {ok, vote_accepted};
            [_] ->
                {error, duplicate_vote}
        end
    end,
    mnesia:activity(transaction, F).

-spec increment_vote_count(vote_option()) -> ok | {error, term()}.
increment_vote_count(Option) ->
    F = fun() ->
        case mnesia:read(vote_count, Option) of
            [] ->
                mnesia:write(#vote_count{option = Option, count = 1});
            [#vote_count{count = Count}] ->
                mnesia:write(#vote_count{option=Option, count=Count+1})
        end
    end,
    mnesia:activity(transaction, F).

%% Get transaction func

-spec get_vote(user_id()) -> vote_option() | undefined.
get_vote(User_id) ->
    F = fun() ->
        case mnesia:read(vote, User_id) of
            [] -> undefined;
            [#vote{option = Option}] -> Option
        end
    end,
    mnesia:activity(transaction, F).

-spec get_vote_count(vote_option()) -> integer().
get_vote_count(Option) ->
    F = fun() ->
        case mnesia:read({vote_count, Option}) of
            [] -> 0;
            [#vote_count{count = Count}] -> Count
        end
    end,
    mnesia:activity(transaction, F).

-spec get_error_count(error_code()) -> integer().
get_error_count(Code) ->
    F = fun() ->
        case mnesia:read({error_count, Code}) of
            [] -> 0;
            [#error_count{count = Count}] -> Count
        end
    end,
    mnesia:activity(transaction, F).

-spec get_all_votes() -> [{vote_option(), integer()}].
get_all_votes() ->
    F = fun() ->
        mnesia:foldl(fun(#vote_count{option = O, count = C}, Acc) ->
            [{O, C} | Acc]
        end, [], vote_count)
    end,
    mnesia:activity(transaction, F).

-spec get_all_errors() -> [{error_code(), integer()}].
get_all_errors() ->
    F = fun() ->
        mnesia:foldl(fun(#error_count{code=C, count=N}, Acc) ->
            [{C, N} | Acc]
        end, [], error_count)
    end,
    mnesia:activity(transaction, F).

-spec get_all_voters() -> [user_id()].
get_all_voters() ->
    F = fun() ->
        mnesia:foldl(fun(#vote{user_id = Id}, Acc) ->
                [Id | Acc]
            end, [], vote)
    end,
    mnesia:activity(transaction, F).

%% Help server func

-spec log_error(error_code()) -> ok | {error, term()}.
log_error(Code) ->
    F = fun() ->
        case mnesia:read({error_count, Code}) of
            [] ->
                mnesia:write(#error_count{code = Code, count = 1});
            [#error_count{count = Count}] ->
                mnesia:write(#error_count{code=Code, count=Count+1})
        end
    end,
    mnesia:activity(transaction, F).

-spec clear_data() -> ok | {error, term()}.
clear_data() ->
    mnesia:clear_table(vote),
    mnesia:clear_table(vote_count),
    mnesia:clear_table(error_count),
    [mnesia:dirty_write(#error_count{code=Code, count=0}) || Code <- [400, 404, 403, 483]],
    ok.