% =========================================================================
%  init_params.m -- Master parameter set
%  IM/DD A-RoF + Wireless NR E2E Simulation
%
%  Usage:  prm = init_params()
%
%  Notes:
%    - The PA nonlinearity model uses paIBO_dB (input back-off) as the
%      control parameter for the Rapp AM/AM model.
%    - paIBO_dB is defined with respect to average input power:
%
%        IBO[dB] = 10*log10(Psat_in / Pin_avg)
%
%      where
%        Pin_avg : average PA input power
%        Psat_in : PA input saturation power parameter
%
%    - Larger paIBO_dB => larger saturation margin => more linear PA operation.
% =========================================================================
function prm = init_params()

%% -- Simulation control --------------------------------------------------
prm.sim.name              = "IMDD_Analog_RoF_NR_Rel18_E2E";
prm.sim.version           = "v1.2";
prm.sim.randomSeed        = 20260404;
prm.sim.nFrames           = 10;
prm.sim.enablePlots       = true;
prm.sim.enableVerboseLog  = true;
prm.sim.enableSaveResults = false;
rng(prm.sim.randomSeed);

%% -- Run control ---------------------------------------------------------
prm.run.channelType = "PDSCH";   % "PDSCH" | "PDCCH"

%% -- KPI / metrics -------------------------------------------------------
prm.metrics.enableEVM         = true;
prm.metrics.enableBLER        = true;
prm.metrics.enableACLR        = true;
prm.metrics.targetEVM_rms_pct = 3.5;    % 3GPP TS 38.104 (256QAM limit)
prm.metrics.targetBLER        = 1e-2;
prm.metrics.targetACLR_dB     = 45;     % 3GPP minimum [dBc]

%% -- NR waveform (3GPP Rel.18, FR1) -------------------------------------
prm.waveform.standard           = "3GPP Rel.18";
prm.waveform.frequencyRange     = "FR1";
prm.waveform.duplexMode         = "FDD";
prm.waveform.fcRF_Hz            = 700e6;   % n28 band carrier [Hz]
prm.waveform.channelBW_Hz       = 20e6;
prm.waveform.scs_Hz             = 30e3;    % mu=1 -> 30 kHz SCS
prm.waveform.cyclicPrefix       = "normal";
prm.waveform.nCellID            = 1;
prm.waveform.NSizeGrid          = 51;      % 273 RBs ~ 100 MHz at 30 kHz SCS
prm.waveform.NStartGrid         = 0;
prm.waveform.numLayers          = 1;
prm.waveform.modulation         = "256QAM";  % "QPSK" | "16QAM" | "64QAM" | "256QAM"
prm.waveform.targetCodeRate     = 885/1024;
prm.waveform.nSlot              = 0;
prm.waveform.nFrame             = 0;
prm.waveform.dmrsConfigType     = 1;
prm.waveform.dmrsLength         = 1;
prm.waveform.dmrsAdditionalPos  = 1;
prm.waveform.dmrsTypeAPosition  = 2;
prm.waveform.dmrsPorts          = 0;
prm.waveform.pdsch.SymbolAllocation = [2 12];
prm.waveform.pdsch.PRBSet           = 0:(prm.waveform.NSizeGrid - 1);

%% -- Sampling / DSP ------------------------------------------------------
prm.dsp.basebandFs_Hz     = 61.44e6;    % NR baseband (mu=1 canonical)
prm.dsp.ifSampleRate_Hz   = 245.76e6;   % IF sample rate (4x baseband)
prm.dsp.oversamplingRatio = 4;

%% -- MZM differential drive IF generation --------------------------------
prm.mzmDrive.ifFreq_Hz                = 70e6;    % IF carrier [Hz]
prm.mzmDrive.txGain_dB                = 0;
prm.mzmDrive.enableDriverGain         = true;
prm.mzmDrive.driverGain_dB            = 0.0;
prm.mzmDrive.enableDriverLPF          = false;
prm.mzmDrive.driverLPF_Hz             = 120e6;
prm.mzmDrive.enableDriverNonlinearity = false;
prm.mzmDrive.driverSat_V              = 2.0;
prm.mzmDrive.driverSmoothness         = 2;
prm.mzmDrive.outputImpedance_Ohm      = 50;

%% -- Optical IM transmitter (DFB + MZM) ----------------------------------
prm.opticalTx.architecture            = "IMDD";
prm.opticalTx.txType                  = "DFB+MZM";
prm.opticalTx.lambda_m                = 1550e-9; % C-band [m]
prm.opticalTx.laserPower_dBm          = 10;
prm.opticalTx.laserLinewidth_Hz       = 1e6;
prm.opticalTx.enableRIN               = false;
prm.opticalTx.RIN_dB_per_Hz           = -155;    % [dB/Hz]
prm.opticalTx.enableMZM               = true;
prm.opticalTx.mzmVpi_V                = 4.0;     % Half-wave voltage [V]
prm.opticalTx.mzmBias_V               = 2.0;     % Quadrature bias = Vpi/2
prm.opticalTx.mzmInsertionLoss_dB     = 5.0;
prm.opticalTx.mzmExtRatio_dB          = 20;
prm.opticalTx.mzmChirpAlpha           = 0.0;     % 0 = ideal LiNbO3
prm.opticalTx.enableMZMNonlinearity   = true;
prm.opticalTx.enableDriveSwingControl = true;
prm.opticalTx.driveSwingMode          = "vpi_fraction";
prm.opticalTx.driveSwingVpifrac       = 0.10;
prm.opticalTx.driveSwingVpp           = 1.0;

%% -- Fiber (ITU-T G.652 SSMF) -------------------------------------------
prm.fiber.type               = "SSMF";
prm.fiber.length_m           = 10e3;
prm.fiber.loss_dB_per_km     = 0.2;
prm.fiber.connectorLoss_dB   = 1.0;
prm.fiber.enableDispersion   = true;
prm.fiber.disp_ps_nm_km      = 17;      % [ps/(nm*km)]
prm.fiber.enablePMD          = false;
prm.fiber.pmd_ps_sqrt_km     = 0.1;
prm.fiber.enableNonlinearity = false;
prm.fiber.gamma_W_inv_km     = 1.3;     % gamma [1/(W*km)]

%% -- Optical receiver (PIN + TIA) ----------------------------------------
prm.opticalRx.rxType                 = "PIN";
prm.opticalRx.pdResponsivity_A_W     = 0.8;   % [A/W]
prm.opticalRx.pdDarkCurrent_A        = 1e-9;
prm.opticalRx.enableShotNoise        = true;
prm.opticalRx.enableThermalNoise     = true;
prm.opticalRx.tiaGain_V_A            = 1e3;   % TIA transimpedance [V/A]
prm.opticalRx.rxElecBW_Hz            = 200e6;
prm.opticalRx.noiseFigure_dB         = 5;
prm.opticalRx.loadOhm                = 50;
prm.opticalRx.enableRxElectricalLPF  = true;
prm.opticalRx.rxElectricalLPF_Hz     = 120e6;

%% -- IF -> RF envelope conversion ----------------------------------------
prm.rfEnvelopeTx.fcRF_Hz                = prm.waveform.fcRF_Hz;
prm.rfEnvelopeTx.ifFreq_Hz              = prm.mzmDrive.ifFreq_Hz;
prm.rfEnvelopeTx.mixerConversionLoss_dB = 6.0;
prm.rfEnvelopeTx.enablePhaseNoise       = false;
prm.rfEnvelopeTx.phaseNoiseStd_deg      = 0.0;
prm.rfEnvelopeTx.enableImageLeakage     = false;
prm.rfEnvelopeTx.imageLeakage_dBc       = -40;
prm.rfEnvelopeTx.enableMixerGain        = true;
prm.rfEnvelopeTx.mixerGain_dB           = 0.0;

%% -- TX frontend (PA + filter) -------------------------------------------
prm.txFrontend.enableNonlinearity = true;
prm.txFrontend.enablePA           = true;
prm.txFrontend.paGain_dB          = 20;
prm.txFrontend.paIBO_dB           = 10;       % Input back-off [dB]
prm.txFrontend.paAMAMModel        = "rapp";
prm.txFrontend.paSmoothness       = 2;       % Rapp smoothness p
prm.txFrontend.enableFilter       = true;
prm.txFrontend.filterBw_Hz        = prm.waveform.channelBW_Hz;
prm.txFrontend.txGain_dB          = 0;
prm.txFrontend.antennaGain_dBi    = 0;
prm.txFrontend.mismatchLoss_dB    = 0.5;

%% -- Wireless channel ----------------------------------------------------
prm.radiated.distance_m          = 100;
prm.radiated.model               = "FSPL";
prm.radiated.enableAWGN          = true;
prm.radiated.snr_dB              = 30;
prm.radiated.enableFading        = false;
prm.radiated.fadingModel         = "TDL-A";
prm.radiated.delaySpread_s       = 30e-9;
prm.radiated.maxDoppler_Hz       = 0;
prm.radiated.rxAntennaGain_dBi   = 0;
prm.radiated.rxMismatchLoss_dB   = 0.5;

%% -- RX frontend ---------------------------------------------------------
prm.rxFrontend.enableGain             = true;
prm.rxFrontend.rxGain_dB              = 20;
prm.rxFrontend.enableNF               = true;
prm.rxFrontend.noiseFigure_dB         = 3;
prm.rxFrontend.enableFilter           = true;
prm.rxFrontend.filterBw_Hz            = prm.waveform.channelBW_Hz;
prm.rxFrontend.enablePhaseNoise       = false;
prm.rxFrontend.phaseNoiseLevel_dBcHz  = -90;
prm.rxFrontend.enableCFO              = false;
prm.rxFrontend.cfo_Hz                 = 0;

%% -- RF envelope -> BB conversion impairments ----------------------------
prm.ifRx.enableCFO              = false;
prm.ifRx.cfo_Hz                 = 0.0;
prm.ifRx.enableIQImbalance      = false;
prm.ifRx.iqAmpImbalance_dB      = 0.2;
prm.ifRx.iqPhaseImbalance_deg   = 2.0;
prm.ifRx.enableDCOffset         = false;
prm.ifRx.dcOffset_I             = 0.0;
prm.ifRx.dcOffset_Q             = 0.0;
prm.ifRx.enablePhaseNoise       = false;
prm.ifRx.phaseNoiseStd_deg      = 0.0;

%% -- NR receiver ---------------------------------------------------------
prm.nrRx.enableTimingSync   = true;
prm.nrRx.enableFreqSync     = true;
prm.nrRx.enableChannelEst   = true;
prm.nrRx.equalizer          = "MMSE";  % "MMSE" | "ZF"
prm.nrRx.maxLDPCIterations  = 6;

%% -- Channel coding (LDPC) -----------------------------------------------
% enableLDPC = true  : LDPC encode at TX, soft-decision decode at RX
%              false : no channel coding (legacy hard-decision, backward-compat)
prm.coding.enableLDPC           = true;
prm.coding.targetCodeRate       = prm.waveform.targetCodeRate;  % e.g. 490/1024
prm.coding.ldpcAlgorithm        = "Normalized min-sum";  % BP | Normalized min-sum | Offset min-sum
prm.coding.scalingFactor        = 0.75;  % scaling factor for Normalized min-sum
%
% PDCCH uses Polar coding (3GPP TS 38.212 Sec. 5.3 / 7.3.2)
% LDPC is NOT applied to PDCCH -- Polar codes are used for short DCI payloads
prm.coding.enablePolar          = true;   % Polar encode/decode for PDCCH
prm.coding.polarListSize        = 8;      % SCL list size (3GPP NR: typically 8)

%% -- Global impairment flags ---------------------------------------------
prm.flags.enableIdealOnly            = false;
prm.flags.enableOpticalImpairments   = true;
prm.flags.enableRFImpairments        = true;
prm.flags.enableWirelessImpairments  = true;
prm.flags.enableReceiverNoise        = true;

%% -- Sweep setup ---------------------------------------------------------
prm.sweep.enableDriveSwingSweep  = false;
prm.sweep.driveSwingVpifracVec   = [0.05 0.10 0.15 0.20 0.30 0.40];

%% -- Derived values ------------------------------------------------------
prm.derived.c_m_s           = physconst("LightSpeed");
prm.derived.optFreq_Hz      = prm.derived.c_m_s / prm.opticalTx.lambda_m;
prm.derived.fiberLoss_dB    = prm.fiber.loss_dB_per_km * (prm.fiber.length_m / 1e3);
prm.derived.optTotalLoss_dB = prm.derived.fiberLoss_dB + prm.fiber.connectorLoss_dB;
prm.derived.fspl_dB         = calc_fspl(prm.radiated.distance_m, ...
                                         prm.waveform.fcRF_Hz, ...
                                         prm.derived.c_m_s);
prm.derived.slotDuration_s  = 0.5e-3;
prm.derived.frameDuration_s = 10e-3;

end
