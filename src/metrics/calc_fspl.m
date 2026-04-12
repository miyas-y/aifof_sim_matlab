% =========================================================================
%  calc_fspl.m
%  Free-Space Path Loss (Friis transmission equation)
%
%  L_FSPL = 20·log10(4π·d·f / c)  [dB]
%
%  Inputs:
%   d_m    - distance [m]
%   f_Hz   - carrier frequency [Hz]
%   c_m_s  - speed of light [m/s]  (pass physconst("LightSpeed"))
%
%  Output:
%   Lfs_dB - free-space path loss [dB]  (positive value = loss)
%
%  Usage:
%   Lfs = calc_fspl(100, 700e6, physconst("LightSpeed"))
% =========================================================================
function Lfs_dB = calc_fspl(d_m, f_Hz, c_m_s)
Lfs_dB = 20 * log10(4 * pi * d_m * f_Hz / c_m_s);
end
