% =========================================================================
%  apply_tx_frontend_filter.m
%  TX Frontend Spectral Shaping Filter + TX Gain + Antenna Gain
%
%  Applies a linear-phase FIR lowpass filter (channel bandwidth) to the
%  complex RF envelope to suppress out-of-band emissions, followed by
%  scalar gain terms for TX amplifier and antenna.
%
%  Input:
%   sig_rf_env_tx_nl - struct from apply_tx_frontend_nonlinearity
%   prm              - master parameter struct
%
%  Output:
%   sig_rf_env_tx_shaped - same struct format, .waveform updated
%
%  Usage:  sig_out = apply_tx_frontend_filter(sig_in, prm)
% =========================================================================
function sig_rf_env_tx_shaped = apply_tx_frontend_filter(sig_rf_env_tx_nl, prm)

x  = sig_rf_env_tx_nl.waveform(:);
fs = sig_rf_env_tx_nl.fs;

useRF       = prm.flags.enableRFImpairments && ~prm.flags.enableIdealOnly;
useTxFilter = useRF && prm.txFrontend.enableFilter;

%% ── Channel-select BPF (modeled as LPF on complex envelope) ─────────────
if useTxFilter
    bw    = prm.txFrontend.filterBw_Hz;
    fpass = min(0.55 * bw, 0.44 * fs);
    fstop = min(0.75 * bw, 0.48 * fs);
    d = designfilt('lowpassfir', ...
        'PassbandFrequency',   fpass, ...
        'StopbandFrequency',   fstop, ...
        'PassbandRipple',      0.1, ...
        'StopbandAttenuation', 60, ...
        'SampleRate',          fs);
    x = filtfilt(d, x);
end

%% ── TX gain + antenna gain (with mismatch loss) ──────────────────────────
gainLin = 10^(prm.txFrontend.txGain_dB / 20);
antLin  = 10^((prm.txFrontend.antennaGain_dBi - prm.txFrontend.mismatchLoss_dB) / 20);

sig_rf_env_tx_shaped          = sig_rf_env_tx_nl;
sig_rf_env_tx_shaped.waveform = x * gainLin * antLin;
end
