-module(sip_voting_config).

-export([read_config/0]).

-type config() :: #{
    vote_options => [string()],
    participant_mask => string(),
    report_file => string()
}.

-spec read_config() -> {ok, config()} | {error, term()}.
read_config() ->
    File = "priv/voting_config.json",
    case file:read_file(File) of
        {ok, Data} ->
            try
                Config = jsone:decode(Data),
                #{<<"vote_options">> := VoteOptionsBin,
                  <<"participant_mask">> := MaskBin,
                  <<"report_file">> := ReportFileBin} = Config,
                VoteOptions = [binary_to_list(V) || V <- VoteOptionsBin],
                {ok, #{
                    vote_options => VoteOptions,
                    participant_mask => binary_to_list(MaskBin),
                    report_file => binary_to_list(ReportFileBin)
                }}
            catch
                _:_ -> {error, invalid_json}
            end;
        {error, Reason} ->
            {error, Reason}
    end.