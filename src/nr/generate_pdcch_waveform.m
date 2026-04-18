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

E       = numel(ind) * 2;   % rate-matched coded bits (QPSK: 2 bits/RE)
rawDCI  = chCfg.pdcch.dciBits(:);
K_dci   = length(rawDCI);
rnti    = chCfg.pdcch.rnti;

if isfield(prm, 'coding') && isfield(prm.coding, 'enablePolar') && prm.coding.enablePolar
    % --- Polar coding path: DCI bits -> CRC24C+RNTI -> Polar -> rate-match
    [codedBits, polarK, polarN] = encode_pdcch_polar(rawDCI, E, rnti);
else
    % --- Uncoded path (legacy): pad/truncate DCI bits to E
    %     No channel coding; nrPDCCH treats input as pre-coded bits.
    polarK = K_dci + 24;
    polarN = 2^min(max(ceil(log2(E)), 5), 9);
    if K_dci < E
        codedBits = [rawDCI; zeros(E - K_dci, 1)];
    else
        codedBits = rawDCI(1:E);
    end
end

sym     = nrPDCCH(codedBits, pdcch);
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
sig_nr_tx.dataBits      = rawDCI;       % original DCI bits for BER comparison
sig_nr_tx.codedBits     = codedBits;    % rate-matched Polar-coded bits (or padded if uncoded)
sig_nr_tx.modulation    = "QPSK";
sig_nr_tx.info          = wInfo;
sig_nr_tx.pdcchInfo     = pdcchInfo;
sig_nr_tx.rnti          = rnti;
sig_nr_tx.scramblingNID = carrier.NCellID;  % n_id for PDCCH scrambling (TS 38.211 Eq.7.3.2.3-1)
sig_nr_tx.polarK        = polarK;       % Polar info word length (K_dci + 24 CRC)
sig_nr_tx.polarN        = polarN;       % Polar code length (power of 2)
sig_nr_tx.K_dci         = K_dci;        % DCI payload length [bits]
sig_nr_tx.enablePolar   = isfield(prm, 'coding') && isfield(prm.coding, 'enablePolar') ...
                          && prm.coding.enablePolar;
end
