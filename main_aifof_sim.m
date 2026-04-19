function [metrics, rxResult, signals, prm] = main_aifof_sim(varargin)
% =========================================================================
%  main_aifof_sim.m
%  IM/DD Analog Radio Over Fiber (A-RoF) + Wireless NR End-to-End Simulation
%
%  Usage examples:
%    main_aifof_sim
%    main_aifof_sim("channelType","PDSCH","mode","full","enablePlots",false)
%    main_aifof_sim("mode","full","paIBO_dB",6)
%    [metrics, rxResult, signals, prm] = main_aifof_sim("mode","ideal")
%
%  Name-value options:
%    "channelType"          : "PDSCH" | "PDCCH"
%    "mode"                 : "ideal" | "optical_only" | "full"
%    "enablePlots"          : true | false
%    "ifFreq_Hz"            : MZM drive IF frequency [Hz]
%    "fiberLength_m"        : fiber length [m]
%    "snr_dB"               : wireless receive SNR [dB]
%    "driveSwingVpifrac"    : MZM drive swing normalized by Vpi
%    "enableTxPA"           : enable TX PA block
%    "enableTxNonlinearity" : enable PA nonlinearity
%    "paIBO_dB"             : PA input back-off [dB]
%    "enableTxFilter"       : enable TX frontend filter
%    "enableWirelessAWGN"   : enable wireless AWGN
%    "enableRxNF"           : enable RX noise figure
%    "nFrames"              : number of frames to simulate (overrides init_params)
%
%  Notes:
%    - paIBO_dB is interpreted as input back-off for the PA Rapp model.
%    - Larger paIBO_dB => larger saturation margin => more linear operation.
% =========================================================================
addpath(genpath(fileparts(mfilename('fullpath'))));

defaults = struct( ...
    'channelType', "PDSCH", ...
    'mode', "full", ...
    'enablePlots', [], ...
    'ifFreq_Hz', [], ...
    'fiberLength_m', [], ...
    'snr_dB', [], ...
    'driveSwingVpifrac', [], ...
    'enableTxPA', [], ...
    'enableTxNonlinearity', [], ...
    'paIBO_dB', [], ...
    'enableTxFilter', [], ...
    'enableWirelessAWGN', [], ...
    'enableRxNF', [], ...
    'nFrames', []);
opts = parse_main_inputs(defaults, varargin{:});

prm = init_params();
prm.run.channelType = upper(string(opts.channelType));
prm = apply_main_overrides(prm, opts);
prm = apply_mode_flags(prm, opts.mode);

fprintf("=== IM/DD Analog RoF NR E2E Simulation ===\n");
fprintf("Mode              : %s\n", string(opts.mode));
fprintf("Channel type      : %s\n", prm.run.channelType);
fprintf("RF [MHz]          : %.1f\n", prm.waveform.fcRF_Hz/1e6);
fprintf("BW [MHz]          : %.1f\n", prm.waveform.channelBW_Hz/1e6);
fprintf("SCS [kHz]         : %.0f\n", prm.waveform.scs_Hz/1e3);
fprintf("MZM drive IF [MHz]: %.3f\n", prm.mzmDrive.ifFreq_Hz/1e6);
fprintf("Fiber length [km] : %.3f\n", prm.fiber.length_m/1e3);
fprintf("Wireless dist [m] : %.0f\n", prm.radiated.distance_m);
fprintf("Wireless SNR [dB] : %.2f\n", prm.radiated.snr_dB);
fprintf("Drive swing / Vpi : %.4f\n", prm.opticalTx.driveSwingVpifrac);

chCfg = build_channel_cfg(prm, prm.run.channelType);

if ~prm.sweep.enableDriveSwingSweep
    [metrics, rxResult, signals] = run_nframes(prm, chCfg);
    fprintf("\n--- Metrics ---\n");
    disp(metrics);

    if prm.sim.enablePlots
        plot_results(signals, rxResult, prm);
    end
else
    metrics = struct();
    rxResult = struct();
    signals = struct();
    run_sweep(prm, chCfg);
end
end


% =========================================================================
%  LOCAL: single simulation run
% =========================================================================
function [metrics, rxResult, signals] = run_single(prm, chCfg)
sig_nr_tx            = generate_nr_channel_waveform(prm, chCfg);
sig_mzm_drive_if     = generate_mzm_drive_if(sig_nr_tx, prm);
sig_opt_tx           = apply_optical_im_tx(sig_mzm_drive_if, prm);
sig_opt_rx_in        = propagate_fiber_ssmf(sig_opt_tx, prm);
sig_if_rx_from_opt   = apply_optical_direct_rx(sig_opt_rx_in, prm);
sig_rf_env_tx        = convert_if_to_rf_envelope(sig_if_rx_from_opt, prm);
sig_rf_env_tx_nl     = apply_tx_frontend_nonlinearity(sig_rf_env_tx, prm);
sig_rf_env_tx_shaped = apply_tx_frontend_filter(sig_rf_env_tx_nl, prm);
sig_air_rx           = propagate_radiated_channel(sig_rf_env_tx_shaped, prm);
sig_rf_env_rx_eq     = apply_rx_frontend_equivalent(sig_air_rx, prm);
sig_nr_bb_rx         = convert_rf_envelope_to_bb(sig_rf_env_rx_eq, prm);
rxResult             = run_nr_channel_receiver(sig_nr_bb_rx, prm, sig_nr_tx, chCfg);
metrics                  = summarize_metrics(rxResult, prm, sig_rf_env_tx_shaped);

[sig_nr_bb_opticalTap, rxResultOpticalTap] = build_optical_tap_view(sig_if_rx_from_opt, prm, sig_nr_tx, chCfg);

debugObs = struct( ...
    'nrTx',          collect_signal_observation(sig_nr_tx.waveform, sig_nr_tx.sampleRate, 0), ...
    'mzmDriveIf',    collect_signal_observation(sig_mzm_drive_if.vDiff, sig_mzm_drive_if.fs, sig_mzm_drive_if.fc), ...
    'ifRxFromOpt',   collect_signal_observation(sig_if_rx_from_opt.waveform, sig_if_rx_from_opt.fs, sig_if_rx_from_opt.fc), ...
    'rfEnvTx',       collect_signal_observation(sig_rf_env_tx.waveform, sig_rf_env_tx.fs, sig_rf_env_tx.fc), ...
    'rfEnvTxShaped', collect_signal_observation(sig_rf_env_tx_shaped.waveform, sig_rf_env_tx_shaped.fs, sig_rf_env_tx_shaped.fc), ...
    'airRx',         collect_signal_observation(sig_air_rx.waveform, sig_air_rx.fs, sig_air_rx.fc), ...
    'rfEnvRxEq',     collect_signal_observation(sig_rf_env_rx_eq.waveform, sig_rf_env_rx_eq.fs, sig_rf_env_rx_eq.fc), ...
    'nrBbRx',        collect_signal_observation(sig_nr_bb_rx.waveform, sig_nr_bb_rx.sampleRate, 0));

signals = struct(...
    'nr_tx',          sig_nr_tx, ...
    'mzm_drive_if',   sig_mzm_drive_if, ...
    'opt_tx',         sig_opt_tx, ...
    'opt_rx_in',      sig_opt_rx_in, ...
    'if_rx_from_opt', sig_if_rx_from_opt, ...
    'rf_env_tx',      sig_rf_env_tx, ...
    'air_rx',         sig_air_rx, ...
    'rf_env_rx_eq',   sig_rf_env_rx_eq, ...
    'rf_env_shaped',  sig_rf_env_tx_shaped, ...
    'nr_bb_rx',       sig_nr_bb_rx, ...
    'nr_bb_optical_tap', sig_nr_bb_opticalTap, ...
    'rx_optical_tap', rxResultOpticalTap, ...
    'debugObs',       debugObs);

if prm.sim.enableVerboseLog
    print_debug_observations(debugObs, rxResult);
end
end


% =========================================================================
%  LOCAL: multi-frame averaging  (prm.sim.nFrames iterations)
%
%  Advances slot number each frame. For PDCCH, refreshes DCI bits per frame
%  so each block is statistically independent. Returns the last frame's
%  signals for plotting; BLER/BER/EVM are accumulated across all frames.
% =========================================================================
function [metrics, rxResult, signals] = run_nframes(prm, chCfg)
nF = prm.sim.nFrames;

% NR slots per frame: 10 * 2^mu  (mu = log2(SCS / 15 kHz))
mu             = round(log2(max(1, round(prm.waveform.scs_Hz / 15e3))));
nSlotsPerFrame = 10 * 2^mu;

nBlockErrors   = 0;
totalBitErrors = 0;
totalBits      = 0;
evmSum         = 0;
aclrSum        = 0;
blockErrorVec  = zeros(1, nF);   % per-frame block error flag
bitErrorVec    = zeros(1, nF);   % per-frame bit error count
evmVec         = zeros(1, nF);   % per-frame EVM [%]
aclrVec        = zeros(1, nF);   % per-frame ACLR [dBc]
rxResult = struct();
signals  = struct();

if prm.sim.enableVerboseLog
    fprintf("\nRunning %d frame(s) (slots/frame=%d)...\n", nF, nSlotsPerFrame);
end

for k = 1:nF
    chCfgK             = chCfg;
    chCfgK.slotNumber  = mod(k - 1, nSlotsPerFrame);
    chCfgK.frameNumber = floor((k - 1) / nSlotsPerFrame);

    % PDCCH: generate independent random DCI bits for each frame
    if isfield(chCfgK, 'pdcch')
        chCfgK.pdcch.dciBits = randi([0 1], length(chCfg.pdcch.dciBits), 1);
    end

    [~, rxResultK, signalsK] = run_single(prm, chCfgK);

    blkE = double(rxResultK.blockError);
    bitE = double(rxResultK.bitErrors);
    evm  = rxResultK.evmRmsPct;
    if prm.metrics.enableACLR
        aclr = evaluate_aclr(signalsK.rf_env_shaped, prm);
    else
        aclr = NaN;
    end

    nBlockErrors   = nBlockErrors   + blkE;
    totalBitErrors = totalBitErrors + bitE;
    totalBits      = totalBits      + length(rxResultK.txBits);
    evmSum         = evmSum         + evm;
    aclrSum        = aclrSum        + aclr;

    blockErrorVec(k) = blkE;
    bitErrorVec(k)   = bitE;
    evmVec(k)        = evm;
    aclrVec(k)       = aclr;

    if prm.sim.enableVerboseLog
        fprintf("  [Frame %2d/%2d] slot=%2d  blkErr=%d  bitErr=%4d  EVM=%.2f%%\n", ...
            k, nF, chCfgK.slotNumber, blkE, bitE, evm);
    end

    rxResult = rxResultK;   % keep last frame for plotting
    signals  = signalsK;
end

accumStats = struct( ...
    'nFrames',        nF, ...
    'nBlockErrors',   nBlockErrors, ...
    'totalBitErrors', totalBitErrors, ...
    'totalBits',      totalBits, ...
    'evmMean',        evmSum / nF, ...
    'aclrMean',       aclrSum / nF, ...
    'blockErrorVec',  blockErrorVec, ...
    'bitErrorVec',    bitErrorVec, ...
    'evmVec',         evmVec, ...
    'aclrVec',        aclrVec);

metrics = summarize_metrics(rxResult, prm, signals.rf_env_shaped, accumStats);
end


% =========================================================================
%  LOCAL: drive swing sweep
% =========================================================================
function run_sweep(prm, chCfg)
vec  = prm.sweep.driveSwingVpifracVec;
EVM  = zeros(size(vec));
BLER = zeros(size(vec));
BER  = zeros(size(vec));
ACLR = zeros(size(vec));

fprintf("\nRunning drive swing sweep (%d points, %d frame(s) each)...\n", ...
    length(vec), prm.sim.nFrames);
for k = 1:length(vec)
    prm.opticalTx.driveSwingMode    = "vpi_fraction";
    prm.opticalTx.driveSwingVpifrac = vec(k);

    [metrics, ~, ~] = run_nframes(prm, chCfg);

    EVM(k)  = metrics.EVM_rms_pct;
    BLER(k) = metrics.BLER;
    BER(k)  = metrics.BER;
    ACLR(k) = metrics.ACLR_dB;

    fprintf("  [%d/%d] swing/Vpi=%.2f  EVM=%.2f%%  BLER=%.4f  BER=%.2e  ACLR=%.1f dB\n", ...
        k, length(vec), vec(k), EVM(k), BLER(k), BER(k), ACLR(k));
end

figure('Name','Sweep Results');
tiledlayout(4,1);

nexttile;
plot(vec, EVM, '-o', 'LineWidth', 1.5); grid on;
yline(prm.metrics.targetEVM_rms_pct, 'r--', 'Target');
xlabel('Drive swing / V_pi'); ylabel('EVM [%]');
title(sprintf('%s: EVM vs MZM Drive Swing', prm.run.channelType));

nexttile;
semilogy(vec, max(BLER, 1e-4), '-o', 'LineWidth', 1.5); grid on;
yline(prm.metrics.targetBLER, 'r--', 'Target');
xlabel('Drive swing / V_pi'); ylabel('BLER');
title(sprintf('%s: BLER vs MZM Drive Swing  (N=%d frames)', ...
    prm.run.channelType, prm.sim.nFrames));

nexttile;
semilogy(vec, max(BER, 1e-7), '-o', 'LineWidth', 1.5); grid on;
xlabel('Drive swing / V_pi'); ylabel('BER');
title(sprintf('%s: BER vs MZM Drive Swing', prm.run.channelType));

nexttile;
plot(vec, ACLR, '-o', 'LineWidth', 1.5); grid on;
yline(prm.metrics.targetACLR_dB, 'r--', 'Target');
xlabel('Drive swing / V_pi'); ylabel('ACLR [dBc]');
title(sprintf('%s: ACLR vs MZM Drive Swing', prm.run.channelType));
end


% =========================================================================
%  LOCAL: plots
% =========================================================================
function plot_results(signals, rxResult, prm)
figure('Name','Waveforms');
tiledlayout(3,1);

nexttile;
plot(real(signals.nr_tx.waveform)); grid on;
title(sprintf('TX %s Baseband (Real)', signals.nr_tx.channelType));
xlabel('Sample'); ylabel('Amplitude');

nexttile;
plot(signals.mzm_drive_if.vDiff); grid on;
title('MZM Differential Drive IF [V]');
xlabel('Sample'); ylabel('Voltage [V]');

nexttile;
plot(real(signals.nr_bb_rx.waveform)); grid on;
title(sprintf('RX %s Baseband (Real)', signals.nr_tx.channelType));
xlabel('Sample'); ylabel('Amplitude');

if isfield(rxResult, 'equalizedSymbols') && ~isempty(rxResult.equalizedSymbols)
    figure('Name','Constellation');
    plot(rxResult.equalizedSymbols, '.', 'MarkerSize', 4);
    grid on; axis equal;
    title(sprintf('%s Equalized Constellation - EVM = %.3f %%', ...
        signals.nr_tx.channelType, rxResult.evmRmsPct));
    xlabel('In-phase'); ylabel('Quadrature');
end

if isfield(signals, 'rx_optical_tap') && isfield(signals.rx_optical_tap, 'equalizedSymbols') ...
        && ~isempty(signals.rx_optical_tap.equalizedSymbols)
    figure('Name','Constellation Compare');
    tiledlayout(1,2);

    nexttile;
    plot(signals.rx_optical_tap.equalizedSymbols, '.', 'MarkerSize', 4);
    grid on; axis equal;
    title(sprintf('After Optical RX - EVM = %.3f %%', ...
        signals.rx_optical_tap.evmRmsPct));
    xlabel('In-phase'); ylabel('Quadrature');

    nexttile;
    plot(rxResult.equalizedSymbols, '.', 'MarkerSize', 4);
    grid on; axis equal;
    title(sprintf('After Full Chain - EVM = %.3f %%', rxResult.evmRmsPct));
    xlabel('In-phase'); ylabel('Quadrature');
end

figure('Name','Optical Power');
tiledlayout(2,1);
t_us = (0:length(signals.opt_tx.waveform)-1) / signals.opt_tx.fs * 1e6;
nexttile;
plot(t_us, signals.opt_tx.waveform * 1e3); grid on;
title('TX Optical Power'); xlabel('Time [us]'); ylabel('Power [mW]');
nexttile;
plot(t_us, signals.opt_rx_in.waveform * 1e3); grid on;
title('RX Optical Power (after fiber)'); xlabel('Time [us]'); ylabel('Power [mW]');

figure('Name','RF Spectrum');
x  = signals.rf_env_shaped.waveform;
fs = signals.rf_env_shaped.fs;
nfft = 2^nextpow2(max(4096, length(x)));
[pxx, f] = pwelch(x, hann(1024), 512, nfft, fs, 'centered');
plot(f/1e6, 10*log10(pxx)); grid on;
xlabel('Frequency [MHz]'); ylabel('PSD [dBW/Hz]');
title('TX RF Envelope Spectrum');

if isfield(signals, 'debugObs')
    figure('Name','Stage RMS');
    names = fieldnames(signals.debugObs);
    vals = zeros(numel(names), 1);
    for idx = 1:numel(names)
        vals(idx) = signals.debugObs.(names{idx}).rms;
    end
    bar(vals); grid on;
    set(gca, 'XTickLabel', names, 'XTickLabelRotation', 30);
    ylabel('RMS');
    title('Per-stage signal RMS');
end

plot_resource_grid(signals.nr_tx);
end


function prm = apply_mode_flags(prm, mode)
mode = lower(string(mode));
switch mode
    case "ideal"
        prm.flags.enableIdealOnly            = true;
        prm.flags.enableOpticalImpairments   = false;
        prm.flags.enableRFImpairments        = false;
        prm.flags.enableWirelessImpairments  = false;
        prm.flags.enableReceiverNoise        = false;
    case "optical_only"
        prm.flags.enableIdealOnly            = false;
        prm.flags.enableOpticalImpairments   = true;
        prm.flags.enableRFImpairments        = false;
        prm.flags.enableWirelessImpairments  = false;
        prm.flags.enableReceiverNoise        = false;
    case "full"
        prm.flags.enableIdealOnly            = false;
        prm.flags.enableOpticalImpairments   = true;
        prm.flags.enableRFImpairments        = true;
        prm.flags.enableWirelessImpairments  = true;
        prm.flags.enableReceiverNoise        = true;
    otherwise
        error("main_aifof_sim: Unknown mode '%s'", mode);
end
prm.run.mode = mode;
end


function prm = apply_main_overrides(prm, opts)
if ~isempty(opts.enablePlots)
    prm.sim.enablePlots = logical(opts.enablePlots);
end
if ~isempty(opts.ifFreq_Hz)
    prm.mzmDrive.ifFreq_Hz     = opts.ifFreq_Hz;
    prm.rfEnvelopeTx.ifFreq_Hz = opts.ifFreq_Hz;
end
if ~isempty(opts.fiberLength_m)
    prm.fiber.length_m = opts.fiberLength_m;
end
if ~isempty(opts.snr_dB)
    prm.radiated.snr_dB = opts.snr_dB;
end
if ~isempty(opts.driveSwingVpifrac)
    prm.opticalTx.driveSwingMode    = "vpi_fraction";
    prm.opticalTx.driveSwingVpifrac = opts.driveSwingVpifrac;
end
if ~isempty(opts.enableTxPA)
    prm.txFrontend.enablePA = logical(opts.enableTxPA);
end
if ~isempty(opts.enableTxNonlinearity)
    prm.txFrontend.enableNonlinearity = logical(opts.enableTxNonlinearity);
end
if ~isempty(opts.paIBO_dB)
    prm.txFrontend.paIBO_dB = opts.paIBO_dB;
end
if ~isempty(opts.enableTxFilter)
    prm.txFrontend.enableFilter = logical(opts.enableTxFilter);
end
if ~isempty(opts.enableWirelessAWGN)
    prm.radiated.enableAWGN = logical(opts.enableWirelessAWGN);
end
if ~isempty(opts.enableRxNF)
    prm.rxFrontend.enableNF = logical(opts.enableRxNF);
end
if ~isempty(opts.nFrames)
    prm.sim.nFrames = round(opts.nFrames);
end

prm.derived.fiberLoss_dB    = prm.fiber.loss_dB_per_km * (prm.fiber.length_m / 1e3);
prm.derived.optTotalLoss_dB = prm.derived.fiberLoss_dB + prm.fiber.connectorLoss_dB;
prm.derived.fspl_dB         = calc_fspl(prm.radiated.distance_m, ...
    prm.waveform.fcRF_Hz, prm.derived.c_m_s);
end


function opts = parse_main_inputs(defaults, varargin)
if nargin == 1 || isempty(varargin)
    opts = defaults;
    return;
end

if numel(varargin) == 1 && isstruct(varargin{1})
    opts = merge_struct(defaults, varargin{1});
    return;
end

parser = inputParser;
parser.FunctionName = 'main_aifof_sim';
addParameter(parser, 'channelType', defaults.channelType);
addParameter(parser, 'mode', defaults.mode);
addParameter(parser, 'enablePlots', defaults.enablePlots);
addParameter(parser, 'ifFreq_Hz', defaults.ifFreq_Hz);
addParameter(parser, 'fiberLength_m', defaults.fiberLength_m);
addParameter(parser, 'snr_dB', defaults.snr_dB);
addParameter(parser, 'driveSwingVpifrac', defaults.driveSwingVpifrac);
addParameter(parser, 'enableTxPA', defaults.enableTxPA);
addParameter(parser, 'enableTxNonlinearity', defaults.enableTxNonlinearity);
addParameter(parser, 'paIBO_dB', defaults.paIBO_dB);
addParameter(parser, 'enableTxFilter', defaults.enableTxFilter);
addParameter(parser, 'enableWirelessAWGN', defaults.enableWirelessAWGN);
addParameter(parser, 'enableRxNF', defaults.enableRxNF);
addParameter(parser, 'nFrames', defaults.nFrames);
parse(parser, varargin{:});
opts = merge_struct(defaults, parser.Results);
end


function out = merge_struct(base, extra)
out = base;
names = fieldnames(extra);
for i = 1:numel(names)
    out.(names{i}) = extra.(names{i});
end
end


function obs = collect_signal_observation(x, fs, fc)
x = x(:);
obs = struct();
obs.length = length(x);
obs.fs_Hz = fs;
obs.fc_Hz = fc;
obs.isComplex = ~isreal(x);
obs.meanReal = mean(real(x));
obs.meanImag = mean(imag(x));
obs.rms = rms(abs(x));
obs.peak = max(abs(x));
obs.power_dB = 10 * log10(max(mean(abs(x).^2), realmin));
end


function print_debug_observations(debugObs, rxResult)
stageNames = fieldnames(debugObs);
fprintf("\n--- Stage Observations ---\n");
for i = 1:numel(stageNames)
    name = stageNames{i};
    obs = debugObs.(name);
    fprintf("%-14s fs=%9.3f MHz  fc=%9.3f MHz  complex=%d  rms=%9.3e  mean=(%9.3e,%9.3e)\n", ...
        name, obs.fs_Hz/1e6, obs.fc_Hz/1e6, obs.isComplex, obs.rms, obs.meanReal, obs.meanImag);
end

if isfield(rxResult, 'debug')
    dbg = rxResult.debug;
    fprintf("--- RX Debug ---\n");
    fprintf("timingOffset=%d  noiseEst=%.3e  dataRmsPreEq=%.3e  dataRmsPostEq=%.3e\n", ...
        dbg.timingOffset, dbg.noiseEst, dbg.dataRmsPreEq, dbg.dataRmsPostEq);
    fprintf("hEst | min/med/max = %.3e / %.3e / %.3e\n", ...
        dbg.hEstMagMin, dbg.hEstMagMedian, dbg.hEstMagMax);
end
end


function [sig_nr_bb_opticalTap, rxResultOpticalTap] = build_optical_tap_view(sig_if_rx_from_opt, prm, sig_nr_tx, chCfg)
prmTap = prm;
prmTap.flags.enableRFImpairments       = false;
prmTap.flags.enableWirelessImpairments = false;
prmTap.flags.enableReceiverNoise       = false;
prmTap.flags.enableIdealOnly           = false;

sig_rf_env_opticalTap = convert_if_to_rf_envelope(sig_if_rx_from_opt, prmTap);
sig_nr_bb_opticalTap  = convert_rf_envelope_to_bb(sig_rf_env_opticalTap, prmTap);
rxResultOpticalTap    = run_nr_channel_receiver(sig_nr_bb_opticalTap, prmTap, sig_nr_tx, chCfg);
end