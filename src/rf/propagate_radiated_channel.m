% =========================================================================
%  propagate_radiated_channel.m
%  Radiated Wireless Channel Propagation
%
%  Models:
%   1. Free-Space Path Loss (FSPL):
%        L_fs = 20·log10(4π·d·f_c / c)  [dB]
%   2. Propagation delay phase rotation:
%        φ = exp(-j·2π·f_c·τ),  τ = d/c
%   3. RX antenna gain with mismatch loss
%   4. AWGN at specified receive SNR
%
%  Future extensions (flags placeholder):
%   - TDL-A/B/C multipath fading (prm.radiated.enableFading)
%   - Log-normal shadowing
%   - Doppler shift
%
%  Input:
%   sig_rf_env_tx_shaped - struct from apply_tx_frontend_filter
%                          (.waveform = complex RF envelope [V], .fs, .fc)
%   prm                  - master parameter struct
%
%  Output:
%   sig_air_rx - same struct format, .waveform replaced by received signal
%
%  Usage:  sig_air_rx = propagate_radiated_channel(sig_rf_env_tx_shaped, prm)
% =========================================================================
function sig_air_rx = propagate_radiated_channel(sig_rf_env_tx_shaped, prm)

x  = sig_rf_env_tx_shaped.waveform(:);
fc = sig_rf_env_tx_shaped.fc;
d  = prm.radiated.distance_m;
c  = physconst('LightSpeed');

useWireless      = prm.flags.enableWirelessImpairments && ~prm.flags.enableIdealOnly;
useWirelessNoise = useWireless && prm.radiated.enableAWGN;

%% ── 1. Free-space path loss ──────────────────────────────────────────────
Lfs_dB = 20 * log10(4 * pi * d * fc / c);

%% ── 2. Propagation delay phase rotation ─────────────────────────────────
tau      = d / c;
phaseRot = exp(-1j * 2 * pi * fc * tau);

%% ── 3. RX antenna gain + mismatch loss ──────────────────────────────────
rxAntLin = 10^((prm.radiated.rxAntennaGain_dBi - prm.radiated.rxMismatchLoss_dB) / 20);

%% ── 4. Apply path loss, phase rotation, and antenna gain ─────────────────
if useWireless
    y = x * 10^(-Lfs_dB / 20) * phaseRot * rxAntLin;
else
    y = x;   % ideal/passthrough: no path loss, no phase rotation
end

%% ── 5. AWGN at target receive SNR ────────────────────────────────────────
% SNR is defined as received signal power / noise power in signal bandwidth.
% Noise is added as circularly symmetric complex Gaussian (AWGN).
if useWirelessNoise
    Ps     = mean(abs(y).^2);
    snrLin = 10^(prm.radiated.snr_dB / 10);
    Pn     = Ps / snrLin;
    n      = sqrt(Pn / 2) * (randn(size(y)) + 1j * randn(size(y)));
    y      = y + n;
end

%% ── 6. Multipath fading (placeholder) ───────────────────────────────────
if prm.radiated.enableFading
    warning("propagate_radiated_channel: Multipath fading (%s) is not yet implemented.", ...
        prm.radiated.fadingModel);
end

%% ── Output ───────────────────────────────────────────────────────────────
sig_air_rx          = sig_rf_env_tx_shaped;
sig_air_rx.waveform = y;
end
