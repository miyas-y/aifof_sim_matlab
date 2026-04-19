% =========================================================================
%  encode_pdsch_ldpc.m
%  3GPP NR PDSCH Transport-block encoder (LDPC + rate matching)
%
%  Uses MATLAB 5G Toolbox:
%    nrPDSCHIndices  -> G (total coded bits) and data RE count
%    nrTBS           -> transport block size (TBS)
%    nrDLSCH         -> TB CRC + CB segmentation + LDPC encode + rate match
%
%  Inputs:
%    carrier  - nrCarrierConfig object
%    pdsch    - nrPDSCHConfig object
%    tcr      - target code rate (scalar, e.g. 490/1024)
%
%  Outputs:
%    codedBits - encoded bit column vector, length G = nDataRE * log2(M)
%    trBits    - transport block bit column vector, length TBS
%    tbs       - transport block size [bits]
%    G         - total coded bits (= numel(codedBits))
%
%  Usage:
%    [codedBits, trBits, tbs, G] = encode_pdsch_ldpc(carrier, pdsch, tcr)
% =========================================================================
function [codedBits, trBits, tbs, G] = encode_pdsch_ldpc(carrier, pdsch, tcr)

%% -- Step 1: derive G and nREPerPRB from PDSCH resource allocation ---------
[~, pdschInfo] = nrPDSCHIndices(carrier, pdsch);
G = pdschInfo.G;   % total coded bits across all layers and codewords

nPRB    = numel(pdsch.PRBSet);
nLayers = pdsch.NumLayers;
M       = log2(qam_modorder(pdsch.Modulation));   % bits per QAM symbol

% Number of data RE per PRB per layer (DMRS already excluded by nrPDSCHIndices)
nREPerPRB = G / (M * nLayers * nPRB);

%% -- Step 2: compute TBS according to 3GPP TS 38.214 ----------------------
tbs = nrTBS(pdsch.Modulation, nLayers, nPRB, nREPerPRB, tcr);

%% -- Step 3: generate random transport block bits -------------------------
trBits = randi([0 1], tbs, 1);

%% -- Step 4: DL-SCH encode (TB CRC + CB segmentation + LDPC + rate match) -
%  nrDLSCH System Object performs the full DL-SCH encoding chain.
%  Single codeword (cwID=0), single HARQ process, redundancy version 0.
encoder = nrDLSCH;
encoder.MultipleHARQProcesses = false;
encoder.TargetCodeRate        = tcr;
setTransportBlock(encoder, trBits);
codedBits = double(encoder(pdsch.Modulation, nLayers, G, 0));
end
