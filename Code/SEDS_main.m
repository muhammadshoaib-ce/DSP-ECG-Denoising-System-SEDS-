%% SIMPLE ECG DENOISING SYSTEM (SEDS)
%  DSP (EEN-325) CEP, Fall 2026, Bahria University Islamabad
%  FIR : band-pass, Blackman window, order 250
%  IIR : band-pass, Elliptic high-pass (order 1) + low-pass (order 2)
%  Data: PhysioNet MIT-BIH ECG denoising dataset, XTest split of ECG.mat
%  Requires MATLAB R2020a or newer and the Signal Processing Toolbox.

clc; clear; close all;

%% ==============================
%  SETUP
%% ==============================
codeDir = fileparts(mfilename('fullpath'));
if isempty(codeDir)
    codeDir = pwd;
end
projectDir = fileparts(codeDir);
dataFile   = fullfile(projectDir, 'Dataset', 'PhysioNet_MITBIH', 'ECG.mat');
figDir     = fullfile(projectDir, 'Results', 'Figures');
tableDir   = fullfile(projectDir, 'Results', 'Performance');

if ~isfile(dataFile)
    error('ECG.mat not found at:\n  %s', dataFile);
end
if ~isfolder(figDir),   mkdir(figDir);   end
if ~isfolder(tableDir), mkdir(tableDir); end

%% ==============================
%  PARAMETERS
%% ==============================
fs = 300;                                   % sampling frequency (Hz)
fL = 1.5;                                   % high-pass cutoff (Hz), both filters
fH = 40;                                    % low-pass cutoff (Hz), both filters

firOrder   = 250;                           % even, so the delay is firOrder/2
iirHpOrder = 1;
iirLpOrder = 2;
iirOrder   = iirHpOrder + iirLpOrder;
iirRipple  = 0.45;                          % passband ripple per section (dB)
iirAtten   = 21;                            % stopband attenuation per section (dB)

refEdges    = [fL/2, 1.5*fL, fH-5, fH+5];   % edges for ripple / attenuation measurement (Hz)
mainsFreq   = 50;
nfft        = 4096;
nGd         = 4096;
maxIirShift = 60;
fLgrid = [0.3 0.5 0.67 0.8 1.0 1.2 1.5 2.0 2.5];
fHgrid = [20 25 30 35 40 45 50 60];

askSegments    = true;                      % popup to choose the plotted segments
defaultSegment = 1;                         % default: first segment of each SNR level

cNoisy = [0.7 0.7 0.7];
cFIR   = [1 0 0];
cIIR   = [0 0.6 0];

%% ==============================
%  DATASET LOADING
%% ==============================
S = load(dataFile, 'XTest', 'TTest');
X = cell2mat(S.XTest(:).');                 % noisy segments, one per column
T = cell2mat(S.TTest(:).');                 % clean references
clear S

[nSamp, nSeg] = size(X);
t = (0:nSamp-1).' / fs;

snrMeasured = 10*log10(sum(T.^2, 1) ./ sum((X - T).^2, 1));
[levels, ~, idx] = unique(round(snrMeasured, 2));
levels = levels(:).';
idx    = idx(:).';
nLev   = numel(levels);

fprintf('\n=== DATASET ===\n');
fprintf('Segments: %d | length %d samples (%.2f s) at %d Hz\n', nSeg, nSamp, nSamp/fs, fs);
fprintf('Input SNR levels: %s dB\n', strjoin(compose('%g', levels), ', '));

%% ==============================
%  PLOT SEGMENT SELECTION
%% ==============================
% Used for plotting only; all metrics use every segment
levelMembers = arrayfun(@(k) find(idx == k), 1:nLev, 'UniformOutput', false);
show = cellfun(@(m) m(defaultSegment), levelMembers);

if askSegments
    picked = selectSegments(levels, levelMembers, show);   % slider dialog (end of file)
    for k = 1:nLev
        if ismember(picked(k), levelMembers{k})
            show(k) = picked(k);
        else
            warning('SEDS:segment', 'Invalid entry %d for %g dB, using segment %d.', ...
                picked(k), levels(k), show(k));
        end
    end
end

segLabel = @(k) sprintf('segment %d', show(k));
fprintf('Plotted segments: %s\n', strjoin(arrayfun(@(k) sprintf('%g dB: %d', levels(k), ...
    show(k)), 1:nLev, 'UniformOutput', false), ' | '));

%% ==============================
%  UTILITIES
%% ==============================
centred   = @(Z) Z - mean(Z, 1);
rmseOf    = @(Y, R) sqrt(mean((centred(Y) - centred(R)).^2, 1));
snrOf     = @(Y, R) 10*log10(sum(centred(R).^2, 1) ./ sum((centred(Y) - centred(R)).^2, 1));
levelMean = @(v) [arrayfun(@(k) mean(v(idx == k)), 1:nLev), mean(v)].';
levelPsd  = @(Z) cell2mat(arrayfun(@(k) mean(periodogram(centred(Z(:, idx == k)), ...
                 hamming(size(Z, 1)), nfft, fs), 2), 1:nLev, 'UniformOutput', false));
advance   = @(Y, D) [Y(D+1:end, :); nan(D, size(Y, 2))];
toDb      = @(P) 10*log10(P + eps);
saveFig   = @(fig, name) exportgraphics(fig, fullfile(figDir, [name '.jpg']), 'Resolution', 200);
markCuts  = @() [xline(fL, 'r--'), xline(fH, 'r--'), yline(-3, 'k:')];

f    = (0:nfft/2).' * fs / nfft;            % PSD frequency grid
fvec = unique([linspace(0, fs/2, 2^14), refEdges]).';

%% ==============================
%  TIME-DOMAIN ANALYSIS
%% ==============================
fig = figure('Name', 'Time-domain analysis', 'Position', [40 40 1200 250*nLev]);
ax  = gobjects(nLev, 1);
for k = 1:nLev
    i = show(k);
    ax(k) = subplot(nLev, 2, 2*k-1);
    plot(t, X(:, i), 'Color', cNoisy); hold on;
    plot(t, T(:, i), 'b', 'LineWidth', 1); hold off;
    grid on; xlim([0 t(end)]); ylabel('Amplitude (mV)');
    title(sprintf('Noisy vs clean | %g dB | %s', levels(k), segLabel(k)));
    if k == 1, legend('Noisy x[n]', 'Clean t[n]', 'Location', 'eastoutside'); end

    subplot(nLev, 2, 2*k);
    plot(t, X(:, i) - T(:, i), 'Color', [0.8 0 0]);
    grid on; xlim([0 t(end)]); ylabel('Amplitude (mV)');
    title(sprintf('Added noise x[n] - t[n] | %g dB', levels(k)));
end
xlabel(ax(end), 'Time (s)'); xlabel('Time (s)');
sgtitle('Noisy ECG analysis (XTest)');
drawnow;
for k = 2:nLev
    ax(k).Position(3) = ax(1).Position(3);
end
saveFig(fig, 'fig01_time_domain_analysis');

%% ==============================
%  FREQUENCY-DOMAIN ANALYSIS
%% ==============================
Pclean   = mean(periodogram(centred(T), hamming(nSamp), nfft, fs), 2);
Pnoise   = levelPsd(X - T);
cumClean = cumsum(Pclean) / sum(Pclean);
cumNoise = cumsum(Pnoise(:, 1)) / sum(Pnoise(:, 1));

fprintf('\n=== SIGNAL ANALYSIS ===\n');
bandEdges = [0 1 5 15 40 150];
fprintf('%-10s %9s %9s %16s\n', 'Band (Hz)', 'Clean %', 'Noise %', 'SNR @ worst (dB)');
for b = 1:numel(bandEdges) - 1
    inBand = f >= bandEdges(b) & f < bandEdges(b+1);
    pClean = sum(Pclean(inBand));
    pNoise = sum(Pnoise(inBand, 1));
    fprintf('%-10s %9.2f %9.2f %16.2f\n', sprintf('%g - %g', bandEdges(b:b+1)), ...
        100*pClean/sum(Pclean), 100*pNoise/sum(Pnoise(:, 1)), 10*log10(pClean/pNoise));
end
fprintf('99.9%% of the clean ECG power lies below %.1f Hz\n', f(find(cumClean >= 0.999, 1)));

[~, iMains] = min(abs(f - mainsFreq));
nearMains   = abs(f - mainsFreq) >= 2 & abs(f - mainsFreq) <= 6;
PnoiseAvg   = mean(Pnoise, 2);
mainsClean  = 10*log10(Pclean(iMains) / median(Pclean(nearMains)));
mainsNoise  = 10*log10(PnoiseAvg(iMains) / median(PnoiseAvg(nearMains)));
fprintf('%d Hz line: %+.1f dB in the CLEAN reference, %+.1f dB in the noise (no notch used)\n', ...
    mainsFreq, mainsClean, mainsNoise);

fig = figure('Name', 'Frequency-domain analysis', 'Position', [60 40 1200 800]);
subplot(2, 2, 1);
plot(f, toDb(Pclean), 'b', 'LineWidth', 1.5); hold on;
plot(f, toDb(Pnoise)); hold off;
grid on; xlim([0 fs/2]);
title('Average PSD: clean ECG and added noise');
xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');
legend([{'Clean'}, compose('Noise @ %g dB', levels)], 'Location', 'northeast');

subplot(2, 2, 2);
plot(f, toDb(Pclean), 'b', 'LineWidth', 1.5); hold on;
plot(f, toDb(Pnoise)); hold off;
grid on; xlim([0 fH+5]);
title(sprintf('Average PSD: zoom 0 to %g Hz', fH+5));
xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');

subplot(2, 2, 3);
plot(f, 10*log10(Pclean ./ Pnoise)); hold on;
yline(0, 'k--', 'LineWidth', 1.2); xline(fL, 'k:', 'f_L'); xline(fH, 'k:', 'f_H'); hold off;
grid on; xlim([0 fH+5]);
title('Clean PSD over noise PSD (above 0 dB the ECG is stronger)');
xlabel('Frequency (Hz)'); ylabel('Ratio (dB)');
lgd = legend(compose('%g dB', levels), 'Location', 'southoutside', 'Orientation', 'horizontal');
lgd.Title.String = 'Input SNR';

subplot(2, 2, 4);
plot(f, 100*cumClean, 'b', 'LineWidth', 1.5); hold on;
plot(f, 100*cumNoise, 'r', 'LineWidth', 1.5);
xline(fL, 'k:', 'f_L'); xline(fH, 'k:', 'f_H'); hold off;
grid on; xlim([0 fH+5]); ylim([0 100]);
title('Cumulative power');
xlabel('Frequency (Hz)'); ylabel('Cumulative power (%)');
legend('Clean', 'Noise', 'Location', 'southeast');
saveFig(fig, 'fig02_frequency_domain_analysis');

%% ==============================
%  CUTOFF FREQUENCY ANALYSIS
%% ==============================
% Ideal (brick-wall) band-pass gain: error = clean power outside + noise power inside the band
snrIdealIn = 10*log10(sum(Pclean) ./ sum(Pnoise, 1));
idealGain  = zeros(numel(fLgrid), numel(fHgrid), nLev);
for i = 1:numel(fLgrid)
    for j = 1:numel(fHgrid)
        inBand = f >= fLgrid(i) & f <= fHgrid(j);
        errPow = sum(Pclean(~inBand)) + sum(Pnoise(inBand, :), 1);
        idealGain(i, j, :) = 10*log10(sum(Pclean) ./ errPow) - snrIdealIn;
    end
end
meanIdeal = mean(idealGain, 3);
iSel = find(fLgrid == fL);
jSel = find(fHgrid == fH);

safePairs = all(idealGain > 0, 3) & (fHgrid + 5 < mainsFreq);
score = meanIdeal;
score(~safePairs) = -Inf;
[~, kBest] = max(score(:));
[iBest, jBest] = ind2sub(size(score), kBest);

fprintf('\n=== CUTOFF ANALYSIS ===\n');
fprintf('Best ideal pair (gain > 0 at every level): f_L = %g Hz, f_H = %g Hz (%.2f dB)\n', ...
    fLgrid(iBest), fHgrid(jBest), meanIdeal(iBest, jBest));
fprintf('Selected pair: f_L = %g Hz, f_H = %g Hz (ideal %.2f dB, per level%s)\n', ...
    fL, fH, meanIdeal(iSel, jSel), sprintf(' %+.2f', idealGain(iSel, jSel, :)));
fprintf('Selected by the measured gain of the real filters (tune_fir.m, tune_iir.m).\n');

gainVsFL = squeeze(idealGain(:, jSel, :));
gainVsFH = squeeze(idealGain(iSel, :, :));
fig = figure('Name', 'Cutoff analysis', 'Position', [80 80 1200 450]);
subplot(1, 2, 1);
plot(fLgrid, gainVsFL, '-o', 'LineWidth', 1.2); hold on;
plot(fLgrid, mean(gainVsFL, 2), 'k--o', 'LineWidth', 1.5);
yline(0, 'k-');
plot(fL, meanIdeal(iSel, jSel), 'ks', 'MarkerSize', 14, 'LineWidth', 1.5); hold off;
grid on;
title(sprintf('Ideal SNR gain against f_L (f_H = %g Hz)', fH));
xlabel('High-pass cutoff f_L (Hz)'); ylabel('Ideal SNR gain (dB)');
legend([compose('Level %g dB', levels), {'Mean', 'Zero gain', 'Selected'}], 'Location', 'northwest');

subplot(1, 2, 2);
plot(fHgrid, gainVsFH, '-o', 'LineWidth', 1.2); hold on;
plot(fHgrid, mean(gainVsFH, 2), 'k--o', 'LineWidth', 1.5);
plot(fH, meanIdeal(iSel, jSel), 'ks', 'MarkerSize', 14, 'LineWidth', 1.5);
xline(mainsFreq - 5, 'r--', 'mains guard'); hold off;
grid on;
title(sprintf('Ideal SNR gain against f_H (f_L = %g Hz)', fL));
xlabel('Low-pass cutoff f_H (Hz)'); ylabel('Ideal SNR gain (dB)');
saveFig(fig, 'fig03_cutoff_selection');

%% ==============================
%  FIR FILTER DESIGN
%% ==============================
bF = fir1(firOrder, [fL fH]/(fs/2), 'bandpass', blackman(firOrder+1), 'noscale');
DF = firOrder / 2;

HF = freqz(bF, 1, fvec, fs);
ws = warning('off', 'all');                 % grpdelay warns at zeros on the unit circle
[gdF, fgd] = grpdelay(bF, 1, nGd, fs);
warning(ws);

%% ==============================
%  IIR FILTER DESIGN
%% ==============================
[zHp, pHp, kHp] = ellip(iirHpOrder, iirRipple, iirAtten, fL/(fs/2), 'high');
[zLp, pLp, kLp] = ellip(iirLpOrder, iirRipple, iirAtten, fH/(fs/2), 'low');
zI   = [zHp; zLp];
pI   = [pHp; pLp];
sosI = zp2sos(zI, pI, kHp*kLp);
[bI, aI] = sos2tf(sosI);

HI = freqz(bI, aI, fvec, fs);
ws = warning('off', 'all');
gdI = grpdelay(bI, aI, nGd, fs);
warning(ws);

hI    = sosfilt(sosI, [1; zeros(5999, 1)]);
n999  = find(cumsum(hI.^2) / sum(hI.^2) >= 0.999, 1);
n1pct = find(abs(hI) > 0.01*max(abs(hI)), 1, 'last');
if any(abs(pI) >= 1)
    error('The IIR filter is not stable.');
end

%% ==============================
%  FILTER CHARACTERISTICS
%% ==============================
magDb     = 20*log10(abs([HF HI]) + eps);
inPass    = fvec >= refEdges(2) & fvec <= refEdges(3);
ripple    = max(magDb(inPass, :)) - min(magDb(inPass, :));
attenLow  = -max(magDb(fvec <= refEdges(1), :));
attenHigh = -max(magDb(fvec >= refEdges(4), :));
band3dB   = zeros(2, 2);
for k = 1:2
    in3dB = find(magDb(:, k) >= max(magDb(:, k)) - 3);
    band3dB(k, :) = fvec(in3dB([1 end])).';
end
gdPass   = gdI(fgd >= refEdges(2) & fgd <= refEdges(3));
gdIrange = [min(gdPass) max(gdPass)];

fprintf('\n=== FIR FILTER (Blackman window) ===\n');
fprintf('Order %d (%d taps) | -3 dB band %.2f to %.2f Hz\n', firOrder, firOrder+1, band3dB(1, :));
fprintf('Ripple %.3f dB | attenuation %.2f / %.2f dB\n', ripple(1), attenLow(1), attenHigh(1));
fprintf('Linear phase %d | delay %d samples (%.3f s)\n', max(abs(bF - fliplr(bF))) < 1e-12, DF, DF/fs);

fprintf('\n=== IIR FILTER (Elliptic HP + LP) ===\n');
fprintf('Order %d (HP %d + LP %d), %d second-order sections\n', ...
    iirOrder, iirHpOrder, iirLpOrder, size(sosI, 1));
fprintf('-3 dB band %.2f to %.2f Hz\n', band3dB(2, :));
fprintf('Ripple %.3f dB | attenuation %.2f / %.2f dB\n', ripple(2), attenLow(2), attenHigh(2));
fprintf('Stable (largest pole radius %.6f) | transient below 1%% after %d samples\n', ...
    max(abs(pI)), n1pct);
fprintf('Passband group delay %.1f to %.1f samples (not linear phase)\n', gdIrange);

%% ==============================
%  FILTER RESPONSE FIGURES
%% ==============================
filters = struct( ...
    'tag',    {'FIR', 'IIR'}, ...
    'method', {'Blackman window', 'Elliptic'}, ...
    'order',  {firOrder, iirOrder}, ...
    'H',      {HF, HI}, ...
    'gd',     {gdF, gdI}, ...
    'file',   {'fig04_FIR_frequency_response', 'fig06_IIR_frequency_response'});

for k = 1:2
    F = filters(k);
    fig = figure('Name', F.file, 'Position', [60 60 1100 750]);
    subplot(2, 2, 1);
    plot(fvec, 20*log10(abs(F.H) + eps), 'b'); hold on; markCuts(); hold off;
    grid on; xlim([0 fs/2]); ylim([-80 5]);
    title(sprintf('%s magnitude response (%s, order %d)', F.tag, F.method, F.order));
    xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

    subplot(2, 2, 2);
    plot(fvec, 20*log10(abs(F.H) + eps), 'b'); hold on; markCuts(); hold off;
    grid on; xlim([0 5]); ylim([-40 5]);
    title('Magnitude: zoom on the low edge (0 to 5 Hz)');
    xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

    subplot(2, 2, 3);
    plot(fvec, unwrap(angle(F.H)), 'b');
    grid on; xlim([0 50]);
    title('Phase response (unwrapped)');
    xlabel('Frequency (Hz)'); ylabel('Phase (rad)');

    subplot(2, 2, 4);
    plot(fgd, F.gd, 'b'); grid on;
    if k == 1
        xlim([0 fs/2]); ylim([DF-10 DF+10]);
        yline(DF, 'r--', sprintf('%d samples', DF));
        title('Group delay: constant, so the phase is linear');
    else
        xlim([0 50]);
        title('Group delay: not constant, so the phase is not linear');
    end
    xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
    saveFig(fig, F.file);
end

fig = figure('Name', 'FIR time response', 'Position', [100 60 1000 650]);
subplot(2, 1, 1);
stem(0:firOrder, bF, 'filled', 'MarkerSize', 2); grid on; xlim([0 firOrder]);
xline(DF, 'r--', 'centre');
title(sprintf('FIR impulse response h[n] (%d taps, symmetric)', firOrder+1));
xlabel('Sample n'); ylabel('h[n]');
subplot(2, 1, 2);
plot(0:firOrder, cumsum(bF), 'b', 'LineWidth', 1); grid on; xlim([0 firOrder]);
title('FIR step response');
xlabel('Sample n'); ylabel('Amplitude');
saveFig(fig, 'fig05_FIR_time_response');

nShow = max(n999, 400);
fig = figure('Name', 'IIR time response', 'Position', [100 60 1000 650]);
subplot(2, 1, 1);
plot(0:nShow-1, hI(1:nShow), 'b'); grid on; xlim([0 nShow-1]);
xline(n999, 'r--', '99.9% of the energy');
title('IIR impulse response h[n]');
xlabel('Sample n'); ylabel('h[n]');
subplot(2, 1, 2);
plot(0:nShow-1, cumsum(hI(1:nShow)), 'b', 'LineWidth', 1); grid on; xlim([0 nShow-1]);
title('IIR step response');
xlabel('Sample n'); ylabel('Amplitude');
saveFig(fig, 'fig07_IIR_time_response');

fig = figure('Name', 'IIR pole-zero', 'Position', [150 60 1000 480]);
subplot(1, 2, 1);
zplane(zI, pI); grid on;
title(sprintf('IIR pole-zero plot (order %d, largest pole radius %.4f)', iirOrder, max(abs(pI))));
subplot(1, 2, 2);
zplane(zI, pI); grid on; axis([0.85 1.02 -0.12 0.12]);
title('Zoom near z = 1: the high-pass pole and zero');
saveFig(fig, 'fig08_IIR_pole_zero');

fig = figure('Name', 'FIR vs IIR', 'Position', [60 60 1100 750]);
for k = 1:2
    subplot(2, 2, k);
    plot(fvec, magDb(:, 1), 'Color', cFIR); hold on;
    plot(fvec, magDb(:, 2), 'Color', cIIR); markCuts(); hold off;
    grid on;
    xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
end
subplot(2, 2, 1); xlim([0 fs/2]); ylim([-80 5]);
title(sprintf('Magnitude response: same cutoffs (%g and %g Hz) for both', fL, fH));
legend('FIR (Blackman)', 'IIR (Elliptic)', 'Location', 'northeast');
subplot(2, 2, 2); xlim([0 5]); ylim([-40 5]);
title('Magnitude: zoom 0 to 5 Hz');
subplot(2, 2, [3 4]);
plot(fgd, gdF, 'Color', cFIR); hold on;
plot(fgd, gdI, 'Color', cIIR); hold off;
grid on; xlim([0 50]);
title('Group delay: constant for the FIR, frequency dependent for the IIR');
xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
legend('FIR', 'IIR', 'Location', 'east');
saveFig(fig, 'fig09_FIR_vs_IIR_comparison');

%% ==============================
%  DENOISING
%% ==============================
% Both filters process the same mean-removed noisy input
YrawF = filter(bF, 1, centred(X));
YrawI = sosfilt(sosI, centred(X));
TrawF = filter(bF, 1, centred(T));          % filtered clean ECG, for the distortion measure
TrawI = sosfilt(sosI, centred(T));

%% ==============================
%  DELAY ALIGNMENT
%% ==============================
shiftRmse = @(Yraw, w, shifts) arrayfun(@(s) mean(rmseOf(Yraw(w + s, :), T(w, :))), shifts);

winFir     = (firOrder - DF + 1):(nSamp - DF);
shiftsF    = DF-10:DF+10;
rmseShiftF = shiftRmse(YrawF, winFir(1)+10:winFir(end)-10, shiftsF);
[~, k]     = min(rmseShiftF);
shiftCheckF = shiftsF(k);

shiftsI    = 0:maxIirShift;
winShiftI  = max(winFir(1), n1pct+1):min(winFir(end), nSamp - maxIirShift);
rmseShiftI = shiftRmse(YrawI, winShiftI, shiftsI);
[~, k]     = min(rmseShiftI);
DI         = shiftsI(k);

win = max(winFir(1), n1pct - DI + 1):min(winFir(end), nSamp - DI);

YF = advance(YrawF, DF);   TF = advance(TrawF, DF);
YI = advance(YrawI, DI);   TI = advance(TrawI, DI);

fprintf('\n=== ALIGNMENT ===\n');
fprintf('FIR shift: %d samples (order/2), lowest-RMSE shift %d\n', DF, shiftCheckF);
fprintf('IIR shift: %d samples (lowest-RMSE search)\n', DI);
fprintf('Evaluation window: samples %d to %d (%d samples, %.2f s), same for both\n', ...
    win(1), win(end), numel(win), numel(win)/fs);

Tw = T - mean(T(win, :), 1);
rmsTimeF = sqrt(mean((YF - mean(YF(win, :), 1) - Tw).^2, 2));
rmsTimeI = sqrt(mean((YI - mean(YI(win, :), 1) - Tw).^2, 2));
i1 = show(1);

fig = figure('Name', 'Delay removal and alignment', 'Position', [40 40 1200 900]);
subplot(3, 2, 1);
plot(t, Tw(:, i1), 'b', 'LineWidth', 1); hold on;
plot(t, YrawF(:, i1), 'Color', [0.85 0.4 0]);
plot(t, YF(:, i1), 'Color', cFIR); hold off;
grid on; xlim([0 t(end)]);
title(sprintf('FIR | %g dB, %s: raw output %.3f s late', levels(1), segLabel(1), DF/fs));
xlabel('Time (s)'); ylabel('Amplitude (mV)');
legend('Clean', 'FIR raw', sprintf('FIR shifted by %d', DF), 'Location', 'best');

subplot(3, 2, 2);
plot(shiftsF, rmseShiftF, 'b-o', 'MarkerSize', 4); grid on;
xline(DF, 'r--', sprintf('design value %d', DF));
title('FIR: mean RMSE against the applied shift');
xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');

subplot(3, 2, 3);
plot(t, Tw(:, i1), 'b', 'LineWidth', 1); hold on;
plot(t, YrawI(:, i1), 'Color', [0.85 0.4 0]);
plot(t, YI(:, i1), 'Color', cIIR); hold off;
grid on; xlim([0 t(end)]);
title(sprintf('IIR | %g dB, %s: raw and shifted output', levels(1), segLabel(1)));
xlabel('Time (s)'); ylabel('Amplitude (mV)');
legend('Clean', 'IIR raw', sprintf('IIR shifted by %d', DI), 'Location', 'best');

subplot(3, 2, 4);
plot(shiftsI, rmseShiftI, 'b-o', 'MarkerSize', 4); grid on;
xline(DI, 'k--', sprintf('chosen %d', DI));
title('IIR: mean RMSE against the applied shift');
xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');

subplot(3, 2, [5 6]);
plot(t, rmsTimeF, 'Color', cFIR, 'LineWidth', 1); hold on;
plot(t, rmsTimeI, 'Color', cIIR, 'LineWidth', 1);
xline(t(win(1)), 'k--', 'window start'); xline(t(win(end)), 'k--', 'window end'); hold off;
grid on; xlim([0 t(end)]);
title('RMS error against time, averaged over all segments (transient check)');
xlabel('Time (s)'); ylabel('RMS error (mV)');
legend('FIR', 'IIR', 'Location', 'best');
saveFig(fig, 'fig10_delay_and_alignment');

%% ==============================
%  PERFORMANCE EVALUATION
%% ==============================
snrIn  = snrOf(X(win, :),  T(win, :));    rmseIn = rmseOf(X(win, :),  T(win, :));
snrF   = snrOf(YF(win, :), T(win, :));    rmseF  = rmseOf(YF(win, :), T(win, :));
snrI   = snrOf(YI(win, :), T(win, :));    rmseI  = rmseOf(YI(win, :), T(win, :));
distF  = rmseOf(TF(win, :), T(win, :));   distI  = rmseOf(TI(win, :), T(win, :));
noiseF = rmseOf(YF(win, :), TF(win, :));  noiseI = rmseOf(YI(win, :), TI(win, :));

Level = [compose("%g dB", levels).'; "All"];
perfTable = table(Level, ...
    round(levelMean(snrIn), 2), round(levelMean(snrF), 2), round(levelMean(snrI), 2), ...
    round(levelMean(snrF - snrIn), 2), round(levelMean(snrI - snrIn), 2), ...
    round(levelMean(rmseIn), 4), round(levelMean(rmseF), 4), round(levelMean(rmseI), 4), ...
    round(levelMean(100*(snrF > snrI)), 1), ...
    round(levelMean(distF), 4), round(levelMean(distI), 4), ...
    round(levelMean(noiseF), 4), round(levelMean(noiseI), 4), ...
    'VariableNames', {'Level', 'SNR_in_dB', 'SNR_FIR_dB', 'SNR_IIR_dB', 'Gain_FIR_dB', ...
    'Gain_IIR_dB', 'RMSE_in_mV', 'RMSE_FIR_mV', 'RMSE_IIR_mV', 'FIR_better_pct', ...
    'Dist_FIR_mV', 'Dist_IIR_mV', 'Noise_FIR_mV', 'Noise_IIR_mV'});

filterTable = table(["FIR"; "IIR"], ["Blackman window"; "Elliptic HP + LP"], ...
    [firOrder; iirOrder], [fL; fL], [fH; fH], ...
    round(band3dB(:, 1), 2), round(band3dB(:, 2), 1), ...
    [firOrder + 1; 5*size(sosI, 1)], [DF; DI], ["yes"; "no"], ...
    round([DF; gdIrange(1)], 1), round([DF; gdIrange(2)], 1), ...
    round(ripple.', 3), round(attenLow.', 2), round(attenHigh.', 2), ...
    'VariableNames', {'Filter', 'Method', 'Order', 'fL_Hz', 'fH_Hz', 'f3dB_low_Hz', ...
    'f3dB_high_Hz', 'Mults_per_sample', 'Shift_samples', 'Linear_phase', ...
    'GD_pass_min', 'GD_pass_max', 'Ripple_dB', 'Atten_low_dB', 'Atten_high_dB'});

fprintf('\n=== RESULTS (XTest, %d segments) ===\n', nSeg);
disp(perfTable(:, 1:10));
disp(perfTable(:, [1 11:14]));
disp(filterTable);

writetable(perfTable,   fullfile(tableDir, 'comparison_table.csv'));
writetable(filterTable, fullfile(tableDir, 'filter_characteristics.csv'));

%% ==============================
%  OUTPUT FIGURES
%% ==============================
tw = t(win);
signalColors = {[0.4 0.4 0.4], [0 0 1], cFIR, cIIR};
for k = 1:nLev
    i = show(k);
    segment = centred([X(win, i), T(win, i), YF(win, i), YI(win, i)]);
    yRange  = [min(segment(:)) max(segment(:))] + [-0.1 0.1];
    labels  = {sprintf('Noisy input | SNR %.2f dB, RMSE %.4f mV', snrIn(i), rmseIn(i)), ...
               'Clean reference', ...
               sprintf('FIR output | SNR %.2f dB, RMSE %.4f mV', snrF(i), rmseF(i)), ...
               sprintf('IIR output | SNR %.2f dB, RMSE %.4f mV', snrI(i), rmseI(i))};

    fig = figure('Name', sprintf('Output Y: %g dB', levels(k)), 'Position', [60 40 1150 900]);
    for s = 1:4
        subplot(4, 1, s);
        plot(tw, segment(:, s), 'Color', signalColors{s}, 'LineWidth', 1);
        grid on; xlim([tw(1) tw(end)]); ylim(yRange);
        title(labels{s}); ylabel('Amplitude (mV)');
    end
    xlabel('Time (s)  (common evaluation window)');
    sgtitle(sprintf('Input SNR %g dB | %s', levels(k), segLabel(k)));
    saveFig(fig, sprintf('fig%02d_output_Y_time_SNR_%gdB', 10 + k, levels(k)));
end

fig = figure('Name', 'Output Y: time domain', 'Position', [60 40 1150 270*nLev]);
ax  = gobjects(nLev, 1);
for k = 1:nLev
    i = show(k);
    ax(k) = subplot(nLev, 1, k);
    plot(tw, centred(X(win, i)),  'Color', cNoisy); hold on;
    plot(tw, centred(T(win, i)),  'b', 'LineWidth', 1.2);
    plot(tw, centred(YF(win, i)), 'Color', cFIR, 'LineWidth', 1);
    plot(tw, centred(YI(win, i)), 'Color', cIIR, 'LineWidth', 1); hold off;
    grid on; xlim([tw(1) tw(end)]); ylabel('Amplitude (mV)');
    title(sprintf('%g dB | %s | output SNR: FIR %.2f dB, IIR %.2f dB', ...
        levels(k), segLabel(k), snrF(i), snrI(i)));
    if k == 1, legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'eastoutside'); end
end
xlabel('Time (s)  (common evaluation window)');
sgtitle('Output Y in the time domain (XTest)');
drawnow;
for k = 2:nLev
    ax(k).Position(3) = ax(1).Position(3);
end
saveFig(fig, 'fig14_output_Y_time_domain');

PoutNoisy = levelPsd(X(win, :));
PoutClean = levelPsd(T(win, :));
PoutFir   = levelPsd(YF(win, :));
PoutIir   = levelPsd(YI(win, :));
PerrNoisy = levelPsd(X(win, :)  - T(win, :));
PerrFir   = levelPsd(YF(win, :) - T(win, :));
PerrIir   = levelPsd(YI(win, :) - T(win, :));

fig = figure('Name', 'Output Y: frequency domain', 'Position', [60 40 1150 270*nLev]);
for k = 1:nLev
    subplot(nLev, 2, 2*k-1);
    plot(f, toDb(PoutNoisy(:, k)), 'Color', cNoisy); hold on;
    plot(f, toDb(PoutClean(:, k)), 'b', 'LineWidth', 1.2);
    plot(f, toDb(PoutFir(:, k)), 'Color', cFIR);
    plot(f, toDb(PoutIir(:, k)), 'Color', cIIR); hold off;
    grid on; xlim([0 60]); ylabel('PSD (dB, mV^2/Hz)');
    title(sprintf('Output PSD | input SNR %g dB', levels(k)));
    if k == 1, legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'northeast'); end
    if k == nLev, xlabel('Frequency (Hz)'); end

    subplot(nLev, 2, 2*k);
    plot(f, toDb(PerrNoisy(:, k)), 'Color', cNoisy); hold on;
    plot(f, toDb(PerrFir(:, k)), 'Color', cFIR);
    plot(f, toDb(PerrIir(:, k)), 'Color', cIIR); hold off;
    grid on; xlim([0 60]); ylabel('PSD (dB, mV^2/Hz)');
    title(sprintf('Error PSD (output - clean) | input SNR %g dB', levels(k)));
    if k == 1, legend('Before filtering', 'FIR error', 'IIR error', 'Location', 'northeast'); end
    if k == nLev, xlabel('Frequency (Hz)'); end
end
saveFig(fig, 'fig15_output_Y_frequency_domain');

levelCats = categorical(Level(1:nLev), Level(1:nLev));
fig = figure('Name', 'Performance comparison', 'Position', [100 100 1100 420]);
subplot(1, 2, 1);
bh = bar(levelCats, [perfTable.Gain_FIR_dB(1:nLev) perfTable.Gain_IIR_dB(1:nLev)]);
bh(1).FaceColor = cFIR; bh(2).FaceColor = cIIR;
grid on; yline(0, 'k');
title('Mean SNR gain (output SNR minus input SNR)');
xlabel('Input SNR level'); ylabel('Gain (dB)');
legend('FIR', 'IIR', 'Location', 'best');
subplot(1, 2, 2);
bh = bar(levelCats, [perfTable.RMSE_in_mV(1:nLev) perfTable.RMSE_FIR_mV(1:nLev) ...
    perfTable.RMSE_IIR_mV(1:nLev)]);
bh(1).FaceColor = cNoisy; bh(2).FaceColor = cFIR; bh(3).FaceColor = cIIR;
grid on;
title('Mean RMSE against the clean reference');
xlabel('Input SNR level'); ylabel('RMSE (mV)');
legend('Noisy input', 'FIR', 'IIR', 'Location', 'best');
saveFig(fig, 'fig16_performance_comparison');

%% ==============================
%  CONCLUSION
%% ==============================
R = perfTable(end, :);
fprintf('\n=== CONCLUSION (XTest, all segments) ===\n');
fprintf('Mean SNR gain : FIR %+.2f dB | IIR %+.2f dB\n', R.Gain_FIR_dB, R.Gain_IIR_dB);
fprintf('Mean RMSE     : input %.4f | FIR %.4f | IIR %.4f mV\n', R.RMSE_in_mV, R.RMSE_FIR_mV, R.RMSE_IIR_mV);
fprintf('FIR output SNR higher than IIR in %.1f%% of segments\n', R.FIR_better_pct);
fprintf('Distortion    : FIR %.4f | IIR %.4f mV\n', R.Dist_FIR_mV, R.Dist_IIR_mV);
fprintf('Residual noise: FIR %.4f | IIR %.4f mV\n', R.Noise_FIR_mV, R.Noise_IIR_mV);

if R.Gain_FIR_dB > R.Gain_IIR_dB && R.RMSE_FIR_mV < R.RMSE_IIR_mV
    winner = 'FIR';
elseif R.Gain_IIR_dB > R.Gain_FIR_dB && R.RMSE_IIR_mV < R.RMSE_FIR_mV
    winner = 'IIR';
else
    winner = 'mixed (SNR and RMSE disagree)';
end
fprintf('Better on both metrics: %s\n', winner);
fprintf('Cost per sample: FIR %d mults | IIR %d mults\n', firOrder + 1, 5*size(sosI, 1));
fprintf('Figures: %s\nTables : %s\n', figDir, tableDir);

%% ==============================
%  LOCAL FUNCTION: SEGMENT SELECTION DIALOG
%% ==============================
function show = selectSegments(levels, members, show)
% One slider and one number box per SNR level. Moving the slider changes
% the number; typing a number moves the slider. Press OK to continue.
% Closing the window keeps the default segments.
nLev = numel(levels);
fig  = uifigure('Name', 'Select ECG segments to plot', ...
    'Position', [300 300 540 70 + 80*nLev]);
ed = gobjects(nLev, 1);
sl = gobjects(nLev, 1);
for k = 1:nLev
    lo = members{k}(1);
    hi = members{k}(end);
    y  = 60 + 80*(nLev - k);
    uilabel(fig, 'Position', [20 y+45 500 22], 'Text', ...
        sprintf('Segment for %g dB level (%d to %d):', levels(k), lo, hi));
    ed(k) = uieditfield(fig, 'numeric', 'Position', [430 y+12 90 24], ...
        'Limits', [lo hi], 'RoundFractionalValues', 'on', 'Value', show(k));
    sl(k) = uislider(fig, 'Position', [20 y+25 390 3], 'Limits', [lo hi], ...
        'Value', show(k), 'MajorTicks', [lo round((lo + hi)/2) hi]);
    sl(k).ValueChangingFcn = @(~, e) set(ed(k), 'Value', round(e.Value));
    sl(k).ValueChangedFcn  = @(s, ~) snapSlider(s, ed(k));
    ed(k).ValueChangedFcn  = @(e, ~) set(sl(k), 'Value', e.Value);
end
uibutton(fig, 'Position', [430 15 90 28], 'Text', 'OK', ...
    'ButtonPushedFcn', @(~, ~) uiresume(fig));
uiwait(fig);
if isvalid(fig)
    show = round(arrayfun(@(e) e.Value, ed)).';
    delete(fig);
end
end

function snapSlider(s, ed)
% Snap the slider to a whole segment number and update the number box
s.Value  = round(s.Value);
ed.Value = s.Value;
end
