% =========================================================================
%  apply_tx_frontend_nonlinearity.m
%  TX Frontend Power Amplifier Nonlinearity  (Rapp AM/AM Model)
%
%  Average-power-normalized IBO-based model
%
%  Rapp AM/AM model (no AM/PM):
%    A_out(r) = G * r / (1 + (r/A_sat)^(2p))^(1/(2p))
%
%  IBO definition used here:
%    IBO[dB] = 10*log10(Psat_in / Pin_avg)
%
%  where
%    Pin_avg : average input power before PA
%    Psat_in : input saturation power parameter of the Rapp model
%
%  Processing:
%    1. Normalize input waveform so that average power = 1
%    2. Convert IBO[dB] to saturation power:
%         Psat_in = 10^(IBO_dB/10)
%    3. Convert to saturation amplitude:
%         A_sat = sqrt(Psat_in) = 10^(IBO_dB/20)
%    4. Apply Rapp AM/AM
%    5. Restore original average power scale
%
%  Notes:
%    - Larger IBO => larger A_sat => more linear operation
%    - This is more physically consistent than peak normalization when
%      discussing PA back-off in power units.
% =========================================================================
function sig_rf_env_tx_nl = apply_tx_frontend_nonlinearity(sig_rf_env_tx, prm)

x = sig_rf_env_tx.waveform(:);

useRF   = prm.flags.enableRFImpairments && ~prm.flags.enableIdealOnly;
useTxNL = useRF && prm.txFrontend.enableNonlinearity && prm.txFrontend.enablePA;

if ~useTxNL
    sig_rf_env_tx_nl = sig_rf_env_tx;
    return;
end

%% ── PA parameters ────────────────────────────────────────────────────────
G      = 10^(prm.txFrontend.paGain_dB / 20);
p      = prm.txFrontend.paSmoothness;
IBO_dB = prm.txFrontend.paIBO_dB;

if p <= 0
    error('apply_tx_frontend_nonlinearity: paSmoothness must be > 0');
end

%% ── Average-power normalization ──────────────────────────────────────────
PinAvg = mean(abs(x).^2);

if PinAvg <= eps
    sig_rf_env_tx_nl          = sig_rf_env_tx;
    sig_rf_env_tx_nl.waveform = G * x;
    return;
end

xNorm = x / sqrt(PinAvg);   % E[|xNorm|^2] = 1

%% ── IBO[dB] -> saturation amplitude ─────────────────────────────────────
% IBO[dB] = 10*log10(Psat_in / Pin_avg)
% With Pin_avg normalized to 1:
%   Psat_in = 10^(IBO_dB/10)
%   Asat    = sqrt(Psat_in) = 10^(IBO_dB/20)
Psat = 10^(IBO_dB / 10);
Asat = sqrt(Psat);

%% ── Rapp AM/AM model ─────────────────────────────────────────────────────
r = abs(xNorm);

% angle(0) is safe in MATLAB, but this form avoids unnecessary phase calls
xUnit = zeros(size(xNorm));
nz = (r > 0);
xUnit(nz) = xNorm(nz) ./ r(nz);

rOut    = r ./ (1 + (r / Asat).^(2 * p)).^(1 / (2 * p));
xOutNorm = G * rOut .* xUnit;

%% ── Restore original power scale ─────────────────────────────────────────
xOut = xOutNorm * sqrt(PinAvg);

%% ── Output ───────────────────────────────────────────────────────────────
sig_rf_env_tx_nl          = sig_rf_env_tx;
sig_rf_env_tx_nl.waveform = xOut;

end