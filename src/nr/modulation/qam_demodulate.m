% =========================================================================
%  qam_demodulate.m
%  Gray-coded QAM hard-decision demodulator (inverse of qam_modulate)
%
%  Supported: QPSK (M=4), 16QAM (M=16), 64QAM (M=64)
%
%  Inputs:
%   sym        - complex column vector of equalized QAM symbols
%   modulation - "QPSK" | "16QAM" | "64QAM"
%
%  Output:
%   bits       - hard-decision bit column vector
%
%  Usage:  bits = qam_demodulate(sym, "64QAM")
% =========================================================================
function bits = qam_demodulate(sym, modulation)
sym = sym(:);

switch upper(string(modulation))

    % ── QPSK ────────────────────────────────────────────────────────────
    case "QPSK"
        bI   = double(real(sym) < 0);
        bQ   = double(imag(sym) < 0);
        bits = reshape([bI.'; bQ.'], [], 1);

    % ── 16QAM ───────────────────────────────────────────────────────────
    case "16QAM"
        s    = sym * sqrt(10);
        bits = zeros(4 * length(s), 1);
        for k = 1:length(s)
            bits(4*k-3 : 4*k) = demap_16qam(s(k));
        end

    % ── 64QAM ───────────────────────────────────────────────────────────
    case "64QAM"
        s    = sym * sqrt(42);
        bits = zeros(6 * length(s), 1);
        for k = 1:length(s)
            bits(6*k-5 : 6*k) = demap_64qam(s(k));
        end

    otherwise
        error("qam_demodulate: Unsupported modulation '%s'", modulation);
end
end


% =========================================================================
%  demap_16qam  —  Hard-decision demapper for one 16QAM symbol → 4 bits
%  Decision boundaries at ±2 (unnormalized by sqrt(10))
% =========================================================================
function b = demap_16qam(s)
re = real(s);
im = imag(s);

if     re < -2,  bI = [1; 1];
elseif re <  0,  bI = [1; 0];
elseif re <  2,  bI = [0; 0];
else,            bI = [0; 1];
end

if     im < -2,  bQ = [1; 1];
elseif im <  0,  bQ = [1; 0];
elseif im <  2,  bQ = [0; 0];
else,            bQ = [0; 1];
end

b = [bI; bQ];
end


% =========================================================================
%  demap_64qam  —  Hard-decision demapper for one 64QAM symbol → 6 bits
%  PAM-8 levels {-7,-5,-3,-1,+1,+3,+5,+7} with 3GPP Gray coding
% =========================================================================
function b = demap_64qam(s)
levels   = [-7, -5, -3, -1, 1, 3, 5, 7];
% Inverse of gray_pam8: map(idx+1) gives level for binary index idx.
% map = [-7,-5,-1,-3,7,5,1,3]  →  level-to-bits inverse:
%   -7: idx=0 → bits 000,  -5: idx=1 → bits 001,  -3: idx=3 → bits 011
%   -1: idx=2 → bits 010,  +1: idx=6 → bits 110,  +3: idx=7 → bits 111
%   +5: idx=5 → bits 101,  +7: idx=4 → bits 100
grayBits = [0 0 0; ...   % -7
            0 0 1; ...   % -5
            0 1 1; ...   % -3
            0 1 0; ...   % -1
            1 1 0; ...   % +1
            1 1 1; ...   % +3
            1 0 1; ...   % +5
            1 0 0];      % +7

[~, iI] = min(abs(real(s) - levels));
[~, iQ] = min(abs(imag(s) - levels));

b = [grayBits(iI, :), grayBits(iQ, :)].';
end
