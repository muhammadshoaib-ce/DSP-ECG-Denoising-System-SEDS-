%% ========================================================================
%  SIMPLE ECG DENOISING SYSTEM (SEDS)  -  REVISION 2
%  Digital Signal Processing (EEN-325) | CEP | Fall 2026
%  Bahria University, Islamabad
%
%  Dataset  : PhysioNet MIT-BIH ECG Denoising Dataset (ECG.mat)
%  Method 1 : FIR band-pass filter (Kaiser window method)
%  Method 2 : IIR band-pass filter (Butterworth high-pass + low-pass)
%
%  Data use (no test data in the design stage):
%    Validation split (XValid) -> Parts 2 to 4  (noise analysis, cutoff selection)
%    Test split (XTest)        -> Parts 8 to 13 (filtering, final evaluation)
%
%  The script runs the full project from start to finish:
%    Part 1   Load and verify the dataset (validation and test splits)
%    Part 2   Time-domain analysis of the noisy ECG (validation split)
%    Part 3   Frequency-domain analysis and noise identification (validation)
%    Part 4   Cutoff frequency selection from the measured spectra (validation)
%    Part 5   Common filter specification (same for FIR and IIR)
%    Part 6   Method 1: FIR filter design and analysis
%    Part 7   Method 2: IIR filter design and analysis
%    Part 8   Filtering of the same noisy input with both filters (test split)
%    Part 9   Delay removal and alignment
%    Part 10  SNR and RMSE evaluation
%    Part 11  Comparative tables
%    Part 12  Final output figures
%    Part 13  Conclusion and saved results
%
%  Revision 2 changes (verified with SEDS_diag.m):
%    1. Parts 2 to 4 use the validation split, so the test split is used
%       only for the final evaluation (removes test data leakage).
%    2. Stopband attenuation is also checked at the exact edge frequencies
%       (0.5 Hz and 45 Hz). The filter table reports the worst case.
%    The filters, the IIR alignment and the evaluation are unchanged.
%
%  Requirements : MATLAB R2020a or newer, Signal Processing Toolbox
%  Folder layout:
%    <project root>\SEDS_main.m                               (this file)
%    <project root>\PhysionetMITBIH\PhysionetMITBIH\ECG.mat   (dataset)
%  Outputs (created automatically):
%    <project root>\SEDS_Output\Figures\*.jpg
%    <project root>\SEDS_Output\Results\*.csv, *.xlsx, *.mat, SEDS_log.txt
%% ========================================================================

clc; clear; close all;

%% PART 0: SETUP
projectRoot = fileparts(mfilename('fullpath'));
if isempty(projectRoot)
    projectRoot = pwd;                       % when run as a selection
end
dataFile = fullfile(projectRoot, 'PhysionetMITBIH', 'PhysionetMITBIH', 'ECG.mat');
if ~isfile(dataFile)
    altFile = fullfile(projectRoot, 'PhysionetMITBIH', 'ECG.mat');
    if isfile(altFile)
        dataFile = altFile;
    else
        error('SEDS:noData', 'ECG.mat not found. Expected location:\n%s', dataFile);
    end
end

outDir = fullfile(projectRoot, 'SEDS_Output');
figDir = fullfile(outDir, 'Figures');
resDir = fullfile(outDir, 'Results');
if ~isfolder(figDir), mkdir(figDir); end
if ~isfolder(resDir), mkdir(resDir); end

logFile = fullfile(resDir, 'SEDS_log.txt');
if isfile(logFile), delete(logFile); end
diary(logFile);                              % saves all printed results

if ~license('test', 'Signal_Toolbox') || isempty(ver('signal'))
    error('SEDS:toolbox', 'The Signal Processing Toolbox is required.');
end
fprintf('SEDS run started: %s | MATLAB %s\n', char(datetime('now')), version);
fprintf('Script revision 2: design on XValid, evaluation on XTest, exact-edge stopband check\n');

fs    = 300;                                 % sampling frequency (Hz), from readme.txt
nyq   = fs / 2;                              % Nyquist frequency (Hz)
cFIR  = [1 0 0];                             % plot colour: FIR
cIIR  = [0 0.6 0];                           % plot colour: IIR
cGray = [0.7 0.7 0.7];                       % plot colour: noisy input

%% PART 1: LOAD AND VERIFY THE DATASET
% Two splits are used so that no test data enters the design stage:
%   XValid / TValid -> Parts 2 to 4  (noise analysis, cutoff selection)
%   XTest  / TTest  -> Parts 8 to 13 (filtering, final evaluation)
fprintf('\n============ PART 1: LOAD AND VERIFY THE DATASET ============\n');
fprintf('Data file: %s\n', dataFile);
info = whos('-file', dataFile);
totalSeg = 0;
for i = 1:numel(info)
    fprintf('  %-7s %-5s %s\n', info(i).name, info(i).class, mat2str(info(i).size));
    if startsWith(info(i).name, 'X')
        totalSeg = totalSeg + info(i).size(1);
    end
end
fprintf('Total noisy segments in the dataset: %d (X = noisy, T = clean)\n', totalSeg);
fprintf('Design split: XValid (Parts 2 to 4) | Evaluation split: XTest (Parts 8 to 13)\n');

% Test split. Same variable names as before, so Parts 8 to 13 are unchanged.
[X, T, noise, snrLabel, snrLevels, levelIdx] = loadSplit(dataFile, 'XTest', 'TTest');
[Nseg, numSeg] = size(X);                    % noisy ECG (1024 x 2880), one segment per column
numLev  = numel(snrLevels);
nUnique = numSeg / numLev;                   % unique ECG/noise pairs
t = (0:Nseg-1) / fs;                         % time axis (s)
fprintf('\nTest split: %d segments of %d samples (%.2f s at %d Hz)\n', numSeg, Nseg, Nseg/fs, fs);
checkSplit(T, noise, snrLevels, levelIdx);
showIdx = (0:numLev-1)*nUnique + 1;          % same ECG at every level (Parts 9 and 12)

% Validation split. Used only in Parts 2 to 4.
[Xa, Ta, noiseA, snrLabelA, snrLevelsA, levelIdxA] = loadSplit(dataFile, 'XValid', 'TValid');
numSegA  = size(Xa, 2);
numLevA  = numel(snrLevelsA);
nUniqueA = numSegA / numLevA;
baseA    = 1:nUniqueA;                       % segments of the first level
fprintf('\nValidation split: %d segments of %d samples\n', numSegA, size(Xa, 1));
checkSplit(Ta, noiseA, snrLevelsA, levelIdxA);
if size(Xa, 1) ~= Nseg
    error('SEDS:segLen', 'Validation and test segments have different lengths.');
end

% Quantization check on the test split (MIT-BIH: 200 ADC units per mV, so 0.005 mV steps)
qT = max(abs(T(:)*200 - round(T(:)*200)));
qX = max(abs(X(:)*200 - round(X(:)*200)));
fprintf('\nOffset from 0.005 mV grid (test split): clean %.6f | noisy %.6f\n', qT, qX);

%% PART 2: TIME-DOMAIN ANALYSIS (VALIDATION SPLIT)
fprintf('\n============ PART 2: TIME-DOMAIN ANALYSIS (validation split) ============\n');
segMeanT = mean(Ta, 1);
fprintf('Clean : min %.3f | max %.3f | mean %.3f mV\n', min(Ta(:)), max(Ta(:)), mean(Ta(:)));
fprintf('Noisy : min %.3f | max %.3f | mean %.3f mV\n', min(Xa(:)), max(Xa(:)), mean(Xa(:)));
fprintf('DC offset of clean segments: min %.3f | max %.3f | median %.3f mV\n', ...
    min(segMeanT), max(segMeanT), median(segMeanT));

showIdxA = (0:numLevA-1)*nUniqueA + 1;       % same ECG shown at every level

fig = figure('Name', 'Time-domain analysis', 'Position', [40 40 1200 250*numLevA]);
for k = 1:numLevA
    idx = showIdxA(k);
    subplot(numLevA, 2, 2*k-1);
    plot(t, Xa(:, idx), 'Color', cGray); hold on;
    plot(t, Ta(:, idx), 'b', 'LineWidth', 1); hold off; grid on; xlim([0 t(end)]);
    title(sprintf('Noisy vs clean | validation segment %d | input SNR %.2f dB', idx, snrLevelsA(k)));
    ylabel('Amplitude (mV)');
    if k == 1, legend('Noisy (X)', 'Clean (T)', 'Location', 'best'); end
    subplot(numLevA, 2, 2*k);
    plot(t, noiseA(:, idx), 'Color', [0.8 0 0]); grid on; xlim([0 t(end)]);
    title(sprintf('Added noise (X - T) | validation segment %d', idx));
    ylabel('Amplitude (mV)');
end
subplot(numLevA, 2, 2*numLevA-1); xlabel('Time (s)');
subplot(numLevA, 2, 2*numLevA);   xlabel('Time (s)');
saveJpg(fig, figDir, 'fig01_time_domain_analysis');

%% PART 3: FREQUENCY-DOMAIN ANALYSIS AND NOISE IDENTIFICATION (VALIDATION SPLIT)
fprintf('\n============ PART 3: FREQUENCY-DOMAIN ANALYSIS (validation split) ============\n');
nfft = 4096;                                 % FFT length (zero padding)
winH = hamming(Nseg);                        % window against spectral leakage
Tc = Ta - mean(Ta, 1);                       % means removed before the PSD
Nc = noiseA - mean(noiseA, 1);
Xc = Xa - mean(Xa, 1);

[PtAll, f] = periodogram(Tc(:, baseA), winH, nfft, fs);
Pt = mean(PtAll, 2);                         % average clean PSD (mV^2/Hz)
clear PtAll
Pn = zeros(numel(f), numLevA);               % average noise PSD per level
Px = zeros(numel(f), numLevA);               % average noisy PSD per level
for k = 1:numLevA
    idxK = (k-1)*nUniqueA + baseA;
    Pn(:, k) = mean(periodogram(Nc(:, idxK), winH, nfft, fs), 2);
    Px(:, k) = mean(periodogram(Xc(:, idxK), winH, nfft, fs), 2);
end
clear Tc Nc Xc
fprintf('Frequency resolution: about fs/N = %.3f Hz\n', fs/Nseg);

% Cumulative power
cumT = cumsum(Pt) / sum(Pt);
cumN = cumsum(Pn(:, 1)) / sum(Pn(:, 1));     % noise shape is the same at every level
fprintf('\nFrequency below which a share of power lies:\n');
fprintf('%8s %12s %12s\n', 'Share', 'Clean (Hz)', 'Noise (Hz)');
for p = [0.01 0.05 0.50 0.90 0.95 0.99 0.999]
    fprintf('%7.1f%% %12.2f %12.2f\n', 100*p, f(find(cumT >= p, 1)), f(find(cumN >= p, 1)));
end

% Band power table
bandEdges = [0 0.5 1 5 15 40 100 150];
fprintf('\nPower per band (share of total) and band SNR per level:\n');
fprintf('%-14s %9s %9s', 'Band (Hz)', 'Clean %', 'Noise %');
for k = 1:numLevA, fprintf(' %12s', sprintf('SNR@%gdB', snrLevelsA(k))); end
fprintf('\n');
for b = 1:numel(bandEdges)-1
    if b < numel(bandEdges)-1
        sel = (f >= bandEdges(b)) & (f < bandEdges(b+1));
    else
        sel = (f >= bandEdges(b)) & (f <= bandEdges(b+1));
    end
    pT = sum(Pt(sel));
    pN = sum(Pn(sel, :), 1);
    fprintf('%-14s %9.2f %9.2f', sprintf('%g - %g', bandEdges(b), bandEdges(b+1)), ...
        100*pT/sum(Pt), 100*pN(1)/sum(Pn(:, 1)));
    fprintf(' %12.2f', 10*log10(pT ./ pN));
    fprintf('\n');
end

% Powerline check: is there a 50/60 Hz peak, and is it in the clean ECG or in the noise?
fprintf('\nPowerline check (peak above nearby median, dB):\n');
fprintf('%8s %10s %10s %10s\n', 'Freq', 'Noisy', 'Clean', 'Noise');
for f0 = [50 60]
    [~, i0] = min(abs(f - f0));
    nb = (abs(f - f0) >= 2) & (abs(f - f0) <= 6);
    pk = @(P) 10*log10(P(i0) / median(P(nb)));
    fprintf('%6d Hz %10.2f %10.2f %10.2f\n', f0, pk(mean(Px, 2)), pk(Pt), pk(Pn(:, 1)));
end

fig = figure('Name', 'Frequency-domain analysis', 'Position', [60 40 1200 800]);
subplot(2, 2, 1);
plot(f, 10*log10(Pt), 'b', 'LineWidth', 1.5); hold on;
plot(f, 10*log10(Pn)); hold off; grid on; xlim([0 nyq]);
title('Average PSD: clean ECG vs noise (validation split)'); xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');
legend([{'Clean (T)'}, compose('Noise @ %g dB', snrLevelsA)], 'Location', 'northeast');
subplot(2, 2, 2);
plot(f, 10*log10(Pt), 'b', 'LineWidth', 1.5); hold on;
plot(f, 10*log10(Pn)); hold off; grid on; xlim([0 40]);
title('Average PSD: zoom 0 - 40 Hz'); xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');
subplot(2, 2, 3);
plot(f, 10*log10(Pt ./ Pn)); hold on;
yline(0, 'k--', 'LineWidth', 1.2); hold off; grid on; xlim([0 40]);
title('Clean PSD / noise PSD (above 0 dB: ECG stronger)');
xlabel('Frequency (Hz)'); ylabel('Ratio (dB)');
legend(compose('Input SNR %g dB', snrLevelsA), 'Location', 'best');
subplot(2, 2, 4);
plot(f, 100*cumT, 'b', 'LineWidth', 1.5); hold on;
plot(f, 100*cumN, 'r', 'LineWidth', 1.5); hold off; grid on; xlim([0 40]); ylim([0 100]);
title('Cumulative power'); xlabel('Frequency (Hz)'); ylabel('Cumulative power (%)');
legend('Clean (T)', 'Noise', 'Location', 'southeast');
saveJpg(fig, figDir, 'fig02_frequency_domain_analysis');

%% PART 4: CUTOFF FREQUENCY SELECTION (VALIDATION SPLIT)
% For each pair (fL, fH), the output SNR of an IDEAL band-pass filter is
% estimated from the average spectra:
%   error power = clean power outside the band + noise power inside the band
% This is used only to compare cutoff choices.
fprintf('\n============ PART 4: CUTOFF FREQUENCY SELECTION (validation split) ============\n');
fLgrid = [0.3 0.5 0.67 0.8 1.0 1.2 1.5 2.0 2.5];
fHgrid = [20 25 30 35 40 45 50 60];
snrInAC = 10*log10(sum(Pt) ./ sum(Pn, 1));
gainIdeal = zeros(numel(fLgrid), numel(fHgrid), numLevA);
for i = 1:numel(fLgrid)
    for j = 1:numel(fHgrid)
        inBand = (f >= fLgrid(i)) & (f <= fHgrid(j));
        errPow = sum(Pt(~inBand)) + sum(Pn(inBand, :), 1);
        gainIdeal(i, j, :) = 10*log10(sum(Pt) ./ errPow) - snrInAC;
    end
end
meanGain = mean(gainIdeal, 3);
fprintf('Mean ideal SNR gain over all levels (dB): rows fL, columns fH\n');
fprintf('%8s', 'fL\fH'); fprintf('%8g', fHgrid); fprintf('\n');
for i = 1:numel(fLgrid)
    fprintf('%8.2f', fLgrid(i)); fprintf('%8.2f', meanGain(i, :)); fprintf('\n');
end
[~, iBest] = max(meanGain(:));
[ib, jb] = ind2sub(size(meanGain), iBest);
fprintf('Best mean gain: fL = %.2f Hz, fH = %g Hz -> %.2f dB\n', fLgrid(ib), fHgrid(jb), meanGain(ib, jb));
fprintf('\nIdeal gain per level vs fL (fH = %g Hz):\n', fHgrid(jb));
fprintf('%8s', 'fL');
for k = 1:numLevA, fprintf('%10s', sprintf('%g dB', snrLevelsA(k))); end
fprintf('\n');
for i = 1:numel(fLgrid)
    fprintf('%8.2f', fLgrid(i)); fprintf('%10.2f', squeeze(gainIdeal(i, jb, :))); fprintf('\n');
end

% Selected cutoffs: the centres of the Part 5 transition bands.
% The ideal gain at this pair is read from the grid, not assumed.
fLsel = 1.0;
fHsel = 40;
iSel = find(abs(fLgrid - fLsel) < 1e-9, 1);
jSel = find(abs(fHgrid - fHsel) < 1e-9, 1);
selGain = squeeze(gainIdeal(iSel, jSel, :)).';
fprintf('\nSelected: fL = %.2f Hz, fH = %g Hz -> mean ideal gain %.2f dB (grid best %.2f dB)\n', ...
    fLsel, fHsel, meanGain(iSel, jSel), meanGain(ib, jb));
fprintf('Selected pair, ideal gain per level (dB):');
fprintf(' %.2f', selGain); fprintf('\n');
fprintf('Selected pair gives positive ideal gain at every level: %d\n', all(selGain > 0));

fig = figure('Name', 'Cutoff selection', 'Position', [100 100 900 450]);
plot(fLgrid, squeeze(gainIdeal(:, jb, :)), '-o', 'LineWidth', 1.2); hold on;
plot(fLgrid, meanGain(:, jb), 'k--o', 'LineWidth', 1.5); hold off; grid on;
xlabel('High-pass cutoff f_L (Hz)'); ylabel('Ideal SNR gain (dB)');
title(sprintf('Ideal band-pass SNR gain vs f_L (f_H = %g Hz, validation split)', fHgrid(jb)));
legend([compose('Level %g dB', snrLevelsA), {'Mean'}], 'Location', 'best');
saveJpg(fig, figDir, 'fig03_cutoff_selection');

clear Xa Ta noiseA Px                        % validation data no longer needed

%% PART 5: COMMON FILTER SPECIFICATION (SAME FOR FIR AND IIR)
% Transition bands are centred on fL = 1 Hz and fH = 40 Hz (Part 4).
% 20 dB stopband attenuation: see the band SNR table in Part 3 for the
% strength of the noise in the 0 - 0.5 Hz band.
Fstop1 = 0.5;                                % lower stopband edge (Hz)
Fpass1 = 1.5;                                % lower passband edge (Hz)
Fpass2 = 35;                                 % upper passband edge (Hz)
Fstop2 = 45;                                 % upper stopband edge (Hz)
Apass  = 1;                                  % max passband ripple, peak to peak (dB)
Astop  = 20;                                 % min stopband attenuation (dB)
edges  = [Fstop1 Fpass1 Fpass2 Fstop2];
nPts   = 2^15;                               % frequency points for analysis
fprintf('\n============ PART 5: COMMON FILTER SPECIFICATION ============\n');
fprintf('Stopband %g Hz | passband %g - %g Hz | stopband %g Hz\n', Fstop1, Fpass1, Fpass2, Fstop2);
fprintf('Passband ripple <= %g dB | stopband attenuation >= %g dB\n', Apass, Astop);

%% PART 6: METHOD 1 - FIR FILTER DESIGN AND ANALYSIS (KAISER WINDOW)
% Equiripple design was tested and rejected: with unequal transition widths
% (1 Hz and 10 Hz) it produced a large gain peak in the 35 - 45 Hz band.
fprintf('\n============ PART 6: FIR DESIGN (KAISER WINDOW) ============\n');
devPass = (10^(Apass/20) - 1) / (10^(Apass/20) + 1);    % passband deviation
devStop = 10^(-Astop/20);                               % stopband deviation
[nKaiser, WnF, betaF, ftypeF] = kaiserord(edges, [0 1 0], [devStop devPass devStop], fs);
fprintf('kaiserord estimate: order %d, beta = %.3f, -6 dB cutoffs %.2f and %.2f Hz\n', ...
    nKaiser, betaF, WnF(1)*nyq, WnF(2)*nyq);

nF = nKaiser + mod(nKaiser, 2);              % even order gives a whole-sample delay
while true
    bF = fir1(nF, WnF, ftypeF, kaiser(nF + 1, betaF), 'noscale');
    [HF, fH] = freqz(bF, 1, nPts, fs);
    mF = measureResp(HF, fH, edges);
    if specMet(mF, Apass, Astop), break; end
    nF = nF + 2;                             % raise order until the measured response meets spec
    if nF > 1000, error('SEDS:fir', 'FIR spec not met below order 1000.'); end
end
DF = nF / 2;                                 % FIR group delay (samples), linear phase
fprintf('Final FIR: order %d (%d taps) | group delay %d samples = %.3f s\n', nF, nF+1, DF, DF/fs);
fprintf('Measured: ripple %.3f dB | stopband 1 %.2f dB | stopband 2 %.2f dB | overshoot %.3f dB\n', ...
    mF.ripple, mF.atten1, mF.atten2, mF.overshoot);
fprintf('Largest coefficient %.4f | symmetric (linear phase): %d\n', max(abs(bF)), ...
    max(abs(bF - fliplr(bF))) < 1e-12);

% Exact-edge check: 0.5 Hz and 45 Hz are not points of the frequency grid,
% so the response is also evaluated at the edges themselves. The table
% reports the worst (lowest) of the grid value and the exact-edge value.
attEdgeF = -20*log10(abs(freqz(bF, 1, [Fstop1 Fstop2], fs)));
attEdgeF = attEdgeF(:).';
mF.atten1w = min(mF.atten1, attEdgeF(1));    % worst case, lower stopband
mF.atten2w = min(mF.atten2, attEdgeF(2));    % worst case, upper stopband
fprintf('Exact stopband edges: %.4f dB at %g Hz | %.4f dB at %g Hz\n', ...
    attEdgeF(1), Fstop1, attEdgeF(2), Fstop2);
fprintf('Worst-case stopband : %.4f dB | %.4f dB -> %s\n', mF.atten1w, mF.atten2w, ...
    stopVerdict(mF.atten1w, mF.atten2w, Astop));

ws = warning('off', 'all');                  % grpdelay warns at zeros on the unit circle
[gdF, fg] = grpdelay(bF, 1, nPts, fs);
warning(ws);

fig = figure('Name', 'FIR frequency response', 'Position', [60 60 1100 750]);
subplot(2, 2, 1);
plot(fH, 20*log10(abs(HF)+eps), 'b'); grid on; xlim([0 nyq]); ylim([-80 5]);
plotMask(edges, Apass, Astop, nyq, true);
title(sprintf('FIR magnitude response (Kaiser, order %d)', nF));
xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
subplot(2, 2, 2);
plot(fH, 20*log10(abs(HF)+eps), 'b'); grid on; xlim([0 5]); ylim([-40 5]);
plotMask(edges, Apass, Astop, nyq, true);
title('Magnitude: zoom on low edge (0 - 5 Hz)');
xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
subplot(2, 2, 3);
plot(fH, unwrap(angle(HF)), 'b'); grid on; xlim([0 50]);
title('Phase response (unwrapped)'); xlabel('Frequency (Hz)'); ylabel('Phase (rad)');
subplot(2, 2, 4);
plot(fg, gdF, 'b'); grid on; xlim([0 nyq]); ylim([DF-10 DF+10]);
yline(DF, 'r--', sprintf('%d samples', DF));
title('Group delay (constant: linear phase)'); xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
saveJpg(fig, figDir, 'fig04_FIR_frequency_response');

fig = figure('Name', 'FIR time response', 'Position', [100 60 1000 650]);
subplot(2, 1, 1);
stem(0:nF, bF, 'filled', 'MarkerSize', 2); grid on; xlim([0 nF]);
xline(DF, 'r--', 'centre');
title(sprintf('FIR impulse response h[n] (%d taps)', nF + 1)); xlabel('Sample n'); ylabel('h[n]');
subplot(2, 1, 2);
plot(0:nF, cumsum(bF), 'b', 'LineWidth', 1); grid on; xlim([0 nF]);
title('FIR step response'); xlabel('Sample n'); ylabel('Amplitude');
saveJpg(fig, figDir, 'fig05_FIR_time_response');

%% PART 7: METHOD 2 - IIR FILTER DESIGN AND ANALYSIS (BUTTERWORTH)
% Butterworth high-pass and low-pass in cascade, each with the lowest order
% that meets its own edge. A single band-pass Butterworth was tested and
% rejected: it forces the high order of the narrow 35 - 45 Hz transition onto
% the 1 Hz edge, so its impulse response lasts much longer.
fprintf('\n============ PART 7: IIR DESIGN (BUTTERWORTH) ============\n');
[NH, WnH] = buttord(Fpass1/nyq, Fstop1/nyq, Apass, Astop);   % high-pass
[NL, WnL] = buttord(Fpass2/nyq, Fstop2/nyq, Apass, Astop);   % low-pass
[zH, pH, kH] = butter(NH, WnH, 'high');
[zL, pL, kL] = butter(NL, WnL, 'low');
zI = [zH; zL];
pI = [pH; pL];
kI = kH * kL;
orderI = NH + NL;
sosI = zp2sos(zI, pI, kI);                   % second-order sections (analysis)
[bI, aI] = zp2tf(zI, pI, kI);                % direct form b, a (used with filter)

HI  = freqz(sosI, nPts, fs);
mI  = measureResp(HI, fH, edges);
stI = settling(sosI);
if ~specMet(mI, Apass, Astop)
    error('SEDS:iir', 'IIR filter does not meet the specification.');
end

[NA, WnA] = buttord([Fpass1 Fpass2]/nyq, [Fstop1 Fstop2]/nyq, Apass, Astop);
[zA, pA, kA] = butter(NA, WnA, 'bandpass');
stA = settling(zp2sos(zA, pA, kA));
fprintf('Single band-pass Butterworth: order %d | settling (99.9%% energy) %d samples\n', 2*NA, stA.n999);
fprintf('HP + LP cascade (selected)   : order %d (%d + %d) | settling (99.9%% energy) %d samples\n', ...
    orderI, NH, NL, stI.n999);
fprintf('Measured: ripple %.3f dB | stopband 1 %.2f dB | stopband 2 %.2f dB | overshoot %.3f dB\n', ...
    mI.ripple, mI.atten1, mI.atten2, mI.overshoot);
fprintf('Stable (all poles inside unit circle): %d | largest pole radius %.6f\n', ...
    all(abs(pI) < 1), max(abs(pI)));
fprintf('Impulse response below 1%% of peak after sample %d\n', stI.n1pct);

% Exact-edge check. A Butterworth response falls steadily into each
% stopband, so its worst stopband point is the edge frequency itself.
% H(z) = k * prod(z - zeros) / prod(z - poles), evaluated at z = e^(jw).
zEdge    = exp(1j*2*pi*[Fstop1 Fstop2]/fs);  % stopband edges on the unit circle
attEdgeI = -20*log10(abs(kI * prod(zEdge - zI, 1) ./ prod(zEdge - pI, 1)));
mI.atten1w = min(mI.atten1, attEdgeI(1));    % worst case, lower stopband
mI.atten2w = min(mI.atten2, attEdgeI(2));    % worst case, upper stopband
fprintf('Exact stopband edges: %.4f dB at %g Hz | %.4f dB at %g Hz\n', ...
    attEdgeI(1), Fstop1, attEdgeI(2), Fstop2);
fprintf('Worst-case stopband : %.4f dB | %.4f dB -> %s\n', mI.atten1w, mI.atten2w, ...
    stopVerdict(mI.atten1w, mI.atten2w, Astop));

pbMask = (fH >= Fpass1) & (fH <= Fpass2);
HItf = freqz(bI, aI, nPts, fs);
fprintf('Direct form check: pole radius from roots(a) %.6f | max passband difference vs SOS %.3f dB\n', ...
    max(abs(roots(aI))), max(abs(20*log10(abs(HItf(pbMask))+eps) - 20*log10(abs(HI(pbMask))+eps))));

ws = warning('off', 'all');
gdI = grpdelay(sosI, nPts, fs);
warning(ws);
for fq = [1 2 5 10 20 35]
    fprintf('  IIR group delay at %4.1f Hz: %6.1f samples\n', fq, interp1(fg, gdI, fq));
end
fprintf('IIR passband group delay: min %.1f | max %.1f samples\n', min(gdI(pbMask)), max(gdI(pbMask)));

fig = figure('Name', 'IIR frequency response', 'Position', [60 60 1100 750]);
subplot(2, 2, 1);
plot(fH, 20*log10(abs(HI)+eps), 'b'); grid on; xlim([0 nyq]); ylim([-80 5]);
plotMask(edges, Apass, Astop, nyq, false);
title(sprintf('IIR magnitude response (Butterworth, order %d)', orderI));
xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
subplot(2, 2, 2);
plot(fH, 20*log10(abs(HI)+eps), 'b'); grid on; xlim([0 5]); ylim([-40 5]);
plotMask(edges, Apass, Astop, nyq, false);
title('Magnitude: zoom on low edge (0 - 5 Hz)');
xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
subplot(2, 2, 3);
plot(fH, unwrap(angle(HI)), 'b'); grid on; xlim([0 50]);
title('Phase response (unwrapped)'); xlabel('Frequency (Hz)'); ylabel('Phase (rad)');
subplot(2, 2, 4);
plot(fg, gdI, 'b'); grid on; xlim([0 50]);
title('Group delay (not constant: nonlinear phase)'); xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
saveJpg(fig, figDir, 'fig06_IIR_frequency_response');

nShow = max(stI.n999, 400);
hI = impz(sosI, nShow);
fig = figure('Name', 'IIR time response', 'Position', [100 60 1000 650]);
subplot(2, 1, 1);
plot(0:nShow-1, hI, 'b'); grid on; xlim([0 nShow-1]);
xline(stI.n999, 'r--', '99.9% energy');
title('IIR impulse response h[n]'); xlabel('Sample n'); ylabel('h[n]');
subplot(2, 1, 2);
plot(0:nShow-1, cumsum(hI), 'b', 'LineWidth', 1); grid on; xlim([0 nShow-1]);
title('IIR step response'); xlabel('Sample n'); ylabel('Amplitude');
saveJpg(fig, figDir, 'fig07_IIR_time_response');

fig = figure('Name', 'IIR pole-zero', 'Position', [150 60 1000 480]);
subplot(1, 2, 1); zplane(zI, pI); grid on; title('IIR pole-zero plot');
subplot(1, 2, 2); zplane(zI, pI); grid on; axis([0.85 1.02 -0.12 0.12]);
title('Zoom near z = 1 (low-frequency poles)');
saveJpg(fig, figDir, 'fig08_IIR_pole_zero');

fig = figure('Name', 'FIR vs IIR filters', 'Position', [60 60 1100 750]);
subplot(2, 2, 1);
plot(fH, 20*log10(abs(HF)+eps), 'Color', cFIR); hold on;
plot(fH, 20*log10(abs(HI)+eps), 'Color', cIIR); hold off; grid on; xlim([0 nyq]); ylim([-80 5]);
title('Magnitude response'); xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
legend('FIR (Kaiser)', 'IIR (Butterworth)', 'Location', 'northeast');
subplot(2, 2, 2);
plot(fH, 20*log10(abs(HF)+eps), 'Color', cFIR); hold on;
plot(fH, 20*log10(abs(HI)+eps), 'Color', cIIR); hold off; grid on; xlim([0 5]); ylim([-40 5]);
title('Magnitude: zoom 0 - 5 Hz'); xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
subplot(2, 2, [3 4]);
plot(fg, gdF, 'Color', cFIR); hold on;
plot(fg, gdI, 'Color', cIIR); hold off; grid on; xlim([0 50]); ylim([0 220]);
title('Group delay: FIR constant (linear phase), IIR frequency-dependent');
xlabel('Frequency (Hz)'); ylabel('Delay (samples)'); legend('FIR', 'IIR', 'Location', 'east');
saveJpg(fig, figDir, 'fig09_FIR_vs_IIR_filter_responses');

%% PART 8: FILTERING OF THE SAME NOISY INPUT WITH BOTH FILTERS (TEST SPLIT)
% The mean of each noisy segment is removed first. The band-pass filters
% block DC anyway, but a DC offset acts like a step at n = 0 and causes a
% large startup transient. Only the noisy input is used here.
fprintf('\n============ PART 8: FILTERING (causal filter, test split) ============\n');
X0 = X - mean(X, 1);                         % same input for both methods
YrawF = filter(bF, 1, X0);                   % Method 1: FIR
YrawI = filter(bI, aI, X0);                  % Method 2: IIR (direct form)

Ysos = X0;                                   % check: cascade of 2nd-order sections
for s = 1:size(sosI, 1)
    Ysos = filter(sosI(s, 1:3), sosI(s, 4:6), Ysos);
end
fprintf('IIR direct form vs SOS cascade: max difference %.3e mV\n', max(abs(YrawI - Ysos), [], 'all'));
clear Ysos

%% PART 9: DELAY REMOVAL AND ALIGNMENT
% Rule for both filters: use the shift that gives the lowest mean RMSE
% against the clean ECG. For the FIR this equals the theoretical delay.
fprintf('\n============ PART 9: DELAY REMOVAL AND ALIGNMENT ============\n');
YF = nan(Nseg, numSeg);
YF(1:Nseg-DF, :) = YrawF(DF+1:Nseg, :);      % FIR output shifted by DF
winFIR = (nF - DF + 1) : (Nseg - DF);        % aligned samples with full filter overlap

% Shift selection uses the validation split only. The validation split was
% cleared after Part 4, so its two filtered outputs are rebuilt here with the
% same filters. The best shift is found against the validation clean ECG and
% then applied to the test split unchanged.
[Xv, Tv] = loadSplit(dataFile, 'XValid', 'TValid');
Xv0    = Xv - mean(Xv, 1);
YrawFv = filter(bF, 1, Xv0);                 % FIR, validation
YrawIv = filter(bI, aI, Xv0);                % IIR, validation

% FIR shift search on validation (confirms the theoretical delay DF)
shiftsF = DF-10 : DF+10;
evalWin = (winFIR(1) + 10) : (winFIR(end) - 10);
rmseShiftF = zeros(size(shiftsF));
for i = 1:numel(shiftsF)
    [~, r] = snrRmse(YrawFv(evalWin + shiftsF(i), :), Tv(evalWin, :));
    rmseShiftF(i) = mean(r);
end
[~, iMinF] = min(rmseShiftF);

% IIR shift search on validation (freezes DI, applied to test unchanged)
shiftsI = 0:60;
rmseShiftI = zeros(size(shiftsI));
for i = 1:numel(shiftsI)
    [~, r] = snrRmse(YrawIv(winFIR + shiftsI(i), :), Tv(winFIR, :));
    rmseShiftI(i) = mean(r);
end
[~, iMinI] = min(rmseShiftI);
DI = shiftsI(iMinI);
clear Xv Tv Xv0 YrawFv YrawIv                % validation data no longer needed

% Apply the frozen shifts to the test split (FIR uses the theoretical DF)
YI = nan(Nseg, numSeg);
YI(1:Nseg-DI, :) = YrawI(DI+1:Nseg, :);      % IIR output shifted by DI
rawValid = (nF + 1) : Nseg;
[~, rNoF]  = snrRmse(YrawF(rawValid, :), T(rawValid, :));
[~, rYesF] = snrRmse(YF(winFIR, :), T(winFIR, :));
fprintf('FIR: theoretical delay %d | best shift on XValid %d samples\n', DF, shiftsF(iMinF));
fprintf('FIR: mean RMSE without delay removal %.4f mV | with delay removal %.4f mV (test)\n', ...
    mean(rNoF), mean(rYesF));
fprintf('IIR: best shift on XValid %d samples (val RMSE %.4f mV) | no shift val RMSE %.4f mV\n', ...
    DI, rmseShiftI(iMinI), rmseShiftI(1));

% Common evaluation window: no FIR edge effects and IIR fully settled
settleI = stI.n1pct - DI;
win = max(winFIR(1), settleI + 1) : min(winFIR(end), Nseg - DI);
nW  = numel(win);
fprintf('IIR settled at aligned sample %d\n', settleI);
fprintf('Common evaluation window: samples %d to %d (%d samples = %.2f s)\n', ...
    win(1), win(end), nW, nW/fs);

idx = showIdx(min(2, numLev));
fig = figure('Name', 'Delay and alignment', 'Position', [40 40 1200 750]);
subplot(2, 2, 1);
plot(t, T(:, idx) - mean(T(win, idx)), 'b', 'LineWidth', 1); hold on;
plot(t, YrawF(:, idx), 'Color', [0.85 0.4 0]);
plot(t, YF(:, idx), 'Color', cFIR); hold off; grid on; xlim([0 t(end)]);
title(sprintf('FIR | segment %d: raw output is %.2f s late', idx, DF/fs));
xlabel('Time (s)'); ylabel('Amplitude (mV)');
legend('Clean', 'FIR raw', sprintf('FIR shifted %d', DF), 'Location', 'best');
subplot(2, 2, 2);
plot(shiftsF, rmseShiftF, 'b-o', 'MarkerSize', 4); grid on;
xline(DF, 'r--', sprintf('theory: %d', DF));
title('FIR: mean RMSE vs applied shift'); xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');
subplot(2, 2, 3);
plot(t, T(:, idx) - mean(T(win, idx)), 'b', 'LineWidth', 1); hold on;
plot(t, YrawI(:, idx), 'Color', [0.85 0.4 0]);
plot(t, YI(:, idx), 'Color', cIIR); hold off; grid on; xlim([0 t(end)]);
title(sprintf('IIR | segment %d: raw output vs shifted output', idx));
xlabel('Time (s)'); ylabel('Amplitude (mV)');
legend('Clean', 'IIR raw', sprintf('IIR shifted %d', DI), 'Location', 'best');
subplot(2, 2, 4);
plot(shiftsI, rmseShiftI, 'b-o', 'MarkerSize', 4); grid on;
xline(DI, 'k--', sprintf('best: %d', DI));
title('IIR: mean RMSE vs applied shift'); xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');
saveJpg(fig, figDir, 'fig10_delay_and_alignment');

Tw  = T - mean(T(win, :), 1);
rmsFt = sqrt(mean(((YF - mean(YF(win, :), 1)) - Tw).^2, 2));
rmsIt = sqrt(mean(((YI - mean(YI(win, :), 1)) - Tw).^2, 2));
clear Tw
fig = figure('Name', 'Error vs time', 'Position', [150 40 1000 420]);
plot(t, rmsFt, 'Color', cFIR, 'LineWidth', 1); hold on;
plot(t, rmsIt, 'Color', cIIR, 'LineWidth', 1); hold off; grid on; xlim([0 t(end)]);
xline(t(win(1)), 'k--', 'window start'); xline(t(win(end)), 'k--', 'window end');
title('RMS error vs time, averaged over all segments (transient check)');
xlabel('Time (s)'); ylabel('RMS error (mV)'); legend('FIR', 'IIR', 'Location', 'best');
saveJpg(fig, figDir, 'fig11_error_vs_time');

%% PART 10: SNR AND RMSE EVALUATION
% On the common window, after removing each signal's mean over the window:
%   SNR  = 10*log10( sum(t^2) / sum((y - t)^2) )     (dB)
%   RMSE = sqrt( mean((y - t)^2) )                   (mV)
% The input SNR and RMSE use the noisy signal x in place of y.
fprintf('\n============ PART 10: SNR AND RMSE EVALUATION ============\n');
[snrIn, rmseIn] = snrRmse(X(win, :),  T(win, :));
[snrF,  rmseF ] = snrRmse(YF(win, :), T(win, :));
[snrI,  rmseI ] = snrRmse(YI(win, :), T(win, :));
fprintf('Metrics computed for %d segments on the common window.\n', numSeg);

%% PART 11: COMPARATIVE TABLES
fprintf('\n============ PART 11: COMPARATIVE TABLES ============\n');
nRow = numLev + 1;
Level = strings(nRow, 1);
[SNR_in, SNR_FIR, SNR_IIR, Gain_FIR, Gain_IIR, RMSE_in, RMSE_FIR, RMSE_IIR, FIR_better_pct] ...
    = deal(zeros(nRow, 1));
for r = 1:nRow
    if r <= numLev
        sel = (levelIdx == r);
        Level(r) = sprintf('%g dB', snrLevels(r));
    else
        sel = true(1, numSeg);
        Level(r) = "All";
    end
    SNR_in(r)  = mean(snrIn(sel));
    SNR_FIR(r) = mean(snrF(sel));
    SNR_IIR(r) = mean(snrI(sel));
    Gain_FIR(r) = SNR_FIR(r) - SNR_in(r);
    Gain_IIR(r) = SNR_IIR(r) - SNR_in(r);
    RMSE_in(r)  = mean(rmseIn(sel));
    RMSE_FIR(r) = mean(rmseF(sel));
    RMSE_IIR(r) = mean(rmseI(sel));
    FIR_better_pct(r) = 100 * mean(snrF(sel) > snrI(sel));
end
perfTable = table(Level, round(SNR_in, 2), round(SNR_FIR, 2), round(SNR_IIR, 2), ...
    round(Gain_FIR, 2), round(Gain_IIR, 2), round(RMSE_in, 4), round(RMSE_FIR, 4), ...
    round(RMSE_IIR, 4), round(FIR_better_pct, 1), 'VariableNames', ...
    {'Level', 'SNR_in_dB', 'SNR_FIR_dB', 'SNR_IIR_dB', 'Gain_FIR_dB', 'Gain_IIR_dB', ...
     'RMSE_in_mV', 'RMSE_FIR_mV', 'RMSE_IIR_mV', 'FIR_better_pct'});
fprintf('Performance table (common window: samples %d to %d)\n', win(1), win(end));
disp(perfTable);

c6F = cutoffs(fH, HF, -6);
c6I = cutoffs(fH, HI, -6);
Filter            = ["FIR"; "IIR"];
Method            = ["Kaiser window"; "Butterworth HP + LP"];
Order             = [nF; orderI];
Mults_per_sample  = [numel(bF); numel(bI) + numel(aI) - 1];
Shift_samples     = [DF; DI];
Shift_s           = round(Shift_samples / fs, 3);
Linear_phase      = ["yes"; "no"];
GD_passband_min   = round([min(gdF(pbMask)); min(gdI(pbMask))], 1);
GD_passband_max   = round([max(gdF(pbMask)); max(gdI(pbMask))], 1);
Cutoff6dB_low_Hz  = round([c6F(1); c6I(1)], 2);
Cutoff6dB_high_Hz = round([c6F(2); c6I(2)], 2);
Ripple_dB         = round([mF.ripple; mI.ripple], 3);
Atten1_dB         = round([mF.atten1w; mI.atten1w], 2);   % worst of grid and exact edge
Atten2_dB         = round([mF.atten2w; mI.atten2w], 2);   % worst of grid and exact edge
Valid_samples     = [Nseg - nF; Nseg - stI.n1pct];
filtTable = table(Filter, Method, Order, Mults_per_sample, Shift_samples, Shift_s, ...
    Linear_phase, GD_passband_min, GD_passband_max, Cutoff6dB_low_Hz, Cutoff6dB_high_Hz, ...
    Ripple_dB, Atten1_dB, Atten2_dB, Valid_samples);
fprintf('Filter characteristics table\n');
disp(filtTable);

% Error power per band: where does each filter leave its error?
Tcw = T(win, :) - mean(T(win, :), 1);
[fp, PeN, PeNall] = levelPsd(X(win, :)  - mean(X(win, :), 1)  - Tcw, nfft, fs, levelIdx, numLev);
[~,  PeF, PeFall] = levelPsd(YF(win, :) - mean(YF(win, :), 1) - Tcw, nfft, fs, levelIdx, numLev);
[~,  PeI, PeIall] = levelPsd(YI(win, :) - mean(YI(win, :), 1) - Tcw, nfft, fs, levelIdx, numLev);
dfp = fp(2) - fp(1);
eBand = [0 1 5 15 40 150];
nB = numel(eBand) - 1;
Band = strings(nB, 1);
[Err_input, Err_FIR, Err_IIR, IIR_over_FIR_dB] = deal(zeros(nB, 1));
for b = 1:nB
    sel = (fp >= eBand(b)) & (fp < eBand(b+1));
    Band(b) = sprintf('%g - %g Hz', eBand(b), eBand(b+1));
    Err_input(b) = sum(PeNall(sel)) * dfp;
    Err_FIR(b)   = sum(PeFall(sel)) * dfp;
    Err_IIR(b)   = sum(PeIall(sel)) * dfp;
    IIR_over_FIR_dB(b) = 10*log10(Err_IIR(b) / Err_FIR(b));
end
bandTable = table(Band, round(Err_input, 5), round(Err_FIR, 5), round(Err_IIR, 5), ...
    round(IIR_over_FIR_dB, 2), 'VariableNames', ...
    {'Band', 'Err_input_mV2', 'Err_FIR_mV2', 'Err_IIR_mV2', 'IIR_over_FIR_dB'});
fprintf('Mean error power per band (all segments)\n');
disp(bandTable);

writetable(perfTable, fullfile(resDir, 'comparison_table.csv'));
writetable(filtTable, fullfile(resDir, 'filter_table.csv'));
writetable(bandTable, fullfile(resDir, 'band_error_table.csv'));
xlsFile = fullfile(resDir, 'SEDS_comparison_tables.xlsx');
if isfile(xlsFile), delete(xlsFile); end
writetable(perfTable, xlsFile, 'Sheet', 'Performance', 'UseExcel', false);
writetable(filtTable, xlsFile, 'Sheet', 'Filters', 'UseExcel', false);
writetable(bandTable, xlsFile, 'Sheet', 'Band error', 'UseExcel', false);

%% PART 12: FINAL OUTPUT FIGURES (TIME AND FREQUENCY DOMAIN)
fprintf('\n============ PART 12: FINAL OUTPUT FIGURES ============\n');
tw = t(win);
fig = figure('Name', 'Output Y: time domain', 'Position', [60 40 1100 260*numLev]);
for k = 1:numLev
    idx = showIdx(k);
    subplot(numLev, 1, k);
    plot(tw, X(win, idx)  - mean(X(win, idx)),  'Color', cGray); hold on;
    plot(tw, T(win, idx)  - mean(T(win, idx)),  'b', 'LineWidth', 1.2);
    plot(tw, YF(win, idx) - mean(YF(win, idx)), 'Color', cFIR, 'LineWidth', 1);
    plot(tw, YI(win, idx) - mean(YI(win, idx)), 'Color', cIIR, 'LineWidth', 1);
    hold off; grid on; xlim([tw(1) tw(end)]);
    title(sprintf('Segment %d | input SNR %g dB | SNR out: FIR %.2f dB, IIR %.2f dB', ...
        idx, snrLevels(k), snrF(idx), snrI(idx)));
    ylabel('Amplitude (mV)');
    if k == 1, legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'best'); end
end
xlabel('Time (s)  (common window)');
saveJpg(fig, figDir, 'fig12_output_Y_time_domain');

[~, PcL] = levelPsd(Tcw, nfft, fs, levelIdx, numLev);
[~, PxL] = levelPsd(X(win, :)  - mean(X(win, :), 1),  nfft, fs, levelIdx, numLev);
[~, PFL] = levelPsd(YF(win, :) - mean(YF(win, :), 1), nfft, fs, levelIdx, numLev);
[~, PIL] = levelPsd(YI(win, :) - mean(YI(win, :), 1), nfft, fs, levelIdx, numLev);
dB = @(P) 10*log10(P + eps);
fig = figure('Name', 'Output Y: frequency domain', 'Position', [60 40 1100 260*numLev]);
for k = 1:numLev
    subplot(numLev, 2, 2*k-1);
    plot(fp, dB(PxL(:, k)), 'Color', cGray); hold on;
    plot(fp, dB(PcL(:, k)), 'b', 'LineWidth', 1.2);
    plot(fp, dB(PFL(:, k)), 'Color', cFIR);
    plot(fp, dB(PIL(:, k)), 'Color', cIIR); hold off; grid on; xlim([0 60]);
    title(sprintf('Output PSD | input SNR %g dB', snrLevels(k))); ylabel('PSD (dB, mV^2/Hz)');
    if k == 1, legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'northeast'); end
    if k == numLev, xlabel('Frequency (Hz)'); end
    subplot(numLev, 2, 2*k);
    plot(fp, dB(PeN(:, k)), 'Color', cGray); hold on;
    plot(fp, dB(PeF(:, k)), 'Color', cFIR);
    plot(fp, dB(PeI(:, k)), 'Color', cIIR); hold off; grid on; xlim([0 60]);
    title(sprintf('Error PSD (output - clean) | input SNR %g dB', snrLevels(k)));
    if k == 1, legend('Before filtering', 'FIR error', 'IIR error', 'Location', 'northeast'); end
    if k == numLev, xlabel('Frequency (Hz)'); end
end
saveJpg(fig, figDir, 'fig13_output_Y_frequency_domain');

cats = reordercats(categorical(Level(1:numLev)), cellstr(Level(1:numLev)));
fig = figure('Name', 'Performance', 'Position', [100 100 1100 420]);
subplot(1, 2, 1);
bh = bar(cats, [Gain_FIR(1:numLev) Gain_IIR(1:numLev)]); grid on;
bh(1).FaceColor = cFIR; bh(2).FaceColor = cIIR;
yline(0, 'k');
title('Mean SNR gain'); xlabel('Input SNR level'); ylabel('Gain (dB)');
legend('FIR', 'IIR', 'Location', 'best');
subplot(1, 2, 2);
bh = bar(cats, [RMSE_in(1:numLev) RMSE_FIR(1:numLev) RMSE_IIR(1:numLev)]); grid on;
bh(1).FaceColor = cGray; bh(2).FaceColor = cFIR; bh(3).FaceColor = cIIR;
title('Mean RMSE'); xlabel('Input SNR level'); ylabel('RMSE (mV)');
legend('Noisy input', 'FIR', 'IIR', 'Location', 'best');
saveJpg(fig, figDir, 'fig14_performance_comparison');

%% PART 13: CONCLUSION AND SAVED RESULTS
fprintf('\n============ PART 13: CONCLUSION (from the measured results) ============\n');
a = nRow;                                    % "All" row
fprintf('Mean SNR gain : FIR %+.2f dB | IIR %+.2f dB\n', Gain_FIR(a), Gain_IIR(a));
fprintf('Mean RMSE     : input %.4f | FIR %.4f | IIR %.4f mV\n', RMSE_in(a), RMSE_FIR(a), RMSE_IIR(a));
fprintf('FIR output SNR higher than IIR in %.1f%% of segments\n', FIR_better_pct(a));
if Gain_FIR(a) > Gain_IIR(a) && RMSE_FIR(a) < RMSE_IIR(a)
    bestFilter = 'FIR';
elseif Gain_IIR(a) > Gain_FIR(a) && RMSE_IIR(a) < RMSE_FIR(a)
    bestFilter = 'IIR';
else
    bestFilter = 'mixed (SNR and RMSE disagree)';
end
fprintf('Better filter for noise suppression with signal preservation: %s\n', bestFilter);
fprintf('Cost per output sample: FIR %d | IIR %d multiplications\n', Mults_per_sample(1), Mults_per_sample(2));
fprintf('Delay: FIR %.3f s | IIR %.3f s\n', Shift_s(1), Shift_s(2));
fprintf('Stopband (worst of grid and exact edge): FIR %s | IIR %s\n', ...
    stopVerdict(mF.atten1w, mF.atten2w, Astop), stopVerdict(mI.atten1w, mI.atten2w, Astop));
fprintf('Data use: design on XValid, evaluation on XTest\n');

spec = struct('fs', fs, 'Fstop1', Fstop1, 'Fpass1', Fpass1, 'Fpass2', Fpass2, ...
    'Fstop2', Fstop2, 'Apass', Apass, 'Astop', Astop);
save(fullfile(resDir, 'SEDS_results.mat'), 'spec', 'bF', 'nF', 'DF', 'mF', ...
    'sosI', 'bI', 'aI', 'zI', 'pI', 'kI', 'orderI', 'DI', 'mI', 'stI', 'win', ...
    'snrLevels', 'levelIdx', 'snrIn', 'snrF', 'snrI', 'rmseIn', 'rmseF', 'rmseI', ...
    'perfTable', 'filtTable', 'bandTable', 'f', 'Pt', 'Pn', 'gainIdeal', 'fLgrid', 'fHgrid', ...
    'snrLevelsA', 'fLsel', 'fHsel', 'attEdgeF', 'attEdgeI');

figList = dir(fullfile(figDir, '*.jpg'));
fprintf('\nSaved %d JPG figures to:\n  %s\n', numel(figList), figDir);
fprintf('Saved tables, results and log to:\n  %s\n', resDir);
fprintf('SEDS run finished: %s\n', char(datetime('now')));
diary off;

%% ========================= LOCAL FUNCTIONS ==============================
function [X, T, noise, snrLabel, snrLevels, levelIdx] = loadSplit(dataFile, xName, tName)
% Loads one split (one 1024-sample segment per column) and measures the
% input SNR of every segment. The file has no SNR labels.
    S = load(dataFile, xName, tName);
    X = cell2mat(S.(xName)');
    T = cell2mat(S.(tName)');
    noise = X - T;                           % added noise
    snrLabel = 10*log10(sum(T.^2, 1) ./ sum(noise.^2, 1));
    [snrLevels, ~, levelIdx] = unique(round(snrLabel, 2));
    snrLevels = snrLevels(:).';
    snrLevels(snrLevels == 0) = 0;           % show 0 dB, not -0 dB
    levelIdx  = levelIdx(:).';
end

function checkSplit(T, noise, snrLevels, levelIdx)
% Prints the SNR levels and checks the structure: equal blocks per level,
% same clean ECG at every level, noise a scaled copy of the first level.
    numSeg  = size(T, 2);
    numLev  = numel(snrLevels);
    nUnique = numSeg / numLev;
    fprintf('Input SNR levels measured from the data:\n');
    for k = 1:numLev
        fprintf('  %6.2f dB : %d segments\n', snrLevels(k), sum(levelIdx == k));
    end
    if mod(numSeg, numLev) ~= 0 || ~isequal(levelIdx, repelem(1:numLev, nUnique))
        error('SEDS:structure', 'Unexpected split structure.');
    end
    base = 1:nUnique;
    maxDiffT = 0;
    maxNoiseErr = 0;
    for k = 2:numLev
        idxK = (k-1)*nUnique + base;
        maxDiffT = max(maxDiffT, max(abs(T(:, idxK) - T(:, base)), [], 'all'));
        gainK = 10^(-(snrLevels(k) - snrLevels(1)) / 20);
        maxNoiseErr = max(maxNoiseErr, max(abs(noise(:, idxK) - gainK*noise(:, base)), [], 'all'));
    end
    fprintf('Levels stored in blocks of %d segments (same ECG at each level)\n', nUnique);
    fprintf('Max difference of clean ECG between levels : %.3e mV\n', maxDiffT);
    fprintf('Max error of "noise is a scaled copy"      : %.3e mV\n', maxNoiseErr);
end

function s = stopVerdict(a1, a2, Astop)
% Compares the worst stopband attenuation with the requirement.
% The 1e-6 dB tolerance only absorbs floating-point rounding.
    margin = min(a1, a2) - Astop;
    if margin > 1e-6
        s = sprintf('meets %g dB, margin %.4f dB', Astop, margin);
    elseif margin >= -1e-6
        s = sprintf('meets %g dB exactly (zero margin)', Astop);
    else
        s = sprintf('BELOW %g dB by %.4f dB', Astop, -margin);
    end
end

function [snrDb, rmse] = snrRmse(Y, T)
% SNR (dB) and RMSE (mV) per column, after removing each column's mean.
    Tc  = T - mean(T, 1);
    Yc  = Y - mean(Y, 1);
    err = Yc - Tc;
    snrDb = 10*log10(sum(Tc.^2, 1) ./ sum(err.^2, 1));
    rmse  = sqrt(mean(err.^2, 1));
end

function m = measureResp(H, f, edges)
% Passband ripple, stopband attenuation and the highest gain outside the
% passband relative to the passband peak (catches transition-band peaks).
    magdB = 20*log10(abs(H) + eps);
    pb = (f >= edges(2)) & (f <= edges(3));
    m.ripple    = max(magdB(pb)) - min(magdB(pb));
    m.atten1    = -max(magdB(f <= edges(1)));
    m.atten2    = -max(magdB(f >= edges(4)));
    m.overshoot = max(magdB(~pb)) - max(magdB(pb));
end

function ok = specMet(m, Apass, Astop)
% True if a measured response meets the common specification.
    ok = m.ripple <= Apass && m.atten1 >= Astop && m.atten2 >= Astop && m.overshoot <= 0.01;
end

function s = settling(sos)
% Impulse response length: 99.9% of energy, and last sample above 1% of peak.
    h = impz(sos, 6000);
    e = cumsum(h.^2) / sum(h.^2);
    s.n999  = find(e >= 0.999, 1);
    s.n1pct = find(abs(h) > 0.01*max(abs(h)), 1, 'last');
end

function c = cutoffs(f, H, level)
% Lowest and highest frequency where the magnitude is at or above 'level' dB.
    above = find(20*log10(abs(H) + eps) >= level);
    c = [f(above(1)) f(above(end))];
end

function [fp, Plev, Pall] = levelPsd(Z, nfft, fs, levelIdx, numLev)
% Average PSD (Hamming window) per SNR level and over all segments.
    [P, fp] = periodogram(Z, hamming(size(Z, 1)), nfft, fs);
    Plev = zeros(numel(fp), numLev);
    for k = 1:numLev
        Plev(:, k) = mean(P(:, levelIdx == k), 2);
    end
    Pall = mean(P, 2);
end

function plotMask(edges, Apass, Astop, fmax, centred)
% Spec limits (red dashed). centred = true: ripple band +-Apass/2 (FIR);
% false: 0 to -Apass (Butterworth, maximum gain 0 dB).
    hold on;
    plot([0 edges(1)], [-Astop -Astop], 'r--');
    plot([edges(4) fmax], [-Astop -Astop], 'r--');
    if centred
        plot(edges(2:3), [Apass/2 Apass/2], 'r--');
        plot(edges(2:3), [-Apass/2 -Apass/2], 'r--');
    else
        plot(edges(2:3), [0 0], 'r--');
        plot(edges(2:3), [-Apass -Apass], 'r--');
    end
    hold off;
end

function saveJpg(fig, figDir, name)
% Saves a figure as a JPG file (200 dpi) and reports it.
    file = fullfile(figDir, [name '.jpg']);
    exportgraphics(fig, file, 'Resolution', 200);
    fprintf('  Figure saved: %s.jpg\n', name);
end