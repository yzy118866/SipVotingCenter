-module(sip_voting_client_sup).

-behaviour(supervisor).

-export([start_link/0, init/1]).

-spec start_link() -> {ok, pid()} | {error | term()}.
start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec init(term()) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    ChildSpecs = [
        nksip:get_sup_spec(sip_voting_client_1, #{
            sip_local_host => "0.0.0.0",
            sip_from => "sip:sip_voting_client_1@nksip",
            plugins => [nksip_uac_auto_auth],
            sip_listen => "sip:all:5070, sips:all:5071"
        }),
        nksip:get_sup_spec(sip_voting_client_2, #{
            sip_local_host => "0.0.0.0",
            sip_from => "sip:sip_voting_client_2@nksip",
            plugins => [nksip_uac_auto_auth],
            sip_listen => "sip:all:5080, sips:all:5081"
        })
    ],
    {ok, {{one_for_one, 10, 60}, ChildSpecs}}.