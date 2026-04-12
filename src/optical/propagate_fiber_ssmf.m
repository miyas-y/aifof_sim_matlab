% =========================================================================
%  propagate_fiber_ssmf.m
%  Optical Fiber Propagation Model (ITU-T G.652 SSMF)
%
%  Impairments modeled:
%   1. Fiber attenuation + connector/splice loss  (always active)
%   2. Chromatic Dispersion (CD) — IM-DD power fading
%      For double-sideband (DSB) IM-DD, CD produces RF fading:
%        H_CD(f_RF) = cos(π * D * L * λ² * f_RF² / c)
%      Applied in frequency domain on the optical intensity waveform.
%   3. PMD  (flag: prm.fiber.enablePMD)  — placeholder (not yet modeled)
%   4. SPM/Kerr (flag: prm.fiber.enableNonlinearity) — placeholder
%
%  Input:
%   sig_opt_tx - struct from apply_optical_im_tx (.waveform, .fs, .meta)
%   prm        - master parameter struct
%
%  Output:
%   sig_opt_rx_in - struct (same format as input):
%     .waveform   optical power after fiber [W]
%     .fs         sample rate [Hz]
%     .domain     "optical_intensity"
%     .units      "W"
%     .meta       pass-through upstream metadata
%
%  Reference:
%   Schmuck, H. (1995). Electron. Lett. 31(21), 1848–1849.
%   Smith, G.H. et al. (1997). IEEE Trans. Microw. Theory Tech.
%
%  Usage:  sig_opt_rx_in = propagate_fiber_ssmf(sig_opt_tx, prm)
% =========================================================================
function sig_opt_rx_in = propagate_fiber_ssmf(sig_opt_tx, prm)

P  = sig_opt_tx.waveform(:);
fs = sig_opt_tx.fs;
N  = length(P);

%% ── 1. Fiber attenuation ─────────────────────────────────────────────────
fiberLoss_dB = prm.fiber.loss_dB_per_km * (prm.fiber.length_m / 1e3);
totalLoss_dB = fiberLoss_dB + prm.fiber.connectorLoss_dB;
Pout = P * 10^(-totalLoss_dB / 10);

%% ── 2. Chromatic dispersion (IM-DD RF power fading) ─────────────────────
% For IM-DD with DSB optical spectrum, CD causes frequency-selective
% power fading on the recovered RF signal:
%
%   H_IF(f) = cos(β₂ · L · ω²/2)
%
% where ω = 2π·f  and  β₂ = -D·λ²/(2πc)  [s²/m]
%
% Applied as a filter on the optical INTENSITY (baseband) waveform.
% Nulls occur at frequencies:  f_null = sqrt(c / (2·D·L·λ²)) · n
if prm.fiber.enableDispersion && prm.flags.enableOpticalImpairments ...
        && ~prm.flags.enableIdealOnly
    c_mps  = physconst("LightSpeed");
    lambda = prm.opticalTx.lambda_m;
    D      = prm.fiber.disp_ps_nm_km * 1e-12 / (1e-9 * 1e3);  % [s/m²]
    L      = prm.fiber.length_m;

    % GVD parameter β₂ [s²/m]
    beta2  = -D * lambda^2 / (2 * pi * c_mps);

    % Frequency axis (centered)
    f_axis = (-N/2 : N/2-1).' * (fs / N);
    omega  = 2 * pi * f_axis;

    % IM-DD CD transfer function on intensity
    H_cd   = cos(0.5 * beta2 * L * omega.^2);

    Pout_f = fftshift(fft(Pout));
    Pout_f = Pout_f .* H_cd;
    Pout   = real(ifft(ifftshift(Pout_f)));
    Pout   = max(Pout, 0);   % Physical constraint

    % Warn if first CD null falls within the IF band
    f_null1 = sqrt(c_mps / (2 * abs(D) * L * lambda^2));
    fIF     = prm.mzmDrive.ifFreq_Hz;
    if abs(fIF - f_null1) < prm.waveform.channelBW_Hz / 2
        warning(['propagate_fiber_ssmf: IF (%.1f MHz) is near the first ' ...
            'CD null (%.1f MHz). Consider DCF or DSP-based CD compensation.'], ...
            fIF/1e6, f_null1/1e6);
    end
end

%% ── 3. PMD (placeholder) ─────────────────────────────────────────────────
% For a complete IM-DD model, PMD affects the field envelope.
% Intensity-domain PMD modeling requires splitting into polarization components.
if prm.fiber.enablePMD
    warning("propagate_fiber_ssmf: PMD is not yet implemented.");
end

%% ── 4. Nonlinearity (placeholder) ────────────────────────────────────────
if prm.fiber.enableNonlinearity
    warning("propagate_fiber_ssmf: Kerr nonlinearity (SPM/XPM) is not yet implemented.");
end

%% ── Output ───────────────────────────────────────────────────────────────
sig_opt_rx_in = struct();
sig_opt_rx_in.waveform = Pout;
sig_opt_rx_in.fs       = fs;
sig_opt_rx_in.fc       = 0;
sig_opt_rx_in.domain   = "optical_intensity";
sig_opt_rx_in.units    = "W";
sig_opt_rx_in.meta     = sig_opt_tx.meta;
end
