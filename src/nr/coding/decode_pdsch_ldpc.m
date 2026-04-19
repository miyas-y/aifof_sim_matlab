% =========================================================================
%  decode_pdsch_ldpc.m
%  3GPP NR PDSCH soft-decision decoder (LLR + LDPC + CRC)
%
%  Processing chain:
%    1. nrPDSCHDecode  : carrier, pdsch, sym -> LLR codewords
%                        (descramble + layer demap + soft demodulate)
%    2. nrDLSCHDecoder : cws -> transport block bits + CRC
%                        (rate recovery + LDPC decode + CRC24A check)
%
%  These two System Objects are the inverse of the TX chain:
%    TX: nrDLSCH (encode_pdsch_ldpc) -> nrPDSCH (generate_pdsch_waveform)
%    RX: nrPDSCHDecode               -> nrDLSCHDecoder  (this file)
%
%  Inputs:
%    carrier   - nrCarrierConfig object (same as used at TX)
%    pdsch     - nrPDSCHConfig object   (same as used at TX)
%    tcr       - target code rate (scalar, must match TX encoder)
%    eqSym     - equalized QAM symbol column vector (complex)
%    noiseVar  - noise variance per complex sample (scalar, >= 0)
%    tbs       - transport block size [bits] (from encode_pdsch_ldpc)
%    maxIter   - maximum LDPC decoder iterations
%    ldpcAlg   - LDPC algorithm string:
%                  "Belief propagation" | "Normalized min-sum" | "Offset min-sum"
%
%  Outputs:
%    trBitsDecoded - decoded transport block bits, column vector length tbs
%    blkCRC        - CRC result: 0 = pass (no error), 1 = fail
%    llr           - per-bit LLR values from nrPDSCHDecode (pre-LDPC)
%
%  Usage:
%    [trBitsDecoded, blkCRC, llr] = decode_pdsch_ldpc( ...
%        carrier, pdsch, tcr, eqSym, noiseVar, tbs, maxIter, ldpcAlg)
% =========================================================================
function [trBitsDecoded, blkCRC, llr] = decode_pdsch_ldpc( ...
        carrier, pdsch, tcr, eqSym, noiseVar, tbs, maxIter, ldpcAlg)

if nargin < 7 || isempty(maxIter),  maxIter = 6;                    end
if nargin < 8 || isempty(ldpcAlg),  ldpcAlg = "Normalized min-sum"; end

noiseVar = max(double(noiseVar), 1e-12);

%% Step 1: PDSCH decode -> LLR codewords
%  nrPDSCHDecode(carrier, pdsch, sym [, nVar]) -> {cws}, symbols
%  cws: 1x1 cell array of LLR column vector (single codeword)
[cws, ~] = nrPDSCHDecode(carrier, pdsch, eqSym(:), noiseVar);
llr = cws{1};

%% Step 2: DL-SCH decode -> transport block bits + CRC
%  Inverse of nrDLSCH used at TX (encode_pdsch_ldpc).
%  rv=0: no HARQ combining (each frame is independent).
dlschDecoder                      = nrDLSCHDecoder;
dlschDecoder.TransportBlockLength = tbs;   % required; determines LDPC base graph
try, dlschDecoder.TargetCodeRate          = tcr;           catch, end
try, dlschDecoder.MultipleHARQProcesses   = false;         catch, end
try, dlschDecoder.LDPCDecodingAlgorithm   = char(ldpcAlg); catch, end
try, dlschDecoder.MaximumLDPCIterationCount = maxIter;     catch, end

[trBitsDecoded, blkCRCBool] = dlschDecoder(cws{1}, pdsch.Modulation, pdsch.NumLayers, 0);
blkCRC = double(blkCRCBool);

%% Output length alignment to TBS
n = min(length(trBitsDecoded), tbs);
out = zeros(tbs, 1);
out(1:n) = double(trBitsDecoded(1:n));
trBitsDecoded = out;
end
