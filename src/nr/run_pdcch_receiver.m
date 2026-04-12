% =========================================================================
%  run_pdcch_receiver.m
%  3GPP NR PDCCH Receiver
%
%  Processing chain:
%   1. Timing synchronization  (nrTimingEstimate using DMRS)
%   2. OFDM demodulation       (nrOFDMDemodulate)
%   3. Channel estimation      (nrChannelEstimate using DMRS)
%   4. MMSE equalization
%   5. QPSK hard-decision demodulation
%   6. BER and EVM
%
%  Inputs / Outputs: same API as run_pdsch_receiver
%
%  Usage:  rxResult = run_pdcch_receiver(sig_nr_rx, prm, sig_nr_tx, chCfg)
% =========================================================================
function rxResult = run_pdcch_receiver(sig_nr_rx, prm, sig_nr_tx, ~)

rxWave = sig_nr_rx.waveform(:);

%% ── 1. Timing synchronization ────────────────────────────────────────────
offset = nrTimingEstimate(sig_nr_tx.carrier, rxWave, ...
    sig_nr_tx.dmrsIndices, sig_nr_tx.dmrsSymbols);
offset = max(0, offset);
if offset < length(rxWave)
    rxWave = rxWave(1 + offset : end);
end

%% ── 2. OFDM demodulation ─────────────────────────────────────────────────
rxGrid = nrOFDMDemodulate(sig_nr_tx.carrier, rxWave);

nSC  = 12 * sig_nr_tx.carrier.NSizeGrid;
nSym = 14;
tmp  = complex(zeros(nSC, nSym, 1));
r1 = min(size(rxGrid, 1), nSC);
r2 = min(size(rxGrid, 2), nSym);
tmp(1:r1, 1:r2, 1) = rxGrid(1:r1, 1:r2, 1);
rxGrid = tmp;

%% ── 3. Channel estimation ────────────────────────────────────────────────
[hEst, nEst] = nrChannelEstimate(sig_nr_tx.carrier, rxGrid, ...
    sig_nr_tx.dmrsIndices, sig_nr_tx.dmrsSymbols);

%% ── 4. Equalization (MMSE) ───────────────────────────────────────────────
rxData   = rxGrid(sig_nr_tx.dataIndices);
hData    = hEst(sig_nr_tx.dataIndices);
noiseVar = max(nEst, 1e-10);
eqSym    = rxData .* conj(hData) ./ (abs(hData).^2 + noiseVar);

%% ── 5. QPSK hard-decision ────────────────────────────────────────────────
rxBitsI = double(real(eqSym) < 0);
rxBitsQ = double(imag(eqSym) < 0);
rxBits  = reshape([rxBitsI.'; rxBitsQ.'], [], 1);

%% ── 6. BER and EVM ───────────────────────────────────────────────────────
txBits = sig_nr_tx.dataBits(:);
n      = min(length(rxBits), length(txBits));
rxBits = rxBits(1:n);
txBits = txBits(1:n);

bitErrors = sum(rxBits ~= txBits);

ref = sig_nr_tx.dataSymbols(:);
rxv = eqSym(:);
m   = min(length(ref), length(rxv));
evmRmsPct = 100 * sqrt(mean(abs(rxv(1:m) - ref(1:m)).^2) / ...
                        mean(abs(ref(1:m)).^2));

%% ── Output ───────────────────────────────────────────────────────────────
rxResult = struct();
rxResult.channelType      = "PDCCH";
rxResult.equalizedSymbols = eqSym;
rxResult.refSymbols       = sig_nr_tx.dataSymbols;
rxResult.rxBits           = rxBits;
rxResult.txBits           = txBits;
rxResult.bitErrors        = bitErrors;
rxResult.blockError       = double(bitErrors > 0);
rxResult.evmRmsPct        = evmRmsPct;
rxResult.decodeSuccess    = (bitErrors == 0);
end
