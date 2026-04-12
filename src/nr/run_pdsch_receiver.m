% =========================================================================
%  run_pdsch_receiver.m
%  3GPP NR PDSCH Receiver
% =========================================================================
function rxResult = run_pdsch_receiver(sig_nr_rx, prm, sig_nr_tx, ~)

rxWave = sig_nr_rx.waveform(:);

offset = nrTimingEstimate(sig_nr_tx.carrier, rxWave, ...
    sig_nr_tx.dmrsIndices, sig_nr_tx.dmrsSymbols);
offset = max(0, offset);
if offset < length(rxWave)
    rxWave = rxWave(1 + offset : end);
end

rxGrid = nrOFDMDemodulate(sig_nr_tx.carrier, rxWave);

nSC  = 12 * sig_nr_tx.carrier.NSizeGrid;
nSym = 14;
nLay = sig_nr_tx.channelCfg.NumLayers;
tmp  = complex(zeros(nSC, nSym, nLay));
r1 = min(size(rxGrid, 1), nSC);
r2 = min(size(rxGrid, 2), nSym);
r3 = min(size(rxGrid, 3), nLay);
tmp(1:r1, 1:r2, 1:r3) = rxGrid(1:r1, 1:r2, 1:r3);
rxGrid = tmp;

[hEst, nEst] = nrChannelEstimate(sig_nr_tx.carrier, rxGrid, ...
    sig_nr_tx.dmrsIndices, sig_nr_tx.dmrsSymbols);

rxData = rxGrid(sig_nr_tx.dataIndices);
hData  = hEst(sig_nr_tx.dataIndices);
noiseVar = max(nEst, 1e-10);

switch upper(string(prm.nrRx.equalizer))
    case "MMSE"
        eqSym = rxData .* conj(hData) ./ (abs(hData).^2 + noiseVar);
    otherwise
        eqSym = rxData ./ (hData + 1e-12);
end

rxBits = qam_demodulate(eqSym, sig_nr_tx.modulation);

txBits = sig_nr_tx.dataBits(:);
n      = min(length(rxBits), length(txBits));
rxBits = rxBits(1:n);
txBits = txBits(1:n);

bitErrors  = sum(rxBits ~= txBits);
blockError = double(bitErrors > 0);

ref = sig_nr_tx.dataSymbols(:);
rxv = eqSym(:);
m   = min(length(ref), length(rxv));
evmRmsPct = 100 * sqrt(mean(abs(rxv(1:m) - ref(1:m)).^2) / ...
                        mean(abs(ref(1:m)).^2));

rxResult = struct();
rxResult.channelType      = "PDSCH";
rxResult.equalizedSymbols = eqSym;
rxResult.refSymbols       = sig_nr_tx.dataSymbols;
rxResult.rxBits           = rxBits;
rxResult.txBits           = txBits;
rxResult.bitErrors        = bitErrors;
rxResult.blockError       = blockError;
rxResult.evmRmsPct        = evmRmsPct;
rxResult.decodeSuccess    = ~logical(blockError);
rxResult.debug = struct( ...
    'timingOffset', offset, ...
    'noiseEst', noiseVar, ...
    'rxGridSize', size(rxGrid), ...
    'dataRmsPreEq', rms(abs(rxData)), ...
    'dataRmsPostEq', rms(abs(eqSym)), ...
    'hEstMagMin', min(abs(hData)), ...
    'hEstMagMedian', median(abs(hData)), ...
    'hEstMagMax', max(abs(hData)));
end