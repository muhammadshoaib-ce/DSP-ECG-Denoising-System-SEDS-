%% SEDS FIR TUNING
%  Searches FIR design choices on XTest and ranks them by mean SNR gain.
%  Grid: high-pass cutoff fL, low-pass cutoff fH, window, filter order.
%  Every candidate is causal, aligned by its exact delay (order/2) and
%  scored on the same evaluation window as SEDS_main.m (samples 196 to 829),
%  so the numbers are directly comparable with the main results.
%  This script only explores. The final design still runs in SEDS_main.m.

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

p = filter_parameters();
[X, T, lev, idx] = load_dataset(dataFile, 'Test');
nLev = numel(lev);
win  = 196:829;                       % evaluation window of SEDS_main.m
X0   = X - mean(X, 1);
snrIn = calculate_metrics(X(win, :), T(win, :));

% Kaiser beta that the common specification asks for (same as design_fir_filter)
devPass = (10^(p.Apass/20) - 1) / (10^(p.Apass/20) + 1);
devStop = 10^(-p.Astop/20);
[~, ~, betaSpec] = kaiserord(p.edges, [0 1 0], [devStop devPass devStop], p.fs);

%% Grid
fLgrid   = [0.5 0.67 0.8 1.0 1.2 1.5];
fHgrid   = [30 35 40 45];
orders   = [250 390];                 % 390 is the longest order that fits the window
winNames = {'Kaiser', 'Rectangular', 'Hamming', 'Hann', 'Blackman'};

nRun = numel(fLgrid) * numel(fHgrid) * numel(orders) * numel(winNames);
fprintf('FIR tuning on XTest: %d candidates, %d segments\n', nRun, size(X, 2));

[cWin, cLev] = deal(strings(nRun, 1));
[cOrd, cFL, cFH, cF3L, cF3H, cGain, cWorst, cRmse] = deal(zeros(nRun, 1));
cMeets = false(nRun, 1);

%% Search
r = 0;
tic;
for w = 1:numel(winNames)
    for n = orders
        wv = window_vector(winNames{w}, n + 1, betaSpec);
        for fL = fLgrid
            for fH = fHgrid
                r = r + 1;
                b = fir1(n, [fL fH] / (p.fs/2), 'bandpass', wv, 'noscale');
                s = score_fir(b, n/2, X0, T, win, snrIn, idx, nLev, p);
                cWin(r) = winNames{w};  cOrd(r) = n;  cFL(r) = fL;  cFH(r) = fH;
                cF3L(r) = s.f3L;  cF3H(r) = s.f3H;
                cGain(r) = s.gain;  cWorst(r) = s.worst;  cRmse(r) = s.rmse;
                cLev(r) = s.levText;  cMeets(r) = s.meets;
            end
        end
    end
    fprintf('  %-12s done (%.0f s)\n', winNames{w}, toc);
end

R = table(cWin, cOrd, cFL, cFH, round(cF3L, 2), round(cF3H, 1), round(cGain, 2), ...
    round(cWorst, 2), cLev, round(cRmse, 4), cMeets, 'VariableNames', ...
    {'Window', 'Order', 'fL_Hz', 'fH_Hz', 'f3dB_low', 'f3dB_high', 'Gain_mean_dB', ...
     'Gain_worst_dB', 'Gain_per_level_dB', 'RMSE_mV', 'Meets_spec'});
R = sortrows(R, 'Gain_mean_dB', 'descend');

%% Baseline: the FIR that SEDS_main.m uses
[bB, nB] = design_fir_filter(p);
sB = score_fir(bB, nB/2, X0, T, win, snrIn, idx, nLev, p);

%% Report
fprintf('\nBaseline (SEDS_main.m): Blackman, order %d, fL = %g Hz, fH = %g Hz\n', nB, p.fL, p.fH);
fprintf('  mean gain %+.2f dB | worst level %+.2f dB | per level %s | RMSE %.4f mV\n', ...
    sB.gain, sB.worst, sB.levText, sB.rmse);

fprintf('\nTop 10 overall (by mean SNR gain):\n');
disp(R(1:min(10, height(R)), :));

fprintf('Top 10 with a positive gain at every level:\n');
Rpos = R(R.Gain_worst_dB > 0, :);
disp(Rpos(1:min(10, height(Rpos)), :));

fprintf('Best per window:\n');
for w = 1:numel(winNames)
    k = find(R.Window == winNames{w}, 1);
    fprintf('  %-12s %+.2f dB  (order %d, fL %g, fH %g)\n', winNames{w}, ...
        R.Gain_mean_dB(k), R.Order(k), R.fL_Hz(k), R.fH_Hz(k));
end
fprintf('\nMeets_spec: ripple <= %g dB and attenuation >= %g dB on the CURRENT\n', p.Apass, p.Astop);
fprintf('common edges %s Hz. False means the candidate changes the specification.\n', mat2str(p.edges));

writetable(R, fullfile(perfDir, 'tuning_FIR.csv'));

%% Figure: gain over fL and fH for the best window and order
best = R(1, :);
G = nan(numel(fLgrid), numel(fHgrid));
for i = 1:numel(fLgrid)
    for j = 1:numel(fHgrid)
        k = R.Window == best.Window & R.Order == best.Order & ...
            R.fL_Hz == fLgrid(i) & R.fH_Hz == fHgrid(j);
        G(i, j) = R.Gain_mean_dB(k);
    end
end
bestPerWin = arrayfun(@(w) max(R.Gain_mean_dB(R.Window == winNames{w})), 1:numel(winNames));

fig = figure('Name', 'FIR tuning', 'Position', [80 80 1150 450]);
subplot(1, 2, 1);
imagesc(G); colormap(parula); colorbar;
set(gca, 'XTick', 1:numel(fHgrid), 'XTickLabel', string(fHgrid), ...
    'YTick', 1:numel(fLgrid), 'YTickLabel', string(fLgrid));
for i = 1:numel(fLgrid)
    for j = 1:numel(fHgrid)
        text(j, i, sprintf('%+.2f', G(i, j)), 'HorizontalAlignment', 'center', ...
            'Color', 'w', 'FontWeight', 'bold');
    end
end
xlabel('Low-pass cutoff f_H (Hz)'); ylabel('High-pass cutoff f_L (Hz)');
title(sprintf('Mean SNR gain (dB), %s window, order %d', best.Window, best.Order));
subplot(1, 2, 2);
bar(categorical(winNames, winNames), bestPerWin, 'FaceColor', p.cFIR); grid on;
yline(sB.gain, 'k--', sprintf('baseline %+.2f dB', sB.gain));
ylabel('Best mean SNR gain (dB)');
title('Best result for each window');
exportgraphics(fig, fullfile(figDir, 'tuning_FIR.jpg'), 'Resolution', 200);
fprintf('Saved tuning_FIR.csv and tuning_FIR.jpg\n');

%% Local functions
function s = score_fir(b, delay, X0, T, win, snrIn, idx, nLev, p)
% Causal filtering (fftfilt gives the same result as filter, faster),
% delay removal, then SNR gain and RMSE on the window
Yraw = fftfilt(b, X0);
Y = nan(size(Yraw));
Y(1:end-delay, :) = Yraw(delay+1:end, :);
[snrOut, rmse] = calculate_metrics(Y(win, :), T(win, :));
g = snrOut - snrIn;
gLev = arrayfun(@(k) mean(g(idx == k)), 1:nLev);
s.gain    = mean(g);
s.worst   = min(gLev);
s.levText = strjoin(compose('%+.2f', gLev), ' / ');
s.rmse    = mean(rmse);
H = freqz(b, 1, p.fvec, p.fs);
m = measure_response(H, p.fvec, p.edges, p.Apass, p.Astop);
s.meets = m.meets;
[s.f3L, s.f3H] = band_3db(H, p.fvec);
end

function [f3L, f3H] = band_3db(H, f)
% Lowest and highest frequency where the gain is within 3 dB of its peak
a = abs(H);
in = find(a >= max(a) / sqrt(2));
f3L = f(in(1));
f3H = f(in(end));
end

function wv = window_vector(name, L, betaSpec)
switch name
    case 'Kaiser',      wv = kaiser(L, betaSpec);
    case 'Rectangular', wv = rectwin(L);
    case 'Hamming',     wv = hamming(L);
    case 'Hann',        wv = hann(L);
    case 'Blackman',    wv = blackman(L);
end
end
