-module(sip_voting_server_sup).

-behaviour(supervisor).

-export([start_link/0, init/1]).

-spec start_link() -> {ok, pid()} | {error | term()}.
start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec init(term()) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    ChildSpecs = [
        nksip:get_sup_spec(sip_voting_server, #{
            sip_local_host => "0.0.0.0",
            plugins => [nksip_registrar],
            sip_listen => "sip:all:5060, <sip:all:5061;transport=tls>"
        })
    ],
    {ok, {{one_for_one, 10, 60}, ChildSpecs}}.