% =========================================================================
%  apply_optical_im_tx.m
%  Optical Intensity Modulation Transmitter  (DFB Laser + Push-Pull MZM)
%
%  Physical model:
%   P_out(t) = (Pin/2) * IL * [1 - cos(π * (Vbias + Vdrive(t)) / Vπ)]
%
%  At quadrature bias (Vbias = Vπ/2):
%   P_out(t) ≈ (Pin/2) * IL * [1 + sin(π * Vdrive(t) / Vπ)]
%            ≈ P0 + slope * Vdrive(t)     (small-signal linear regime)
%
%  Impairments modeled:
%   - MZM nonlinear cosine transfer function (when flag enabled)
%   - Laser RIN: additive Gaussian noise, σ = Pavg * sqrt(RIN * B)
%   - Non-negative optical power constraint
%
%  Input:
%   sig_mzm_drive_if - struct from generate_mzm_drive_if
%                      (.vDiff, .fs, .fc, .meta)
%   prm              - master parameter struct
%
%  Output:
%   sig_opt_tx - struct:
%     .waveform          optical power envelope [W]
%     .fs                sample rate [Hz]
%     .domain            "optical_intensity"
%     .units             "W"
%     .drivePeak_V       actual MZM drive peak [V]
%     .drivePeak_over_Vpi  drive swing as fraction of Vπ
%     .meta              pass-through of upstream metadata
%
%  Usage:  sig_opt_tx = apply_optical_im_tx(sig_mzm_drive_if, prm)
% =========================================================================
function sig_opt_tx = apply_optical_im_tx(sig_mzm_drive_if, prm)

vDiff = sig_mzm_drive_if.vDiff(:);
fs    = sig_mzm_drive_if.fs;

useOptical   = prm.flags.enableOpticalImpairments && ~prm.flags.enableIdealOnly;
useMZMNonlin = useOptical && prm.opticalTx.enableMZMNonlinearity;
useRIN       = useOptical && prm.opticalTx.enableRIN;

%% ── Laser + MZM insertion loss ───────────────────────────────────────────
Pin_W  = 1e-3 * 10^(prm.opticalTx.laserPower_dBm / 10);
IL_lin = 10^(-prm.opticalTx.mzmInsertionLoss_dB / 10);
Vpi    = prm.opticalTx.mzmVpi_V;
Vb     = prm.opticalTx.mzmBias_V;

%% ── Drive swing scaling ──────────────────────────────────────────────────
vpk = max(abs(vDiff)) + eps;

if prm.opticalTx.enableDriveSwingControl
    switch lower(string(prm.opticalTx.driveSwingMode))
        case "vpi_fraction"
            targetPeak = prm.opticalTx.driveSwingVpifrac * Vpi;
        case "fixed_vpp"
            targetPeak = prm.opticalTx.driveSwingVpp / 2;
        otherwise
            error("apply_optical_im_tx: Unknown driveSwingMode '%s'", ...
                prm.opticalTx.driveSwingMode);
    end
else
    targetPeak = 0.30 * Vpi;
end

vDrv = targetPeak * vDiff / vpk;

%% ── MZM intensity transfer function ─────────────────────────────────────
if useMZMNonlin
    % Full nonlinear cosine model
    % P = (Pin/2) * IL * [1 - cos(π * (Vbias + Vdrive) / Vπ)]
    phi  = pi * (Vb + vDrv) / Vpi;
    Pout = 0.5 * Pin_W * IL_lin .* (1 - cos(phi));
else
    % First-order (small-signal) linearization about quadrature
    phi0  = pi * Vb / Vpi;
    P0    = 0.5 * Pin_W * IL_lin * (1 - cos(phi0));
    slope = 0.5 * Pin_W * IL_lin * (pi / Vpi) * sin(phi0);
    Pout  = P0 + slope * vDrv;
end

%% ── Laser RIN ────────────────────────────────────────────────────────────
% RIN spectral density: S_RIN(f) = RIN [1/Hz]  (white, one-sided)
% σ_RIN = Pavg * sqrt(RIN * B)
if useRIN
    rinLin   = 10^(prm.opticalTx.RIN_dB_per_Hz / 10);
    B        = min(fs / 2, prm.opticalRx.rxElecBW_Hz);
    sigmaRIN = mean(Pout) * sqrt(rinLin * B);
    Pout     = Pout + sigmaRIN * randn(size(Pout));
end

Pout = max(Pout, 0);   % Physical constraint: non-negative power

%% ── Output ───────────────────────────────────────────────────────────────
sig_opt_tx = struct();
sig_opt_tx.waveform             = Pout;
sig_opt_tx.fs                   = fs;
sig_opt_tx.fc                   = 0;
sig_opt_tx.domain               = "optical_intensity";
sig_opt_tx.units                = "W";
sig_opt_tx.meta                 = sig_mzm_drive_if.meta;
sig_opt_tx.drivePeak_V          = targetPeak;
sig_opt_tx.drivePeak_over_Vpi   = targetPeak / Vpi;
end
