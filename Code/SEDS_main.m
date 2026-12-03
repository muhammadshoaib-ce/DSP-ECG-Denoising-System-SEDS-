%% SIMPLE ECG DENOISING SYSTEM (SEDS)
%  DSP (EEN-325) CEP, Fall 2026, Bahria University Islamabad
%  Method 1: FIR band-pass, Kaiser window
%  Method 2: IIR band-pass, Elliptic high-pass + low-pass cascade
%  XValid: design split (spectra, cutoff check, IIR shift)
%  XTest : evaluation split (final SNR and RMSE)
%  Requires MATLAB R2020a or newer and the Signal Processing Toolbox.

clc; clear; close all;

%% Setup
rootDir = fileparts(mfilename('fullpath'));
if isempty(rootDir)
    rootDir = pwd;
end
addpath(fullfile(rootDir, 'Functions'), fullfile(rootDir, 'Config'));

projectRoot = fileparts(rootDir);
dataFile = fullfile(projectRoot, 'Dataset', 'PhysioNet_MITBIH', 'ECG.mat');
figDir   = fullfile(projectRoot, 'Results', 'Figures');
perfDir  = fullfile(projectRoot, 'Results', 'Performance');
if ~isfolder(figDir),  mkdir(figDir);  end
if ~isfolder(perfDir), mkdir(perfDir); end

if ~isfile(dataFile)
    error('SEDS:noData', 'ECG.mat not found at\n  %s\nSee README.md.', dataFile);
end
if isempty(ver('signal'))
    error('SEDS:toolbox', 'The Signal Processing Toolbox is required.');
end

p = filter_parameters();

%% 1. Dataset
fprintf('\n=== 1. DATASET ===\n');
[Xd, Td, levD, idxD, infoD] = load_dataset(dataFile, 'Valid');
[Xe, Te, levE, idxE, infoE] = load_dataset(dataFile, 'Test');

if ~infoD.structureOk || ~infoE.structureOk
    error('SEDS:structure', 'Unexpected split structure in ECG.mat.');
end
if infoD.nSamples ~= infoE.nSamples
    error('SEDS:segLen', 'The two splits have different segment lengths.');
end

nSamp = infoE.nSamples;
nSegD = infoD.nSegments;
nSegE = infoE.nSegments;
nLevD = numel(levD);
nLevE = numel(levE);
t = (0:nSamp-1).' / p.fs;

% One segment per input SNR level (first segment of each level block)
showD = arrayfun(@(k) find(idxD == k, 1), 1:nLevD);
showE = arrayfun(@(k) find(idxE == k, 1), 1:nLevE);

fprintf('Sampling rate : %d Hz | segment length %d samples (%.2f s)\n', ...
    p.fs, nSamp, nSamp/p.fs);
fprintf('Design split  : XValid, %d segments, levels %s dB\n', ...
    nSegD, strjoin(compose('%g', levD), ', '));
fprintf('Eval split    : XTest , %d segments, levels %s dB\n', ...
    nSegE, strjoin(compose('%g', levE), ', '));
fprintf('readme.txt lists %s dB; XTest levels are reported as measured.\n', ...
    strjoin(compose('%g', p.readmeLevels), ', '));
fprintf('Structure     : same clean ECG per level (max diff %.1e mV), noise scaled copy (max err %.1e mV)\n', ...
    max(infoD.maxCleanDiff, infoE.maxCleanDiff), max(infoD.maxNoiseErr, infoE.maxNoiseErr));
fprintf('Shown segments: XValid %s | XTest %s\n', mat2str(showD), mat2str(showE));

%% 2. Signal analysis (design split)
fprintf('\n=== 2. SIGNAL ANALYSIS (XValid) ===\n');
nBlock = infoD.blockSize;
base   = 1:nBlock;
psdWin = hamming(nSamp);

[Pc, f] = periodogram(Td(:, base) - mean(Td(:, base), 1), psdWin, p.nfft, p.fs);
Pclean  = mean(Pc, 2);
clear Pc
Pnoise = zeros(numel(f), nLevD);
for k = 1:nLevD
    Z = Xd(:, idxD == k) - Td(:, idxD == k);
    Pnoise(:, k) = mean(periodogram(Z - mean(Z, 1), psdWin, p.nfft, p.fs), 2);
end
clear Z
cumClean = cumsum(Pclean) / sum(Pclean);
cumNoise = cumsum(Pnoise(:, 1)) / sum(Pnoise(:, 1));

% Band power shares; level 1 is the noisiest level
bandEdges = [0 1 5 15 40 150];
bandClean = zeros(1, numel(bandEdges)-1);
fprintf('%-13s %9s %9s %14s\n', 'Band (Hz)', 'Clean %', 'Noise %', 'SNR @ worst dB');
for b = 1:numel(bandEdges)-1
    sel = (f >= bandEdges(b)) & (f < bandEdges(b+1));
    pT  = sum(Pclean(sel));
    pN  = sum(Pnoise(sel, 1));
    bandClean(b) = 100 * pT / sum(Pclean);
    fprintf('%-13s %9.2f %9.2f %14.2f\n', sprintf('%g - %g', bandEdges(b), bandEdges(b+1)), ...
        bandClean(b), 100*pN/sum(Pnoise(:, 1)), 10*log10(pT/pN));
end
fprintf('99.9%% of the clean ECG power lies below %.1f Hz\n', f(find(cumClean >= 0.999, 1)));

[fMains, promClean, promNoise] = mains_line(f, Pclean, mean(Pnoise, 2), p.mainsGuard);
if isnan(fMains)
    fprintf('Mains line    : none above %g dB in the clean reference\n', p.mainsGuard);
else
    fprintf('Mains line    : %g Hz, +%.1f dB in the CLEAN reference, %+.1f dB in the noise\n', ...
        fMains, promClean, promNoise);
end

plot_ecg_results('time_analysis', struct('folder', figDir, ...
    'name', 'fig01_time_domain_analysis', 'split', 'XValid', 't', t, ...
    'X', Xd, 'T', Td, 'idx', showD, 'levels', levD, 'cNoisy', p.cNoisy));

plot_ecg_results('freq_analysis', struct('folder', figDir, ...
    'name', 'fig02_frequency_domain_analysis', 'f', f, 'Pclean', Pclean, ...
    'Pnoise', Pnoise, 'cumClean', cumClean, 'cumNoise', cumNoise, ...
    'levels', levD, 'fs', p.fs, 'fL', p.fL, 'fH', p.fH));

%% 3. Cutoff check (design split)
fprintf('\n=== 3. CUTOFF SELECTION (XValid) ===\n');
[fLrule, fHrule, gainGrid, meanGain, feasible] = ...
    select_cutoffs(f, Pclean, Pnoise, p.fLgrid, p.fHgrid, fMains);
iRule = find(p.fLgrid == fLrule, 1);
jRule = find(p.fHgrid == fHrule, 1);
iSel  = find(abs(p.fLgrid - p.fL) < 1e-9, 1);
jSel  = find(abs(p.fHgrid - p.fH) < 1e-9, 1);
if isempty(iSel) || isempty(jSel)
    error('SEDS:cutoff', 'The configured cutoffs are not on the search grid.');
end

fprintf('Rule: highest mean ideal SNR gain, gain > 0 at every level');
if isnan(fMains)
    fprintf('\n');
else
    fprintf(', f_H + 5 Hz below %g Hz\n', fMains);
end
fprintf('Rule selects : f_L = %g Hz, f_H = %g Hz (mean ideal gain %.2f dB)\n', ...
    fLrule, fHrule, meanGain(iRule, jRule));
fprintf('Configured   : f_L = %g Hz, f_H = %g Hz (mean ideal gain %.2f dB)\n', ...
    p.fL, p.fH, meanGain(iSel, jSel));
if iRule ~= iSel || jRule ~= jSel
    warning('SEDS:cutoffMismatch', ...
        'Rule chose f_L = %g, f_H = %g; config uses f_L = %g, f_H = %g.', ...
        fLrule, fHrule, p.fL, p.fH);
end

[~, kBest] = max(meanGain(:));
[iB, jB] = ind2sub(size(meanGain), kBest);
fprintf('Unconstrained best: f_L = %g Hz, f_H = %g Hz (%.2f dB), meets rule: %d\n', ...
    p.fLgrid(iB), p.fHgrid(jB), meanGain(iB, jB), feasible(iB, jB));
fprintf('Selected pair, ideal gain per level (dB):%s\n', ...
    sprintf(' %+.2f', squeeze(gainGrid(iSel, jSel, :))));

plot_ecg_results('cutoff', struct('folder', figDir, 'name', 'fig03_cutoff_selection', ...
    'fLgrid', p.fLgrid, 'fHgrid', p.fHgrid, 'gain', gainGrid, 'levels', levD, ...
    'iSel', iSel, 'jSel', jSel, 'fLsel', p.fL, 'fHsel', p.fH, 'fMains', fMains));

%% 4. Common specification
fprintf('\n=== 4. COMMON FILTER SPECIFICATION ===\n');
fprintf('Stop 0-%g Hz | pass %g-%g Hz | stop %g Hz-Nyquist | ripple <= %g dB | atten >= %g dB\n', ...
    p.Fstop1, p.Fpass1, p.Fpass2, p.Fstop2, p.Apass, p.Astop);

%% 5. Method 1: FIR design
[bF, nF, mF, iF] = design_fir_filter(p);
DF = iF.delay;
pbMask = (iF.fgd >= p.Fpass1) & (iF.fgd <= p.Fpass2);

fprintf('\n=== 5. METHOD 1: FIR (Kaiser window) ===\n');
fprintf('kaiserord estimate %d, beta %.3f | final order %d (%d taps)\n', ...
    iF.estOrder, iF.beta, nF, nF+1);
fprintf('Ripple %.3f dB | stopband %.2f / %.2f dB | overshoot %.3f dB | spec met %d\n', ...
    mF.ripple, mF.atten1, mF.atten2, mF.overshoot, mF.meets);
fprintf('Symmetric (linear phase) %d | delay %d samples (%.3f s)\n', iF.symmetric, DF, DF/p.fs);

plot_ecg_results('fir_response', struct('folder', figDir, ...
    'name', 'fig04_FIR_frequency_response', 'f', p.fvec, 'H', iF.H, ...
    'fgd', iF.fgd, 'gd', iF.gd, 'delay', DF, 'edges', p.edges, ...
    'Apass', p.Apass, 'Astop', p.Astop, 'fs', p.fs, 'order', nF, ...
    'tag', 'FIR', 'method', 'Kaiser window'));
plot_ecg_results('fir_time', struct('folder', figDir, ...
    'name', 'fig05_FIR_time_response', 'b', bF, 'delay', DF));

%% 6. Method 2: IIR design
[sosI, nI, mI, iI] = design_iir_filter(p);
gdPb = iI.gd(pbMask);

fprintf('\n=== 6. METHOD 2: IIR (%s HP + LP) ===\n', iI.family);
fprintf('Order %d (HP %d + LP %d), %d second-order sections\n', ...
    nI, iI.nHp, iI.nLp, iI.sections);
fprintf('Ripple %.3f dB | stopband %.2f / %.2f dB | overshoot %.3f dB | spec met %d\n', ...
    mI.ripple, mI.atten1, mI.atten2, mI.overshoot, mI.meets);
fprintf('Stable %d (largest pole radius %.6f)\n', iI.stable, iI.maxPole);
fprintf('Transient: below 1%% of peak after %d samples, 99.9%% energy in %d samples\n', ...
    iI.n1pct, iI.n999);
fprintf('Passband group delay %.1f to %.1f samples (not linear phase)\n', min(gdPb), max(gdPb));
fprintf('Single band-pass Butterworth alternative: order %d, 99.9%% energy in %d samples\n', ...
    iI.altOrder, iI.altN999);
if ~mI.meets || ~iI.stable
    error('SEDS:iir', 'The IIR filter does not meet the specification or is not stable.');
end

plot_ecg_results('iir_response', struct('folder', figDir, ...
    'name', 'fig06_IIR_frequency_response', 'f', p.fvec, 'H', iI.H, ...
    'fgd', iI.fgd, 'gd', iI.gd, 'delay', NaN, 'edges', p.edges, ...
    'Apass', p.Apass, 'Astop', p.Astop, 'fs', p.fs, 'order', nI, ...
    'tag', 'IIR', 'method', iI.family));
plot_ecg_results('iir_time', struct('folder', figDir, ...
    'name', 'fig07_IIR_time_response', 'h', iI.h, 'n999', iI.n999));
plot_ecg_results('iir_polezero', struct('folder', figDir, ...
    'name', 'fig08_IIR_pole_zero', 'zeros', iI.zeros, 'poles', iI.poles, ...
    'order', nI, 'maxPole', iI.maxPole));
plot_ecg_results('fir_vs_iir', struct('folder', figDir, ...
    'name', 'fig09_FIR_vs_IIR_comparison', 'f', p.fvec, 'HF', iF.H, 'HI', iI.H, ...
    'fgd', iF.fgd, 'gdF', iF.gd, 'gdI', iI.gd, 'fs', p.fs, ...
    'cFIR', p.cFIR, 'cIIR', p.cIIR, 'iirName', iI.family));

%% 7. Alignment (design split) and evaluation window
fprintf('\n=== 7. FILTERING AND ALIGNMENT ===\n');
Xd0 = Xd - mean(Xd, 1);
YdRawF = filter(bF, 1, Xd0);
YdRawI = sosfilt(sosI, Xd0);
clear Xd0

% Aligned samples where the FIR output has full overlap with the input
winFir = (nF - DF + 1) : (nSamp - DF);

% FIR: the delay is known; the search only confirms it
shiftsF = DF-10 : DF+10;
[shiftCheckF, rmseShiftF] = best_shift(YdRawF, Td, (winFir(1)+10):(winFir(end)-10), shiftsF);

% IIR: shift chosen on XValid, excluding the start-up transient
shiftsI = 0 : p.maxIirShift;
winShiftI = max(winFir(1), iI.n1pct + 1) : min(winFir(end), nSamp - p.maxIirShift);
[DI, rmseShiftI] = best_shift(YdRawI, Td, winShiftI, shiftsI);

fprintf('FIR shift : %d samples (design); lowest-RMSE shift on XValid: %d\n', DF, shiftCheckF);
fprintf('IIR shift : %d samples, chosen on XValid, applied unchanged to XTest\n', DI);
if DI == shiftsI(end)
    warning('SEDS:shift', 'The IIR shift is at the limit of the search range.');
end

settledAt = iI.n1pct - DI;
win = max(winFir(1), settledAt + 1) : min(winFir(end), nSamp - DI);
fprintf('Evaluation window: samples %d to %d (%d samples, %.2f s), same for both methods\n', ...
    win(1), win(end), numel(win), numel(win)/p.fs);

% Denoised design-split segments: the same segments as fig01
YdF = remove_delay(YdRawF, DF);
YdI = remove_delay(YdRawI, DI);
clear YdRawF YdRawI
[snrDF, ~] = calculate_metrics(YdF(win, :), Td(win, :));
[snrDI, ~] = calculate_metrics(YdI(win, :), Td(win, :));
plot_ecg_results('output_time', struct('folder', figDir, ...
    'name', 'fig11_output_Y_time_domain_XValid', 'split', 'XValid', ...
    't', t, 'win', win, 'X', Xd, 'T', Td, 'YF', YdF, 'YI', YdI, ...
    'idx', showD, 'levels', levD, 'snrF', snrDF, 'snrI', snrDI, ...
    'cNoisy', p.cNoisy, 'cFIR', p.cFIR, 'cIIR', p.cIIR));
clear Xd Td YdF YdI snrDF snrDI

% Both methods filter exactly the same noisy test input
Xe0   = Xe - mean(Xe, 1);
YrawF = filter(bF, 1, Xe0);
YrawI = sosfilt(sosI, Xe0);
clear Xe0
YF = remove_delay(YrawF, DF);
YI = remove_delay(YrawI, DI);

%% 8. Results (evaluation split)
fprintf('\n=== 8. RESULTS (XTest) ===\n');
[snrIn, rmseIn] = calculate_metrics(Xe(win, :), Te(win, :));
[snrF,  rmseF ] = calculate_metrics(YF(win, :), Te(win, :));
[snrI,  rmseI ] = calculate_metrics(YI(win, :), Te(win, :));

% Error split: distortion = filtered clean - clean, residual = filtered noisy - filtered clean
T0 = Te - mean(Te, 1);
TF = remove_delay(filter(bF, 1, T0), DF);
TI = remove_delay(sosfilt(sosI, T0), DI);
clear T0
[~, distF] = calculate_metrics(TF(win, :), Te(win, :));
[~, distI] = calculate_metrics(TI(win, :), Te(win, :));
[~, resF ] = calculate_metrics(YF(win, :), TF(win, :));
[~, resI ] = calculate_metrics(YI(win, :), TI(win, :));
clear TF TI
crossF = mean(rmseF.^2 - distF.^2 - resF.^2);
crossI = mean(rmseI.^2 - distI.^2 - resI.^2);

nRow  = nLevE + 1;
Level = strings(nRow, 1);
[SNR_in, SNR_FIR, SNR_IIR, RMSE_in, RMSE_FIR, RMSE_IIR, FIR_better_pct, ...
 Dist_FIR, Dist_IIR, Noise_FIR, Noise_IIR] = deal(zeros(nRow, 1));
for r = 1:nRow
    if r <= nLevE
        sel = (idxE == r);
        Level(r) = sprintf('%g dB', levE(r));
    else
        sel = true(1, nSegE);
        Level(r) = "All";
    end
    SNR_in(r)   = mean(snrIn(sel));
    SNR_FIR(r)  = mean(snrF(sel));
    SNR_IIR(r)  = mean(snrI(sel));
    RMSE_in(r)  = mean(rmseIn(sel));
    RMSE_FIR(r) = mean(rmseF(sel));
    RMSE_IIR(r) = mean(rmseI(sel));
    FIR_better_pct(r) = 100 * mean(snrF(sel) > snrI(sel));
    Dist_FIR(r)  = mean(distF(sel));
    Dist_IIR(r)  = mean(distI(sel));
    Noise_FIR(r) = mean(resF(sel));
    Noise_IIR(r) = mean(resI(sel));
end
Gain_FIR = SNR_FIR - SNR_in;
Gain_IIR = SNR_IIR - SNR_in;

perfTable = table(Level, round(SNR_in, 2), round(SNR_FIR, 2), round(SNR_IIR, 2), ...
    round(Gain_FIR, 2), round(Gain_IIR, 2), round(RMSE_in, 4), round(RMSE_FIR, 4), ...
    round(RMSE_IIR, 4), round(FIR_better_pct, 1), round(Dist_FIR, 4), round(Dist_IIR, 4), ...
    round(Noise_FIR, 4), round(Noise_IIR, 4), 'VariableNames', ...
    {'Level', 'SNR_in_dB', 'SNR_FIR_dB', 'SNR_IIR_dB', 'Gain_FIR_dB', 'Gain_IIR_dB', ...
     'RMSE_in_mV', 'RMSE_FIR_mV', 'RMSE_IIR_mV', 'FIR_better_pct', ...
     'Dist_FIR_mV', 'Dist_IIR_mV', 'Noise_FIR_mV', 'Noise_IIR_mV'});
fprintf('Mean-removed SNR and RMSE on the common window, %d segments\n', nSegE);
disp(perfTable(:, 1:10));
disp(perfTable(:, [1 11:14]));
fprintf('Cross term share of MSE: FIR %+.1f%% | IIR %+.1f%%\n', ...
    100*crossF/mean(rmseF.^2), 100*crossI/mean(rmseI.^2));

filtTable = table(["FIR"; "IIR"], ...
    ["Kaiser window"; string(iI.family) + " HP + LP"], ...
    [nF; nI], [iF.multDirect; iI.multSos], [iF.multFolded; iI.multDirect], ...
    [DF; DI], round([DF; DI] / p.fs, 3), ["yes"; "no"], ...
    round([DF; min(gdPb)], 1), round([DF; max(gdPb)], 1), ...
    round([mF.ripple; mI.ripple], 3), round([mF.atten1; mI.atten1], 2), ...
    round([mF.atten2; mI.atten2], 2), ...
    'VariableNames', {'Filter', 'Method', 'Order', 'Mults_implemented', ...
    'Mults_alternative', 'Shift_samples', 'Shift_s', 'Linear_phase', ...
    'GD_pass_min', 'GD_pass_max', 'Ripple_dB', 'Atten_low_dB', 'Atten_high_dB'});
disp(filtTable);

writetable(perfTable, fullfile(perfDir, 'comparison_table.csv'));
writetable(filtTable, fullfile(perfDir, 'filter_characteristics.csv'));

%% 9. Output figures (evaluation split)
Tw    = Te - mean(Te(win, :), 1);
rmsFt = sqrt(mean(((YF - mean(YF(win, :), 1)) - Tw).^2, 2));
rmsIt = sqrt(mean(((YI - mean(YI(win, :), 1)) - Tw).^2, 2));
i1 = showE(1);
plot_ecg_results('alignment', struct('folder', figDir, ...
    'name', 'fig10_delay_and_alignment', 't', t, ...
    'Tshow', Te(:, i1) - mean(Te(win, i1)), 'YrawF', YrawF, 'YF', YF, ...
    'YrawI', YrawI, 'YI', YI, 'idx', i1, 'DF', DF, 'DI', DI, ...
    'shiftsF', shiftsF, 'rmseShiftF', rmseShiftF, 'shiftsI', shiftsI, ...
    'rmseShiftI', rmseShiftI, 'win', win, 'rmsF', rmsFt, 'rmsI', rmsIt, ...
    'fs', p.fs, 'cFIR', p.cFIR, 'cIIR', p.cIIR));
clear YrawF YrawI Tw rmsFt rmsIt

plot_ecg_results('output_time', struct('folder', figDir, ...
    'name', 'fig12_output_Y_time_domain_XTest', 'split', 'XTest', ...
    't', t, 'win', win, 'X', Xe, 'T', Te, 'YF', YF, 'YI', YI, ...
    'idx', showE, 'levels', levE, 'snrF', snrF, 'snrI', snrI, ...
    'cNoisy', p.cNoisy, 'cFIR', p.cFIR, 'cIIR', p.cIIR));

Xcw = Xe(win, :) - mean(Xe(win, :), 1);
Tcw = Te(win, :) - mean(Te(win, :), 1);
Fcw = YF(win, :) - mean(YF(win, :), 1);
Icw = YI(win, :) - mean(YI(win, :), 1);
[fp, PxL] = level_psd(Xcw, p, idxE, nLevE);
[~,  PcL] = level_psd(Tcw, p, idxE, nLevE);
[~,  PFL] = level_psd(Fcw, p, idxE, nLevE);
[~,  PIL] = level_psd(Icw, p, idxE, nLevE);
[~,  EnL] = level_psd(Xcw - Tcw, p, idxE, nLevE);
[~,  EFL] = level_psd(Fcw - Tcw, p, idxE, nLevE);
[~,  EIL] = level_psd(Icw - Tcw, p, idxE, nLevE);
clear Xcw Tcw Fcw Icw

plot_ecg_results('output_freq', struct('folder', figDir, ...
    'name', 'fig13_output_Y_frequency_domain', 'f', fp, 'Pnoisy', PxL, ...
    'Pclean', PcL, 'Pfir', PFL, 'Piir', PIL, 'Eraw', EnL, 'Efir', EFL, ...
    'Eiir', EIL, 'levels', levE, 'cNoisy', p.cNoisy, 'cFIR', p.cFIR, 'cIIR', p.cIIR));

plot_ecg_results('performance', struct('folder', figDir, ...
    'name', 'fig14_performance_comparison', 'labels', Level(1:nLevE), ...
    'gainF', Gain_FIR(1:nLevE), 'gainI', Gain_IIR(1:nLevE), ...
    'rmseIn', RMSE_in(1:nLevE), 'rmseF', RMSE_FIR(1:nLevE), 'rmseI', RMSE_IIR(1:nLevE), ...
    'cNoisy', p.cNoisy, 'cFIR', p.cFIR, 'cIIR', p.cIIR));

%% 10. Conclusion
a = nRow;
fprintf('\n=== 10. CONCLUSION (XTest, all segments) ===\n');
fprintf('Mean SNR gain : FIR %+.2f dB | IIR %+.2f dB\n', Gain_FIR(a), Gain_IIR(a));
fprintf('Mean RMSE     : input %.4f | FIR %.4f | IIR %.4f mV\n', RMSE_in(a), RMSE_FIR(a), RMSE_IIR(a));
fprintf('FIR output SNR higher than IIR in %.1f%% of segments\n', FIR_better_pct(a));
fprintf('Distortion    : FIR %.4f | IIR %.4f mV\n', Dist_FIR(a), Dist_IIR(a));
fprintf('Residual noise: FIR %.4f | IIR %.4f mV\n', Noise_FIR(a), Noise_IIR(a));

if Gain_FIR(a) > Gain_IIR(a) && RMSE_FIR(a) < RMSE_IIR(a)
    best = 'FIR';
elseif Gain_IIR(a) > Gain_FIR(a) && RMSE_IIR(a) < RMSE_FIR(a)
    best = 'IIR';
else
    best = 'mixed (SNR and RMSE disagree)';
end
fprintf('Better on both metrics: %s\n', best);
fprintf('Cost per sample: FIR %d mults (filter), IIR %d mults (sosfilt)\n', ...
    iF.multDirect, iI.multSos);
fprintf('Group delay in passband: FIR %d samples constant | IIR %.1f to %.1f samples\n', ...
    DF, min(gdPb), max(gdPb));
fprintf('Clean ECG power in 1-5 Hz band: %.1f%%\n', bandClean(2));
fprintf('Figures: %s\nTables : %s\n', figDir, perfDir);

%% Local functions
function Y = remove_delay(Yraw, D)
% Advance every column by D samples; the last D rows become NaN
Y = nan(size(Yraw));
Y(1:end-D, :) = Yraw(D+1:end, :);
end

function [shift, rmseByShift] = best_shift(Yraw, T, win, shifts)
% Shift with the lowest mean RMSE between Yraw(win + s, :) and T(win, :)
if win(end) + max(shifts) > size(Yraw, 1) || win(1) + min(shifts) < 1
    error('SEDS:shiftRange', 'Window plus shift runs outside the signal.');
end
rmseByShift = zeros(size(shifts));
for s = 1:numel(shifts)
    [~, r] = calculate_metrics(Yraw(win + shifts(s), :), T(win, :));
    rmseByShift(s) = mean(r);
end
[~, k] = min(rmseByShift);
shift = shifts(k);
end

function [fL, fH, gain, meanGain, feasible] = select_cutoffs(f, Pclean, Pnoise, fLgrid, fHgrid, fMains)
% Ideal band-pass SNR gain from average spectra:
% error power = clean power outside the band + noise power inside it.
% Rule: highest mean gain with gain > 0 at every level and f_H + 5 < f_mains.
nL = numel(fLgrid);
nH = numel(fHgrid);
gain = zeros(nL, nH, size(Pnoise, 2));
snrIn = 10*log10(sum(Pclean) ./ sum(Pnoise, 1));
for i = 1:nL
    for j = 1:nH
        inBand = (f >= fLgrid(i)) & (f <= fHgrid(j));
        errPow = sum(Pclean(~inBand)) + sum(Pnoise(inBand, :), 1);
        gain(i, j, :) = 10*log10(sum(Pclean) ./ errPow) - snrIn;
    end
end
meanGain = mean(gain, 3);

feasible = all(gain > 0, 3);
if ~isnan(fMains)
    feasible = feasible & repmat(fHgrid(:).' + 5 < fMains, nL, 1);
end
if ~any(feasible(:))
    error('SEDS:cutoff', 'No cutoff pair satisfies the selection rule.');
end

score = meanGain;
score(~feasible) = -Inf;
[ii, jj] = find(score == max(score(:)));
pairs = sortrows([reshape(fLgrid(ii), [], 1), reshape(fHgrid(jj), [], 1)]);
fL = pairs(1, 1);
fH = pairs(1, 2);
end

function [fMains, promClean, promNoise] = mains_line(f, Pclean, Pnoise, guardDb)
% Height of a 50 or 60 Hz peak above the median 2-6 Hz away from it
cand = [50 60];
pc = zeros(1, 2);
pn = zeros(1, 2);
for k = 1:2
    [~, i0] = min(abs(f - cand(k)));
    nb = (abs(f - cand(k)) >= 2) & (abs(f - cand(k)) <= 6);
    pc(k) = 10*log10(Pclean(i0) / median(Pclean(nb)));
    pn(k) = 10*log10(Pnoise(i0) / median(Pnoise(nb)));
end
[promClean, k] = max(pc);
promNoise = pn(k);
fMains = NaN;
if promClean >= guardDb
    fMains = cand(k);
end
end

function [fp, Plev] = level_psd(Z, p, levelIdx, nLev)
% Average periodogram of the columns of Z for each input SNR level
[P, fp] = periodogram(Z, hamming(size(Z, 1)), p.nfft, p.fs);
Plev = zeros(numel(fp), nLev);
for k = 1:nLev
    Plev(:, k) = mean(P(:, levelIdx == k), 2);
end
end
