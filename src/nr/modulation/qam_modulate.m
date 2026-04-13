% =========================================================================
%  qam_modulate.m
%  Gray-coded QAM modulator matching 3GPP TS 38.211 Table 7.3.1.2-x
%
%  Supported: QPSK (M=4), 16QAM (M=16), 64QAM (M=64), 256QAM (M=256)
%
%  Inputs:
%   bits       - column bit vector, length must be k*log2(M)
%   modulation - "QPSK" | "16QAM" | "64QAM" | "256QAM"
%
%  Output:
%   sym        - complex column vector of QAM symbols (unit average power)
%
%  Usage:  sym = qam_modulate(bits, "256QAM")
% =========================================================================
function sym = qam_modulate(bits, modulation)
bits = double(bits(:));

switch upper(string(modulation))

    % -- QPSK ------------------------------------------------------------
    % b0 b1  ->  I = 1-2*b0,  Q = 1-2*b1
    case "QPSK"
        b = reshape(bits, 2, []).';
        I = 1 - 2 * b(:, 1);
        Q = 1 - 2 * b(:, 2);
        sym = (I + 1j * Q) / sqrt(2);

    % -- 16QAM -----------------------------------------------------------
    % b0 b1 b2 b3  ->  3GPP Gray-coded PAM-4 per dimension
    case "16QAM"
        b  = reshape(bits, 4, []).';
        b0 = b(:,1); b1 = b(:,2);
        b2 = b(:,3); b3 = b(:,4);
        I  = (1 - 2 * b0) .* (2 - (1 - 2 * b1));
        Q  = (1 - 2 * b2) .* (2 - (1 - 2 * b3));
        sym = (I + 1j * Q) / sqrt(10);

    % -- 64QAM -----------------------------------------------------------
    % b0..b5  ->  Gray-coded PAM-8 per dimension
    case "64QAM"
        b  = reshape(bits, 6, []).';
        I  = gray_pam8(b(:, 1:3));
        Q  = gray_pam8(b(:, 4:6));
        sym = (I + 1j * Q) / sqrt(42);

    % -- 256QAM ----------------------------------------------------------
    % b0..b7  ->  Gray-coded PAM-16 per dimension
    % 3GPP TS 38.211 Table 7.3.1.2-5
    % Average power per dimension = 85  ->  total = 170  ->  norm sqrt(170)
    case "256QAM"
        b  = reshape(bits, 8, []).';
        I  = gray_pam16(b(:, 1:4));
        Q  = gray_pam16(b(:, 5:8));
        sym = (I + 1j * Q) / sqrt(170);

    otherwise
        error("qam_modulate: Unsupported modulation '%s'", modulation);
end
end


% -- Gray-coded PAM-8 (sub-function) --------------------------------------
% Maps 3-bit Gray code to PAM-8 levels {-7,-5,-3,-1,+1,+3,+5,+7}
% Order matches 3GPP TS 38.211 Table 7.3.1.2-3
function a = gray_pam8(b)
idx = bi2de(b, 'left-msb');           % Gray code index  0..7
map = [-7, -5, -1, -3, 7, 5, 1, 3];  % 3GPP Gray -> level mapping
a   = map(idx + 1).';
end


% -- Gray-coded PAM-16 (sub-function) -------------------------------------
% Maps 4-bit Gray code to PAM-16 levels {+-1,+-3,+-5,+-7,+-9,+-11,+-13,+-15}
% Order matches 3GPP TS 38.211 Table 7.3.1.2-5
%
% Derived from:  a = (1-2*b0)*(8-(1-2*b1)*(4-(1-2*b2)*(2-(1-2*b3))))
%
% 4-bit binary index -> level:
%   0->+5   1->+7   2->+3   3->+1   4->+11  5->+9   6->+13  7->+15
%   8->-5   9->-7  10->-3  11->-1  12->-11 13->-9  14->-13 15->-15
function a = gray_pam16(b)
idx = bi2de(b, 'left-msb');   % 4-bit index 0..15
map = [5, 7, 3, 1, 11, 9, 13, 15, -5, -7, -3, -1, -11, -9, -13, -15];
a   = map(idx + 1).';
end
