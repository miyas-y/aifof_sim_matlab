% =========================================================================
%  generate_pdcch_waveform.m
%  3GPP NR PDCCH waveform generation (one slot, MATLAB 5G Toolbox)
%
%  Implements:
%   - nrCORESETConfig / nrSearchSpaceConfig / nrPDCCHConfig construction
%   - DCI payload bit generation
%   - PDCCH QPSK modulation and DMRS generation
%   - Resource grid mapping and OFDM modulation
%
%  Inputs:
%   prm   - master parameter struct
%   chCfg - channel config struct (chCfg.pdcch.*)
%
%  Output:
%   sig_nr_tx - struct (same field convention as generate_pdsch_waveform)
%
%  Usage:  sig_nr_tx = generate_pdcch_waveform(prm, chCfg)
% =========================================================================
function sig_nr_tx = generate_pdcch_waveform(prm, chCfg)

%% ── Carrier configuration ────────────────────────────────────────────────
carrier = nrCarrierConfig;
carrier.NCellID           = chCfg.nCellID;
carrier.SubcarrierSpacing = chCfg.carrier.SCS_kHz;
carrier.NSizeGrid         = chCfg.carrier.NSizeGrid;
carrier.NStartGrid        = chCfg.carrier.NStartGrid;
carrier.NSlot             = chCfg.slotNumber;
carrier.NFrame            = chCfg.frameNumber;

%% ── CORESET configuration ────────────────────────────────────────────────
coreset = nrCORESETConfig;
coreset.Duration           = chCfg.pdcch.duration;
coreset.FrequencyResources = ones(1, 6);
coreset.CCEREGMapping      = 'noninterleaved';

%% ── Search space configuration ───────────────────────────────────────────
searchspace = nrSearchSpaceConfig;
searchspace.CORESETID      = 1;
searchspace.SearchSpaceType = 'common';
searchspace.StartSymbolWithinSlot = chCfg.pdcch.firstSymbol;
searchspace.NumCandidates  = [0 0 1 0 0];
searchspace.MonitoringSlotPeriodicityAndOffset = [1 0];

%% ── PDCCH configuration ──────────────────────────────────────────────────
pdcch = nrPDCCHConfig;
pdcch.CORESET          = coreset;
pdcch.SearchSpace      = searchspace;
pdcch.RNTI             = chCfg.pdcch.rnti;
pdcch.AggregationLevel = chCfg.pdcch.aggregationLevel;
pdcch.Candidate        = 1;

ofdmInfo = nrOFDMInfo(carrier);
fs       = ofdmInfo.SampleRate;

%% ── Resource grid ────────────────────────────────────────────────────────
grid = nrResourceGrid(carrier, 1);

[ind, pdcchInfo] = nrPDCCHIndices(carrier, pdcch);

% DCI bits: pad / truncate to exactly E = numel(ind)*2 bits
E       = numel(ind) * 2;
dciBits = chCfg.pdcch.dciBits(:);
if length(dciBits) < E
    dciBits = [dciBits; zeros(E - length(dciBits), 1)];
else
    dciBits = dciBits(1:E);
end

sym     = nrPDCCH(dciBits, pdcch);
dmrsInd = nrPDCCHDMRSIndices(carrier, pdcch);
dmrsSym = nrPDCCHDMRS(carrier, pdcch);

grid(ind)     = sym;
grid(dmrsInd) = dmrsSym;

%% ── OFDM modulation ──────────────────────────────────────────────────────
[waveform, wInfo] = nrOFDMModulate(carrier, grid);

%% ── Output struct ────────────────────────────────────────────────────────
sig_nr_tx = struct();
sig_nr_tx.channelType   = "PDCCH";
sig_nr_tx.linkDirection = "DL";
sig_nr_tx.waveform      = waveform;
sig_nr_tx.sampleRate    = fs;
sig_nr_tx.carrier       = carrier;
sig_nr_tx.channelCfg    = pdcch;
sig_nr_tx.coreset       = coreset;
sig_nr_tx.searchspace   = searchspace;
sig_nr_tx.refGrid       = grid;
sig_nr_tx.dataIndices   = ind;
sig_nr_tx.dmrsIndices   = dmrsInd;
sig_nr_tx.dmrsSymbols   = dmrsSym;
sig_nr_tx.dataSymbols   = sym;
sig_nr_tx.dataBits      = dciBits;
sig_nr_tx.modulation    = "QPSK";
sig_nr_tx.info          = wInfo;
sig_nr_tx.pdcchInfo     = pdcchInfo;
end
