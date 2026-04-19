% =========================================================================
%  summarize_metrics.m
%  Simulation Metrics Summary: EVM, BLER, BER, ACLR
%
%  Inputs:
%   rxResult             - receiver result struct (last frame)
%   prm                  - master parameter struct
%   sig_rf_env_tx_shaped - shaped RF envelope (used for ACLR in single-frame
%                          mode; ignored when accumStats is provided)
%   accumStats           - (optional) accumulated multi-frame stats struct:
%                            .nFrames        total frames simulated
%                            .nBlockErrors   cumulative block error count
%                            .totalBitErrors cumulative bit error count
%                            .totalBits      cumulative bit count
%                            .evmMean        mean EVM [%] over frames
%                            .aclrMean       mean ACLR [dBc] over frames
%                            .blockErrorVec  [1 x nFrames] per-frame block error
%                            .bitErrorVec    [1 x nFrames] per-frame bit errors
%                            .evmVec         [1 x nFrames] per-frame EVM [%]
%                            .aclrVec        [1 x nFrames] per-frame ACLR [dBc]
%                          When omitted, falls back to single-frame results.
%
%  Output:
%   metrics - struct with fields:
%     .EVM_rms_pct     RMS EVM [%]  (mean over frames when accumStats provided)
%     .BLER            Block Error Rate
%     .BER             Bit Error Rate
%     .ACLR_dB         ACLR [dBc]   (mean over frames when accumStats provided)
%     .decodeSuccess   logical decode success flag (last frame)
%     -- additional fields when accumStats is provided --
%     .nFrames         total frames simulated
%     .nBlockErrors    cumulative block error count
%     .frameBlockError [1 x nFrames] per-frame block error flag (0/1)
%     .frameBitErrors  [1 x nFrames] per-frame bit error count
%     .frameEVM        [1 x nFrames] per-frame EVM [%]
%     .frameACLR       [1 x nFrames] per-frame ACLR [dBc]
%     -- throughput (PDSCH only) --
%     .TBS                    transport block size [bits]
%     .peakThroughput_Mbps    TBS / T_slot  [Mbit/s]  (BLER=0 ideal)
%     .effThroughput_Mbps     peak × (1-BLER)  [Mbit/s]
%
%  Usage:
%    metrics = summarize_metrics(rxResult, prm, sig_rf_env_tx_shaped)
%    metrics = summarize_metrics(rxResult, prm, sig_rf_env_tx_shaped, accumStats)
% =========================================================================
function metrics = summarize_metrics(rxResult, prm, sig_rf_env_tx_shaped, accumStats)

if nargin < 4
    accumStats = [];
end

metrics = struct();

%% -- EVM -----------------------------------------------------------------
if prm.metrics.enableEVM
    if ~isempty(accumStats)
        metrics.EVM_rms_pct = accumStats.evmMean;
    else
        metrics.EVM_rms_pct = rxResult.evmRmsPct;
    end
end

%% -- BLER / BER ----------------------------------------------------------
if prm.metrics.enableBLER
    if ~isempty(accumStats)
        metrics.BLER         = accumStats.nBlockErrors / accumStats.nFrames;
        metrics.BER          = accumStats.totalBitErrors / max(accumStats.totalBits, 1);
        metrics.nFrames      = accumStats.nFrames;
        metrics.nBlockErrors = accumStats.nBlockErrors;
    else
        metrics.BLER = double(rxResult.blockError);
        metrics.BER  = rxResult.bitErrors / max(length(rxResult.txBits), 1);
    end
end

%% -- ACLR ----------------------------------------------------------------
if prm.metrics.enableACLR
    if ~isempty(accumStats)
        metrics.ACLR_dB = accumStats.aclrMean;
    else
        metrics.ACLR_dB = evaluate_aclr(sig_rf_env_tx_shaped, prm);
    end
end

%% -- Per-frame detail vectors (only when accumStats provided) ------------
if ~isempty(accumStats)
    metrics.frameBlockError = accumStats.blockErrorVec;   % [1 x nFrames]
    metrics.frameBitErrors  = accumStats.bitErrorVec;     % [1 x nFrames]
    metrics.frameEVM        = accumStats.evmVec;          % [1 x nFrames]
    metrics.frameACLR       = accumStats.aclrVec;         % [1 x nFrames]
end

%% -- Throughput (PDSCH only) ---------------------------------------------
% peakThroughput_Mbps : TBS / T_slot  (assumes one TB per slot, no HARQ)
% effThroughput_Mbps  : peak × (1 - BLER)  (simple HARQ-less model)
if isfield(rxResult, 'channelType') && rxResult.channelType == "PDSCH"
    tbs                        = length(rxResult.txBits);
    T_slot                     = prm.derived.slotDuration_s;
    metrics.TBS                = tbs;
    metrics.peakThroughput_Mbps = tbs / T_slot / 1e6;
    metrics.effThroughput_Mbps  = metrics.peakThroughput_Mbps * (1 - metrics.BLER);
end

%% -- Decode success (last frame) -----------------------------------------
if isfield(rxResult, 'decodeSuccess')
    metrics.decodeSuccess = rxResult.decodeSuccess;
end
end
