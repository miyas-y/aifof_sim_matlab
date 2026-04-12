% =========================================================================
%  run_nr_channel_receiver.m
%  Dispatch NR receiver based on channel type
%
%  Inputs:
%   sig_nr_rx - received baseband signal struct
%   prm       - master parameter struct
%   sig_nr_tx - transmitted signal struct (reference)
%   chCfg     - channel config struct
%
%  Output:
%   rxResult  - struct with equalized symbols, bits, EVM, BER
%
%  Usage:  rxResult = run_nr_channel_receiver(sig_nr_rx, prm, sig_nr_tx, chCfg)
% =========================================================================
function rxResult = run_nr_channel_receiver(sig_nr_rx, prm, sig_nr_tx, chCfg)

switch upper(string(chCfg.channelType))
    case "PDSCH"
        rxResult = run_pdsch_receiver(sig_nr_rx, prm, sig_nr_tx, chCfg);
    case "PDCCH"
        rxResult = run_pdcch_receiver(sig_nr_rx, prm, sig_nr_tx, chCfg);
    otherwise
        error("run_nr_channel_receiver: Unsupported channel type '%s'", ...
            chCfg.channelType);
end
end
