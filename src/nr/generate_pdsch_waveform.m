% =========================================================================
%  generate_pdsch_waveform.m
%  3GPP NR PDSCH waveform generation (one slot, MATLAB 5G Toolbox)
%
%  Implements:
%   - nrCarrierConfig / nrPDSCHConfig construction
%   - Random payload bit generation
%   - Gray-coded QAM modulation (QPSK / 16QAM / 64QAM / 256QAM)
%   - DMRS generation and resource grid mapping
%   - OFDM modulation (nrOFDMModulate)
%
%  Inputs:
%   prm   - master parameter struct
%   chCfg - channel config struct
%
%  Output:
%   sig_nr_tx - struct with fields:
%     .channelType   "PDSCH"
%     .waveform      complex baseband time-domain signal
%     .sampleRate    sample rate [Hz]
%     .carrier       nrCarrierConfig object
%     .channelCfg    nrPDSCHConfig object
%     .refGrid       resource grid (pre-OFDM-mod)
%     .dataIndices   linear indices of data REs in grid
%     .dmrsIndices   linear indices of DMRS REs
%     .dmrsSymbols   DMRS complex symbols
%     .dataSymbols   QAM data symbols
%     .dataBits      transmitted bit stream
%     .modulation    modulation string
%     .info          nrOFDMModulate info struct
%
%  Usage:  sig_nr_tx = generate_pdsch_waveform(prm, chCfg)
% =========================================================================
function sig_nr_tx = generate_pdsch_waveform(prm, chCfg)

%% -- Carrier configuration -----------------------------------------------
carrier = nrCarrierConfig;
carrier.NCellID           = chCfg.nCellID;
carrier.SubcarrierSpacing = chCfg.carrier.SCS_kHz;
carrier.NSizeGrid         = chCfg.carrier.NSizeGrid;
carrier.NStartGrid        = chCfg.carrier.NStartGrid;
carrier.NSlot             = chCfg.slotNumber;
carrier.NFrame            = chCfg.frameNumber;

%% -- PDSCH configuration -------------------------------------------------
pdsch = nrPDSCHConfig;
pdsch.Modulation       = char(chCfg.pdsch.modulation);
pdsch.NumLayers        = chCfg.pdsch.numLayers;
pdsch.MappingType      = 'A';
pdsch.SymbolAllocation = chCfg.pdsch.SymbolAllocation;
pdsch.PRBSet           = chCfg.pdsch.PRBSet;
pdsch.DMRS.DMRSConfigurationType  = prm.waveform.dmrsConfigType;
pdsch.DMRS.DMRSLength             = prm.waveform.dmrsLength;
pdsch.DMRS.DMRSAdditionalPosition = prm.waveform.dmrsAdditionalPos;
pdsch.DMRS.DMRSTypeAPosition      = prm.waveform.dmrsTypeAPosition;
pdsch.DMRS.DMRSPortSet            = prm.waveform.dmrsPorts;

%% -- Sample rate ---------------------------------------------------------
ofdmInfo = nrOFDMInfo(carrier);
fs = ofdmInfo.SampleRate;

%% -- Resource grid construction ------------------------------------------
grid = nrResourceGrid(carrier, pdsch.NumLayers);

dataInd = nrPDSCHIndices(carrier, pdsch);
dmrsInd = nrPDSCHDMRSIndices(carrier, pdsch);
dmrsSym = nrPDSCHDMRS(carrier, pdsch);

%% -- Payload bits -> QAM symbols (LDPC or uncoded) -----------------------
M = qam_modorder(chCfg.pdsch.modulation);

if isfield(prm, 'coding') && isfield(prm.coding, 'enableLDPC') && prm.coding.enableLDPC
    % --- LDPC path: transport block -> encode -> modulate ----------------
    tcr = prm.coding.targetCodeRate;
    [codedBits, trBits, tbs] = encode_pdsch_ldpc(carrier, pdsch, tcr);
    % nrPDSCH: NR scrambling (TS 38.211 Sec.7.3.1.1) + QAM modulation
    % Must use nrPDSCH here (not qam_modulate) so that nrPDSCHDecode
    % can correctly descramble on the receiver side.
    dataSym  = nrPDSCH(carrier, pdsch, codedBits);
    dataBits = trBits;          % store TB bits for BER comparison at RX
    % Also store coded bits and TBS for the receiver
    codedBitsForTx = codedBits;
    tbsForTx       = tbs;
else
    % --- Uncoded path (legacy): random bits -> modulate ------------------
    nBits    = numel(dataInd) * log2(M);
    dataBits = randi([0 1], nBits, 1);
    dataSym  = qam_modulate(dataBits, chCfg.pdsch.modulation);
    codedBitsForTx = dataBits;
    tbsForTx       = numel(dataBits);
end

%% -- Map to resource grid ------------------------------------------------
grid(dataInd) = dataSym;
grid(dmrsInd) = dmrsSym;

%% -- OFDM modulation -----------------------------------------------------
[waveform, info] = nrOFDMModulate(carrier, grid);

%% -- Output struct -------------------------------------------------------
sig_nr_tx = struct();
sig_nr_tx.channelType   = "PDSCH";
sig_nr_tx.linkDirection = "DL";
sig_nr_tx.waveform      = waveform;
sig_nr_tx.sampleRate    = fs;
sig_nr_tx.carrier       = carrier;
sig_nr_tx.channelCfg    = pdsch;
sig_nr_tx.refGrid       = grid;
sig_nr_tx.dataIndices   = dataInd;
sig_nr_tx.dmrsIndices   = dmrsInd;
sig_nr_tx.dmrsSymbols   = dmrsSym;
sig_nr_tx.dataSymbols   = dataSym;
sig_nr_tx.dataBits      = dataBits;         % TB bits (info bits) for BER comparison
sig_nr_tx.codedBits     = codedBitsForTx;   % post-LDPC coded bits (= dataBits if uncoded)
sig_nr_tx.tbs           = tbsForTx;         % transport block size [bits]
sig_nr_tx.modulation    = string(chCfg.pdsch.modulation);
sig_nr_tx.info          = info;
sig_nr_tx.enableLDPC    = isfield(prm, 'coding') && isfield(prm.coding, 'enableLDPC') ...
                          && prm.coding.enableLDPC;
end
