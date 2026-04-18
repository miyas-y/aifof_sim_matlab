% =========================================================================
%  convert_if_to_rf_envelope.m
%  IF Real Signal → RF Complex Baseband Envelope
%
%  Processing:
%   1. Hilbert transform → analytic signal
%   2. Down-convert by IF carrier → complex baseband envelope
%   3. Mixer conversion loss
%   4. Optional: mixer gain, phase noise, image leakage
%
%  This stage represents the IF-to-RF up-conversion chain at the
%  RAU (Remote Antenna Unit), modeled in the complex envelope domain
%  to avoid the need for very high sample rates at the RF carrier.
%
%  Input:
%   sig_if_rx_from_opt - struct from apply_optical_direct_rx
%                        (.waveform [V], .fs, .fc=IF)
%   prm                - master parameter struct
%
%  Output:
%   sig_rf_env_tx - struct:
%     .waveform   complex RF envelope [V]
%     .fs         sample rate [Hz]
%     .fc         RF carrier frequency [Hz]
%     .domain     "electrical_rf_complex_envelope"
%     .units      "V"
%     .meta       pass-through upstream metadata
%
%  Usage:  sig_rf_env = convert_if_to_rf_envelope(sig_if, prm)
% =========================================================================
function sig_rf_env_tx = convert_if_to_rf_envelope(sig_if_rx_from_opt, prm)

xIf = sig_if_rx_from_opt.waveform(:);
fs  = sig_if_rx_from_opt.fs;
fIF = prm.rfEnvelopeTx.ifFreq_Hz;

useRF           = prm.flags.enableRFImpairments && ~prm.flags.enableIdealOnly;
usePhaseNoise   = useRF && prm.rfEnvelopeTx.enablePhaseNoise;
useImageLeakage = useRF && prm.rfEnvelopeTx.enableImageLeakage;
useMixerGain    = prm.rfEnvelopeTx.enableMixerGain;

N = length(xIf);
t = (0:N-1).' / fs;

%% ── Analytic signal + IF down-conversion ────────────────────────────────
xAnalytic = hilbert(xIf);
xEnv      = xAnalytic .* exp(-1j * 2 * pi * fIF * t);

%% ── Mixer conversion loss ────────────────────────────────────────────────
xEnv = xEnv * 10^(-prm.rfEnvelopeTx.mixerConversionLoss_dB / 20);

%% ── Mixer gain ───────────────────────────────────────────────────────────
if useMixerGain
    xEnv = xEnv * 10^(prm.rfEnvelopeTx.mixerGain_dB / 20);
end

%% ── Image leakage (I/Q mixer imperfection) ────────────────────────────────
% Adds a conjugate component at -fIF offset
if useImageLeakage
    leakLin = 10^(prm.rfEnvelopeTx.imageLeakage_dBc / 20);
    xEnv    = xEnv + leakLin * conj(xEnv);
end

%% ── LO phase noise ────────────────────────────────────────────────────────
if usePhaseNoise && prm.rfEnvelopeTx.phaseNoiseStd_deg > 0
    sigma = deg2rad(prm.rfEnvelopeTx.phaseNoiseStd_deg);
    xEnv  = xEnv .* exp(1j * sigma * randn(size(xEnv)));
end

%% ── Output ───────────────────────────────────────────────────────────────
sig_rf_env_tx = struct();
sig_rf_env_tx.waveform = xEnv;
sig_rf_env_tx.fs       = fs;
sig_rf_env_tx.fc       = prm.rfEnvelopeTx.fcRF_Hz;
sig_rf_env_tx.domain   = "electrical_rf_complex_envelope";
sig_rf_env_tx.units    = "V";
sig_rf_env_tx.meta     = sig_if_rx_from_opt.meta;
end
