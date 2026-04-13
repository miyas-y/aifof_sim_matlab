% =========================================================================
%  qam_modorder.m
%  Return constellation size M for a given modulation string
%
%  Input:
%   modulation - "QPSK" | "16QAM" | "64QAM" | "256QAM"  (case-insensitive)
%
%  Output:
%   M          - constellation size (4 / 16 / 64 / 256)
%
%  Usage:  M = qam_modorder("256QAM")  % -> 256
% =========================================================================
function M = qam_modorder(modulation)
switch upper(string(modulation))
    case "QPSK",   M = 4;
    case "16QAM",  M = 16;
    case "64QAM",  M = 64;
    case "256QAM", M = 256;
    otherwise
        error("qam_modorder: Unsupported modulation '%s'", modulation);
end
end
