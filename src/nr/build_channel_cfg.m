% =========================================================================
%  build_channel_cfg.m
%  Build channel-specific configuration struct from master prm
%
%  Inputs:
%   prm         - master parameter struct (from init_params)
%   channelType - "PDSCH" | "PDCCH"
%
%  Output:
%   chCfg       - channel configuration struct
%
%  Usage:  chCfg = build_channel_cfg(prm, "PDSCH")
% =========================================================================
function chCfg = build_channel_cfg(prm, channelType)

chCfg = struct();
chCfg.channelType   = upper(string(channelType));
chCfg.linkDirection = "DL";
chCfg.nCellID       = prm.waveform.nCellID;
chCfg.slotNumber    = prm.waveform.nSlot;
chCfg.frameNumber   = prm.waveform.nFrame;

chCfg.carrier.NSizeGrid  = prm.waveform.NSizeGrid;
chCfg.carrier.NStartGrid = prm.waveform.NStartGrid;
chCfg.carrier.SCS_kHz    = prm.waveform.scs_Hz / 1e3;

switch chCfg.channelType
    case "PDSCH"
        chCfg.pdsch.modulation       = prm.waveform.modulation;
        chCfg.pdsch.numLayers        = prm.waveform.numLayers;
        chCfg.pdsch.PRBSet           = 0:(prm.waveform.NSizeGrid - 1);
        chCfg.pdsch.SymbolAllocation = prm.waveform.pdsch.SymbolAllocation;

    case "PDCCH"
        chCfg.pdcch.rnti             = 1;
        chCfg.pdcch.aggregationLevel = 4;
        chCfg.pdcch.firstSymbol      = 0;
        chCfg.pdcch.duration         = 2;
        chCfg.pdcch.dciBits          = randi([0 1], 128, 1);

    otherwise
        error("build_channel_cfg: Unsupported channel type '%s'", channelType);
end
end
