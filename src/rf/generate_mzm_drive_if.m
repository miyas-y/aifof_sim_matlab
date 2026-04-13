% =========================================================================
%  generate_mzm_drive_if.m
%  MZM Differential IF Drive Signal Generator
%
%  Processing chain:
%   BB waveform (NR baseband) → resample to IF rate → up-convert to IF
%   → driver gain → optional LPF → optional soft limiter
%   → push-pull split: V+ = +Vdiff/2, V- = -Vdiff/2
%
%  Generates the real-valued differential drive voltage for a push-pull MZM.
%  The IF carrier places the NR signal at a convenient intermediate frequency
%  before optical modulation, avoiding low-frequency noise and DC issues.
%
%  Input:
%   sig_nr_tx - NR TX signal struct (.waveform, .sampleRate)
%   prm       - master parameter struct
%
%  Output:
%   sig_mzm_drive_if - struct:
%     .vDiff   differential drive voltage (full swing)  [V]
%     .vPos    positive arm drive V+ = +vDiff/2          [V]
%     .vNeg    negative arm drive V- = -vDiff/2          [V]
%     .fs      IF sample rate [Hz]
%     .fc      IF carrier frequency [Hz]
%     .domain  "electrical_mzm_diff_if"
%     .units   "V"
%     .meta    reference to upstream sig_nr_tx
%
%  Usage:  sig_mzm_drive_if = generate_mzm_drive_if(sig_nr_tx, prm)
% =========================================================================
function sig_mzm_drive_if = generate_mzm_drive_if(sig_nr_tx, prm)

x    = sig_nr_tx.waveform(:);
fsIn = sig_nr_tx.sampleRate;
fsIf = prm.dsp.ifSampleRate_Hz;
fIF  = prm.mzmDrive.ifFreq_Hz;

useRF = prm.flags.enableRFImpairments && ~prm.flags.enableIdealOnly;

%% ── Resample baseband to IF sample rate ──────────────────────────────────
if abs(fsIf - fsIn) > 1
    [p, q] = rat(fsIf / fsIn, 1e-12);
    x = resample(x, p, q);
end

%% ── Up-convert to IF ─────────────────────────────────────────────────────
N = length(x);
t = (0:N-1).' / fsIf;
vDiff = real(x .* exp(1j * 2 * pi * fIF * t));

%% ── Driver gain ──────────────────────────────────────────────────────────
if prm.mzmDrive.enableDriverGain
    vDiff = vDiff * 10^(prm.mzmDrive.driverGain_dB / 20);
end
if prm.mzmDrive.txGain_dB ~= 0
    vDiff = vDiff * 10^(prm.mzmDrive.txGain_dB / 20);
end

%% ── Optional driver LPF ─────────────────────────────────────────────────
if useRF && prm.mzmDrive.enableDriverLPF
    fcut  = prm.mzmDrive.driverLPF_Hz;
    fpass = min(0.90 * fcut, 0.44 * fsIf);
    fstop = min(1.10 * fcut, 0.48 * fsIf);
    d = designfilt('lowpassfir', ...
        'PassbandFrequency',   fpass, ...
        'StopbandFrequency',   fstop, ...
        'PassbandRipple',      0.1, ...
        'StopbandAttenuation', 60, ...
        'SampleRate',          fsIf);
    vDiff = filtfilt(d, vDiff);
end

%% ── Optional driver soft limiter (Rapp model) ────────────────────────────
if useRF && prm.mzmDrive.enableDriverNonlinearity
    Asat = prm.mzmDrive.driverSat_V;
    p    = prm.mzmDrive.driverSmoothness;
    r    = abs(vDiff);
    rOut = r ./ (1 + (r / Asat).^(2 * p)).^(1 / (2 * p));
    vDiff = sign(vDiff) .* rOut;
end

%% ── Push-pull split ──────────────────────────────────────────────────────
vPos = +0.5 * vDiff;
vNeg = -0.5 * vDiff;

%% ── Output ───────────────────────────────────────────────────────────────
sig_mzm_drive_if = struct();
sig_mzm_drive_if.vDiff  = vDiff;
sig_mzm_drive_if.vPos   = vPos;
sig_mzm_drive_if.vNeg   = vNeg;
sig_mzm_drive_if.fs     = fsIf;
sig_mzm_drive_if.fc     = fIF;
sig_mzm_drive_if.domain = "electrical_mzm_diff_if";
sig_mzm_drive_if.units  = "V";
sig_mzm_drive_if.meta   = sig_nr_tx;
end
