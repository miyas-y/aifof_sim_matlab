% =========================================================================
%  apply_optical_direct_rx.m
%  Optical Direct-Detection Receiver  (PIN Photodetector + TIA)
%
%  Signal chain:
%   P_opt(t) → I_pd = R·P(t)  →  AC-couple  →  + shot noise
%            → + thermal/TIA noise  →  V_out = G_TIA · I
%            → anti-aliasing LPF    →  output
%
%  Noise models:
%   Shot noise:    σ²_shot = 2·q·(R·<P> + I_dark)·B
%   Thermal noise: σ²_V    = 4·k_B·T·R_L·F·B  → referred to input: σ_I = σ_V/R_L
%   (both are AWGN, white over bandwidth B)
%
%  Input:
%   sig_opt_rx_in - struct from propagate_fiber_ssmf (.waveform, .fs, .meta)
%   prm           - master parameter struct
%
%  Output:
%   sig_if_rx_from_opt - struct:
%     .waveform   TIA output voltage at IF [V]
%     .fs         sample rate [Hz]
%     .fc         IF carrier frequency [Hz]
%     .domain     "electrical_if_real"
%     .units      "V"
%     .meta       pass-through upstream metadata
%
%  Usage:  sig_if = apply_optical_direct_rx(sig_opt_rx_in, prm)
% =========================================================================
function sig_if_rx_from_opt = apply_optical_direct_rx(sig_opt_rx_in, prm)

P  = sig_opt_rx_in.waveform(:);
fs = sig_opt_rx_in.fs;

useOptical      = prm.flags.enableOpticalImpairments && ~prm.flags.enableIdealOnly;
useNoise        = prm.flags.enableReceiverNoise      && ~prm.flags.enableIdealOnly;
useShotNoise    = useOptical && useNoise && prm.opticalRx.enableShotNoise;
useThermalNoise = useOptical && useNoise && prm.opticalRx.enableThermalNoise;
useOptRxLPF     = useOptical && prm.opticalRx.enableRxElectricalLPF;

% Physical constants
q_C = 1.602176634e-19;   % Elementary charge [C]
k_B = 1.380649e-23;      % Boltzmann constant [J/K]
T_K = 290;               % Noise temperature [K]

R     = prm.opticalRx.pdResponsivity_A_W;
G_TIA = prm.opticalRx.tiaGain_V_A;
R_L   = prm.opticalRx.loadOhm;
F     = 10^(prm.opticalRx.noiseFigure_dB / 10);
B     = min(prm.opticalRx.rxElecBW_Hz, fs / 2);

%% ── Photocurrent ─────────────────────────────────────────────────────────
iSig = R * P;

% AC-couple: remove optical DC (bias point photocurrent)
iSig = iSig - mean(iSig);

%% ── Shot noise ───────────────────────────────────────────────────────────
% Depends on average photocurrent (including dark current)
if useShotNoise
    I_avg     = R * mean(P) + prm.opticalRx.pdDarkCurrent_A;
    sigmaShot = sqrt(2 * q_C * I_avg * B);
    iSig      = iSig + sigmaShot * randn(size(iSig));
end

%% ── Thermal / TIA noise (input-referred current noise) ───────────────────
if useThermalNoise
    sigmaV = sqrt(4 * k_B * T_K * R_L * F * B);
    sigmaI = sigmaV / R_L;
    iSig   = iSig + sigmaI * randn(size(iSig));
end

%% ── TIA voltage output ───────────────────────────────────────────────────
vOut = G_TIA * iSig;

%% ── Anti-aliasing / channel-select LPF ──────────────────────────────────
if useOptRxLPF
    fcut  = prm.opticalRx.rxElectricalLPF_Hz;
    fpass = min(0.90 * fcut, 0.44 * fs);
    fstop = min(1.10 * fcut, 0.48 * fs);
    d = designfilt('lowpassfir', ...
        'PassbandFrequency',   fpass, ...
        'StopbandFrequency',   fstop, ...
        'PassbandRipple',      0.1, ...
        'StopbandAttenuation', 60, ...
        'SampleRate',          fs);
    vOut = filtfilt(d, vOut);
end

%% ── Output ───────────────────────────────────────────────────────────────
sig_if_rx_from_opt = struct();
sig_if_rx_from_opt.waveform = vOut;
sig_if_rx_from_opt.fs       = fs;
sig_if_rx_from_opt.fc       = prm.mzmDrive.ifFreq_Hz;
sig_if_rx_from_opt.domain   = "electrical_if_real";
sig_if_rx_from_opt.units    = "V";
sig_if_rx_from_opt.meta     = sig_opt_rx_in.meta;
end
