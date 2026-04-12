% =========================================================================
%  summarize_kpi.m
%  KPI Summary: collect EVM, BLER, ACLR into a single result struct
%
%  Inputs:
%   rxResult             - receiver result struct (from run_*_receiver)
%   prm                  - master parameter struct
%   sig_rf_env_tx_shaped - shaped RF envelope (for ACLR measurement)
%
%  Output:
%   kpi - struct with fields enabled by prm.metrics flags:
%     .EVM_rms_pct   RMS EVM [%]
%     .BLER          Block Error Rate (0 or 1 for single-block simulation)
%     .decodeSuccess logical decode success flag
%     .ACLR_dB       ACLR relative to worst adjacent channel [dBc]
%
%  Usage:  kpi = summarize_kpi(rxResult, prm, sig_rf_env_tx_shaped)
% =========================================================================
function kpi = summarize_kpi(rxResult, prm, sig_rf_env_tx_shaped)

kpi = struct();

%% ── EVM ──────────────────────────────────────────────────────────────────
if prm.metrics.enableEVM
    kpi.EVM_rms_pct = rxResult.evmRmsPct;
end

%% ── BLER ─────────────────────────────────────────────────────────────────
if prm.metrics.enableBLER
    kpi.BLER = double(rxResult.blockError);
end

%% ── Decode success ───────────────────────────────────────────────────────
if isfield(rxResult, 'decodeSuccess')
    kpi.decodeSuccess = rxResult.decodeSuccess;
end

%% ── ACLR ─────────────────────────────────────────────────────────────────
if prm.metrics.enableACLR
    kpi.ACLR_dB = evaluate_aclr(sig_rf_env_tx_shaped, prm);
end
end
