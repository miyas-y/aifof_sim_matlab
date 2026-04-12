% =========================================================================
%  generate_nr_channel_waveform.m
%  Dispatch NR waveform generation based on channel type
%
%  Inputs:
%   prm   - master parameter struct
%   chCfg - channel config struct (from build_channel_cfg)
%
%  Output:
%   sig_nr_tx - struct containing waveform + metadata
%
%  Usage:  sig_nr_tx = generate_nr_channel_waveform(prm, chCfg)
% =========================================================================
function sig_nr_tx = generate_nr_channel_waveform(prm, chCfg)

switch upper(string(chCfg.channelType))
    case "PDSCH"
        sig_nr_tx = generate_pdsch_waveform(prm, chCfg);
    case "PDCCH"
        sig_nr_tx = generate_pdcch_waveform(prm, chCfg);
    otherwise
        error("generate_nr_channel_waveform: Unsupported channel type '%s'", ...
            chCfg.channelType);
end
end
