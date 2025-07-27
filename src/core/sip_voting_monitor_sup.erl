-module(sip_voting_monitor_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec init(term()) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    ChildSpecs = [
        #{
            id => sip_voting_monitor,
            start => {sip_voting_monitor, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [sip_voting_monitor]
        }
    ],
    {ok, {{one_for_one, 10, 60}, ChildSpecs}}.