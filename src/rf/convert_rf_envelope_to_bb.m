% =========================================================================
%  convert_rf_envelope_to_bb.m
%  RF Complex Envelope → NR Baseband
%
%  Applies optional RX impairments in order:
%   1. CFO (carrier frequency offset rotation)
%   2. Phase noise (random phase jitter)
%   3. IQ imbalance (amplitude + phase mismatch in demodulator)
%   4. DC offset
%   5. Resampling to NR baseband sample rate
%
%  IQ imbalance model (Valkama et al.):
%   x_out = α·x + β·conj(x)
%   α = 0.5·(g·exp(-jφ/2) + exp(+jφ/2))
%   β = 0.5·(g·exp(-jφ/2) - exp(+jφ/2))
%   where g = amplitude imbalance (linear), φ = phase imbalance [rad]
%
%  BUG FIX vs. original:
%   - sig_nr_bb_rx.kind = meta.kind  (field 'kind' does not exist)
%     → replaced with sig_nr_bb_rx.channelType = meta.channelType
%
%  Input:
%   sig_rf_env_rx_eq - struct from apply_rx_frontend_equivalent
%                      (.waveform = complex envelope, .fs, .meta)
%   prm              - master parameter struct
%
%  Output:
%   sig_nr_bb_rx - struct:
%     .waveform     complex NR baseband signal
%     .sampleRate   NR baseband sample rate [Hz]
%     .channelType  "PDSCH" | "PDCCH"  (from meta)
%     .meta         pass-through upstream metadata (sig_nr_tx)
%
%  Usage:  sig_nr_bb_rx = convert_rf_envelope_to_bb(sig_rf_env_rx_eq, prm)
% =========================================================================
function sig_nr_bb_rx = convert_rf_envelope_to_bb(sig_rf_env_rx_eq, prm)

x    = sig_rf_env_rx_eq.waveform(:);
fsIn = sig_rf_env_rx_eq.fs;

% Target sample rate = NR baseband sample rate (set by nrOFDMInfo in TX)
fsOut = sig_rf_env_rx_eq.meta.sampleRate;

useRF          = prm.flags.enableRFImpairments && ~prm.flags.enableIdealOnly;
useCFO         = useRF && prm.ifRx.enableCFO;
useIQImbalance = useRF && prm.ifRx.enableIQImbalance;
useDCOffset    = useRF && prm.ifRx.enableDCOffset;
usePhaseNoise  = useRF && prm.ifRx.enablePhaseNoise;

N = length(x);
t = (0:N-1).' / fsIn;

%% ── 1. Carrier frequency offset ─────────────────────────────────────────
if useCFO && prm.ifRx.cfo_Hz ~= 0
    x = x .* exp(1j * 2 * pi * prm.ifRx.cfo_Hz * t);
end

%% ── 2. Phase noise (oscillator jitter) ───────────────────────────────────
if usePhaseNoise && prm.ifRx.phaseNoiseStd_deg > 0
    sigma = deg2rad(prm.ifRx.phaseNoiseStd_deg);
    x     = x .* exp(1j * sigma * randn(size(x)));
end

%% ── 3. IQ imbalance ──────────────────────────────────────────────────────
% Models amplitude and phase mismatch in the I/Q demodulator
if useIQImbalance
    g   = 10^(prm.ifRx.iqAmpImbalance_dB / 20);
    phi = deg2rad(prm.ifRx.iqPhaseImbalance_deg);
    alpha = 0.5 * (g * exp(-1j * phi / 2) + exp(+1j * phi / 2));
    beta  = 0.5 * (g * exp(-1j * phi / 2) - exp(+1j * phi / 2));
    x = alpha .* x + beta .* conj(x);
end

%% ── 4. DC offset ─────────────────────────────────────────────────────────
if useDCOffset
    x = x + complex(prm.ifRx.dcOffset_I, prm.ifRx.dcOffset_Q);
end

%% ── 5. Resample to NR baseband sample rate ───────────────────────────────
if abs(fsOut - fsIn) > 1
    [p, q] = rat(fsOut / fsIn, 1e-12);
    x = resample(x, p, q);
end

%% ── Output ───────────────────────────────────────────────────────────────
% BUG FIX: original used meta.kind (non-existent field).
% meta is sig_nr_tx, which has field .channelType.
sig_nr_bb_rx = struct();
sig_nr_bb_rx.waveform     = x;
sig_nr_bb_rx.sampleRate   = fsOut;
sig_nr_bb_rx.channelType  = sig_rf_env_rx_eq.meta.channelType;
sig_nr_bb_rx.meta         = sig_rf_env_rx_eq.meta;
end
