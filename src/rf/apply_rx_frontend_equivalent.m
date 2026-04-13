% =========================================================================
%  apply_rx_frontend_equivalent.m
%  RX Frontend Equivalent Model
%
%  Processing chain:
%   1. LNA gain (scalar)
%   2. Receiver noise figure (physical kTB model)
%   3. Channel-select BPF  (modeled as LPF on complex envelope)
%   4. Optional CFO rotation
% =========================================================================
function sig_rf_env_rx_eq = apply_rx_frontend_equivalent(sig_air_rx, prm)

x  = sig_air_rx.waveform(:);
fs = sig_air_rx.fs;

useRF    = prm.flags.enableRFImpairments  && ~prm.flags.enableIdealOnly;
useNoise = prm.flags.enableReceiverNoise  && ~prm.flags.enableIdealOnly;

useRxGain   = useRF && prm.rxFrontend.enableGain;
useRxNF     = useRF && useNoise && prm.rxFrontend.enableNF;
useRxFilter = useRF && prm.rxFrontend.enableFilter;
useRxCFO    = useRF && prm.rxFrontend.enableCFO;

if useRxGain
    x = x * 10^(prm.rxFrontend.rxGain_dB / 20);
end

if useRxNF
    k_B  = 1.380649e-23;
    T_K  = 290;
    NF   = 10^(prm.rxFrontend.noiseFigure_dB / 10);
    bw   = prm.rxFrontend.filterBw_Hz;
    Pn   = k_B * T_K * bw * (NF - 1);
    n    = sqrt(Pn / 2) * (randn(size(x)) + 1j * randn(size(x)));
    x    = x + n;
end

if useRxFilter
    bw     = prm.rxFrontend.filterBw_Hz;
    halfBw = bw / 2;
    % Preserve most of the occupied NR channel. The previous 0.60*halfBw
    % passband was narrow enough to warp the outer subcarriers.
    fpass = min(0.90 * halfBw, 0.44 * fs);
    fstop = min(1.20 * halfBw, 0.48 * fs);
    d = designfilt('lowpassfir', ...
        'PassbandFrequency',   fpass, ...
        'StopbandFrequency',   fstop, ...
        'PassbandRipple',      0.1, ...
        'StopbandAttenuation', 60, ...
        'SampleRate',          fs);
    x = filtfilt(d, x);
end

if useRxCFO && prm.rxFrontend.cfo_Hz ~= 0
    N = length(x);
    t = (0:N-1).' / fs;
    x = x .* exp(1j * 2 * pi * prm.rxFrontend.cfo_Hz * t);
end

sig_rf_env_rx_eq = struct();
sig_rf_env_rx_eq.waveform = x;
sig_rf_env_rx_eq.fs       = fs;
sig_rf_env_rx_eq.fc       = sig_air_rx.fc;
sig_rf_env_rx_eq.domain   = sig_air_rx.domain;
sig_rf_env_rx_eq.units    = sig_air_rx.units;
sig_rf_env_rx_eq.meta     = sig_air_rx.meta;
end