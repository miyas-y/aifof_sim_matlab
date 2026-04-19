% =========================================================================
%  decode_pdcch_polar.m
%  3GPP NR PDCCH soft-decision Polar decoder  (3GPP TS 38.212 Sec. 5.3 / 7.3.2)
%
%  Chain (inverse of encode_pdcch_polar + nrPDCCH):
%    eqSym  (equalized QPSK symbols -- still scrambled)
%      -> Soft QPSK demodulation  [nrSymbolDemodulate -> per-bit LLRs]
%      -> Descrambling            [nrPRBS, TS 38.211 Sec.7.3.2.3]
%      -> Rate recovery           [nrRateRecoverPolar]
%      -> Polar SCL decoding      [nrPolarDecode, list size L]
%      -> RNTI unmasking (XOR)    [undo RNTI CRC mask]
%      -> CRC24C check & strip    [nrCRCDecode]
%    -> dciBitsDecoded (K_dci bits), blkCRC
%
%  Scrambling note:
%    nrPDCCH at TX applies PDCCH scrambling BEFORE QPSK modulation.
%    Equalized symbols are therefore in the scrambled bit domain.
%    Scrambling must be inverted on the LLR before Polar decoding.
%
%    Scrambling init (TS 38.211 Eq. 7.3.2.3-1):
%      c_init = n_RNTI * 2^16 + n_id
%    where n_id = pdcch-DMRS-ScramblingID if configured, else N_ID_cell.
%    LLR descramble: llr_des(i) = llr(i) * (1 - 2*c(i))
%      (flips LLR sign where scrambling bit c(i)=1)
%
%  Inputs:
%    eqSym    - equalized QPSK symbol column vector (complex)
%    noiseVar - noise variance per complex sample (scalar >= 0)
%    K        - Polar info word length = K_dci + 24 (from encoder output)
%    N        - Polar code length (from encoder output)
%    K_dci    - original DCI payload length [bits]
%    rnti     - UE RNTI used at encoding (for scrambling + CRC unmasking)
%    nID      - scrambling n_id (= carrier.NCellID unless CORESET overrides)
%    L        - SCL list size (default: 8; 3GPP NR typically uses 8)
%
%  Outputs:
%    dciBitsDecoded - decoded DCI payload bits, column vector length K_dci
%    blkCRC         - 0 = CRC passed (no error), 1 = CRC failed
%    llr            - per-bit LLR values BEFORE descrambling (raw soft demod)
%
%  Usage:
%    [dciBitsDecoded, blkCRC, llr] = decode_pdcch_polar( ...
%        eqSym, noiseVar, K, N, K_dci, rnti, nID, L)
% =========================================================================
function [dciBitsDecoded, blkCRC, llr] = decode_pdcch_polar( ...
        eqSym, noiseVar, K, N, K_dci, rnti, nID, L)

if nargin < 6 || isempty(rnti), rnti = 1;  end
if nargin < 7 || isempty(nID),  nID  = 0;  end
if nargin < 8 || isempty(L),    L    = 8;  end

noiseVar = max(double(noiseVar), 1e-12);
E = 2 * numel(eqSym);   % QPSK: 2 LLR bits per complex symbol

%% -- Step 1: Soft QPSK demodulation (symbols -> LLRs) --------------------
%  Output LLRs are in the SCRAMBLED bit domain (nrPDCCH scrambles at TX).
%  Positive LLR => bit more likely 0, negative LLR => bit more likely 1.
llr = nrSymbolDemodulate(eqSym(:), 'QPSK', noiseVar);

%% -- Step 2: PDCCH descrambling (TS 38.211 Sec. 7.3.2.3) -----------------
%  Scrambling init: c_init = n_RNTI * 2^16 + n_id
%  LLR sign flip: llr_des(i) = llr(i) * (1 - 2*c(i))
%    c(i)=0 -> keep,  c(i)=1 -> flip sign (equivalent to bit XOR in hard domain)
c_init = mod(rnti * 2^16 + nID, 2^31);
cseq   = double(nrPRBS(c_init, E));       % E-length binary scrambling sequence
llr_des = llr(:) .* (1 - 2 * cseq);      % LLR-domain descrambling

%% -- Step 3: Rate recovery (undo rate matching) ---------------------------
%  Maps E descrambled LLRs back to N LLRs for the Polar decoder.
%  iBIL = true for DCI (same flag as in nrRateMatchPolar at TX).
llrN = nrRateRecoverPolar(llr_des, K, N, true);

%% -- Step 4: Polar SCL decoding ------------------------------------------
%  nrPolarDecode: N LLRs -> K decoded bits (info word including CRC24C)
%  L = list size for Successive Cancellation List decoding
decodedWithCRC = nrPolarDecode(llrN, K, N, L);
decodedWithCRC = double(decodedWithCRC(:));

%% -- Step 5: RNTI unmasking ----------------------------------------------
%  Reverse the RNTI XOR applied during encoding (last 16 bits of CRC24C).
%  TS 38.212 Sec. 7.3.2: c_rnti XOR last 16 CRC bits.
mask = double(de2bi(rnti, 16, 'left-msb')');
decodedWithCRC(K-15 : K) = xor(decodedWithCRC(K-15 : K), mask);

%% -- Step 6: CRC24C check and strip ---------------------------------------
%  nrCRCDecode: removes 24 CRC bits and checks; err=0 means CRC passed
[dciBitsDecoded, crcErr] = nrCRCDecode(decodedWithCRC, '24C');
blkCRC = double(crcErr ~= 0);   % 0 = pass, 1 = fail

%% -- Output length alignment to K_dci ------------------------------------
dciBitsDecoded = double(dciBitsDecoded(:));
n = min(length(dciBitsDecoded), K_dci);
out = zeros(K_dci, 1);
out(1:n) = dciBitsDecoded(1:n);
dciBitsDecoded = out;
end
