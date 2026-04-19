% =========================================================================
%  encode_pdcch_polar.m
%  3GPP NR PDCCH Polar encoder  (3GPP TS 38.212 Sec. 5.3 / 7.3.2)
%
%  Chain:
%    dciBits  (K_dci bits)
%      -> CRC24C attachment           [nrCRCEncode, poly '24C']
%      -> RNTI masking (XOR last 16b) [3GPP TS 38.212 Sec. 7.3.2]
%      -> Polar encoding              [nrPolarEncode]
%      -> Rate matching               [nrRateMatchPolar]
%    -> codedBits  (E bits, ready for nrPDCCH QPSK mapping)
%
%  Key difference from PDSCH:
%    PDSCH  -> LDPC  (long transport blocks)
%    PDCCH  -> Polar (short DCI payloads, 20-150 bits)
%
%  Inputs:
%    dciBits  - DCI payload bit column vector (K_dci bits)
%    E        - rate-matched output length = 2 * nDataRE (QPSK)
%    rnti     - UE RNTI for CRC masking (integer, e.g. 1)
%
%  Outputs:
%    codedBits  - Polar-encoded+rate-matched bits, length E
%    K          - Polar code info word length (K_dci + 24 CRC bits)
%    N          - Polar codeword length (power of 2)
%
%  Usage:
%    [codedBits, K, N] = encode_pdcch_polar(dciBits, E, rnti)
% =========================================================================
function [codedBits, K, N] = encode_pdcch_polar(dciBits, E, rnti)

if nargin < 3 || isempty(rnti),  rnti = 1;  end

dciBits = double(dciBits(:));
K_dci   = length(dciBits);

%% -- Step 1: CRC24C attachment -------------------------------------------
bitsWithCRC = nrCRCEncode(dciBits, '24C');
K = length(bitsWithCRC);   % K = K_dci + 24

%% -- Step 2: RNTI masking (XOR last 16 CRC bits with RNTI) ---------------
%  3GPP TS 38.212 Sec 7.3.2: c_rnti XOR last 16 bits of CRC
mask = double(de2bi(rnti, 16, 'left-msb')');  % 16-bit mask
bitsWithCRC(K-15 : K) = xor(bitsWithCRC(K-15 : K), mask);

%% -- Step 3: Polar code length N -----------------------------------------
%  3GPP TS 38.212 Sec. 5.3.1 (simplified for PDCCH, nMax=9)
N = pdcch_polar_n(K, E);

%% -- Step 4: Polar encoding ----------------------------------------------
%  nrPolarEncode: K info bits (with CRC) -> N-length codeword
polarCW = nrPolarEncode(bitsWithCRC, N);

%% -- Step 5: Rate matching -----------------------------------------------
%  nrRateMatchPolar: N bits -> E bits (puncturing/shortening/repetition)
%  nMax=9 (DCI), iBIL=true (DCI interleaving enabled per 3GPP)
codedBits = nrRateMatchPolar(polarCW, K, E, 9, true);
codedBits = double(codedBits(:));
end


% -------------------------------------------------------------------------
%  pdcch_polar_n  --  Compute Polar code length N for PDCCH
%  Simplified from 3GPP TS 38.212 Sec. 5.3.1
%  nMax = 9  (log2(N) <= 9, so N <= 512) for DCI
% -------------------------------------------------------------------------
function N = pdcch_polar_n(K, E)
nMax = 9;
nMin = 5;

% n1 from rate-matched length
n1 = ceil(log2(E));
if E <= (9/8) * 2^(n1 - 1)
    n1 = n1 - 1;
end

% n2 from info word length (approximation of 3GPP Table 5.3.1-1)
if K <= 8
    rMin = 1/8;
else
    rMin = 1/4;
end
n2 = ceil(log2(K / rMin));

% final n
n = max(min(max(n1, n2), nMax), nMin);
N = 2^n;
end
