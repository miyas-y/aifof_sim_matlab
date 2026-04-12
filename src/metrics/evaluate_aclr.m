% =========================================================================
%  evaluate_aclr.m
%  Adjacent Channel Leakage power Ratio (ACLR) Evaluation
%
%  Computes ACLR from the power spectral density of the complex RF envelope.
%  Follows 3GPP TS 38.101 / TS 38.104 definition:
%
%   ACLR = P_main_channel / P_adjacent_channel  [dBc]
%
%  Integration bands (complex envelope, centered at DC):
%   Main channel:  |f| ≤ BW/2
%   Lower adj.:    |f + BW| ≤ BW/2   (centered at -BW)
%   Upper adj.:    |f - BW| ≤ BW/2   (centered at +BW)
%
%  Note: ACLR > 0 dBc means main channel is stronger than adjacent.
%        3GPP minimum requirement: ACLR ≥ 45 dBc (FR1, TS 38.104 §6.6.3)
%
%  Input:
%   sig_rf_env_tx_shaped - RF envelope signal struct (.waveform, .fs)
%   prm                  - master parameter struct (.waveform.channelBW_Hz)
%
%  Output:
%   aclr_dB  - ACLR relative to worst adjacent channel [dBc]
%
%  Usage:  aclr_dB = evaluate_aclr(sig_rf_env_tx_shaped, prm)
% =========================================================================
function aclr_dB = evaluate_aclr(sig_rf_env_tx_shaped, prm)

x  = sig_rf_env_tx_shaped.waveform(:);
fs = sig_rf_env_tx_shaped.fs;
bw = prm.waveform.channelBW_Hz;

%% ── PSD estimation (Welch) ───────────────────────────────────────────────
nfft     = 2^nextpow2(max(4096, length(x)));
win_len  = min(1024, length(x));
overlap  = round(win_len / 2);

[pxx, f] = pwelch(x, hann(win_len), overlap, nfft, fs, 'centered');

%% ── Integration masks ────────────────────────────────────────────────────
mainMask = abs(f) <= bw / 2;
adjMask1 = abs(f - bw) <= bw / 2;   % Upper adjacent channel
adjMask2 = abs(f + bw) <= bw / 2;   % Lower adjacent channel

%% ── Integrated power ─────────────────────────────────────────────────────
% Use trapz for accurate integration with non-uniform bin widths (edge bins)
Pmain = trapz(f(mainMask), pxx(mainMask)) + eps;
Padj1 = trapz(f(adjMask1), pxx(adjMask1)) + eps;
Padj2 = trapz(f(adjMask2), pxx(adjMask2)) + eps;
Padj  = max(Padj1, Padj2);   % Worst-case adjacent channel

%% ── ACLR ─────────────────────────────────────────────────────────────────
aclr_dB = 10 * log10(Pmain / Padj);
end
