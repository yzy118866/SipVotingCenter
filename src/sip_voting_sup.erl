-module(sip_voting_sup).

-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    ChildSpecs = [
        nksip:get_sup_spec(sip_voting_server, #{
            sip_local_host => "0.0.0.0",
            plugins => [nksip_registrar],
            sip_listen => "sip:all:5060, <sip:all:5061;transport=tls>"
        }),
        nksip:get_sup_spec(sip_voting_client, #{
            sip_local_host => "0.0.0.0",
            sip_from => "sip:sip_voting_client@nksip",
            plugins => [nksip_uac_auto_auth],
            sip_listen => "sip:all:5070, sips:all:5071"
        }),
        nksip:get_sup_spec(sip_voting_client2, #{
            sip_local_host => "0.0.0.0",
            sip_from => "sip:sip_voting_client2@nksip",
            plugins => [nksip_uac_auto_auth],
            sip_listen => "sip:all:5080, sips:all:5081"
        })
    ],
    case supervisor:start_link({local, ?MODULE}, ?MODULE, {{one_for_one, 10, 60}, ChildSpecs}) of
        {ok, Pid} ->
            {ok, Pid};
        Error -> Error
    end.

init(ChildSpecs) ->
    {ok, ChildSpecs}.
