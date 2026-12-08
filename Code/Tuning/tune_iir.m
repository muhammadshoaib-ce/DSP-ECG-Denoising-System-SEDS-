%% SEDS IIR TUNING
%  Searches IIR design choices on XTest and ranks them by mean SNR gain.
%  Grid: family, high-pass order, low-pass order, high-pass and low-pass
%  design frequency. Every candidate is a high-pass + low-pass cascade in
%  second-order sections, filtered causally with sosfilt, aligned by the
%  lowest-RMSE shift and scored on the same evaluation window as
%  SEDS_main.m (samples 196 to 829).
%  fL_Hz / fH_Hz are the frequencies passed to the design function. Their
%  meaning differs by family (3 dB point for Butterworth, passband edge for
%  Chebyshev I and Elliptic, stopband edge for Chebyshev II), so the real
%  3 dB band is reported as well.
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
nLev  = numel(lev);
win   = 196:829;                      % evaluation window of SEDS_main.m
shifts = 0:20;                        % alignment search range (samples)
X0    = X - mean(X, 1);
snrIn = calculate_metrics(X(win, :), T(win, :));

% Per-section ripple and attenuation, as in design_iir_filter
Rp = 0.9 * p.Apass / 2;
Rs = p.Astop + 1;

%% Grid
families = {'Butterworth', 'Chebyshev I', 'Chebyshev II', 'Elliptic'};
hpOrders = 1:4;
lpOrders = [2 4 6];
fLgrid   = [0.5 0.67 0.8 1.0 1.2 1.5 2.0];
fHgrid   = [30 35 40];

nRun = numel(families) * numel(hpOrders) * numel(lpOrders) * numel(fLgrid) * numel(fHgrid);
fprintf('IIR tuning on XTest: %d candidates, %d segments (a few minutes)\n', nRun, size(X, 2));

cFam = strings(nRun, 1);
cLev = strings(nRun, 1);
[cHp, cLp, cFL, cFH, cF3L, cF3H, cShift, cGain, cWorst, cRmse, cGdMax] = deal(zeros(nRun, 1));
[cMeets, cSettled] = deal(false(nRun, 1));

%% Search
r = 0;
tic;
for a = 1:numel(families)
    for nHp = hpOrders
        for nLp = lpOrders
            for fL = fLgrid
                for fH = fHgrid
                    r = r + 1;
                    [zH, pH, kH] = iir_section(families{a}, nHp, fL/(p.fs/2), 'high', Rp, Rs);
                    [zL, pL, kL] = iir_section(families{a}, nLp, fH/(p.fs/2), 'low',  Rp, Rs);
                    sos = zp2sos([zH; zL], [pH; pL], kH * kL);
                    s = score_iir(sos, X0, T, win, shifts, snrIn, idx, nLev, p);
                    cFam(r) = families{a};  cHp(r) = nHp;  cLp(r) = nLp;
                    cFL(r) = fL;  cFH(r) = fH;  cF3L(r) = s.f3L;  cF3H(r) = s.f3H;
                    cShift(r) = s.shift;  cGain(r) = s.gain;  cWorst(r) = s.worst;
                    cLev(r) = s.levText;  cRmse(r) = s.rmse;  cGdMax(r) = s.gdMax;
                    cMeets(r) = s.meets;  cSettled(r) = s.settled;
                end
            end
        end
    end
    fprintf('  %-13s done (%.0f s)\n', families{a}, toc);
end

R = table(cFam, cHp, cLp, cFL, cFH, round(cF3L, 2), round(cF3H, 1), cShift, ...
    round(cGdMax, 1), round(cGain, 2), round(cWorst, 2), cLev, round(cRmse, 4), ...
    cMeets, cSettled, 'VariableNames', ...
    {'Family', 'HP_order', 'LP_order', 'fL_Hz', 'fH_Hz', 'f3dB_low', 'f3dB_high', ...
     'Shift', 'GD_pass_max', 'Gain_mean_dB', 'Gain_worst_dB', 'Gain_per_level_dB', ...
     'RMSE_mV', 'Meets_spec', 'Settled'});
R = sortrows(R, 'Gain_mean_dB', 'descend');

%% Baseline: the IIR that SEDS_main.m uses
sosB = design_iir_filter(p);
sB = score_iir(sosB, X0, T, win, shifts, snrIn, idx, nLev, p);

%% Report
fprintf('\nBaseline (SEDS_main.m): Elliptic HP + LP, shift %d\n', sB.shift);
fprintf('  mean gain %+.2f dB | worst level %+.2f dB | per level %s | RMSE %.4f mV\n', ...
    sB.gain, sB.worst, sB.levText, sB.rmse);

Rok = R(R.Settled, :);
fprintf('\nTop 10 overall (transient settled before the window):\n');
disp(Rok(1:min(10, height(Rok)), :));

fprintf('Top 10 with a positive gain at every level:\n');
Rpos = Rok(Rok.Gain_worst_dB > 0, :);
disp(Rpos(1:min(10, height(Rpos)), :));

fprintf('Top 5 that also meet the current common specification:\n');
Rspec = Rok(Rok.Meets_spec, :);
disp(Rspec(1:min(5, height(Rspec)), :));

fprintf('Best per family:\n');
for a = 1:numel(families)
    k = find(Rok.Family == families{a}, 1);
    fprintf('  %-13s %+.2f dB  (HP %d, LP %d, fL %g, fH %g)\n', families{a}, ...
        Rok.Gain_mean_dB(k), Rok.HP_order(k), Rok.LP_order(k), Rok.fL_Hz(k), Rok.fH_Hz(k));
end
fprintf('\nSettled: the start-up transient falls below 1%% of its peak before sample %d.\n', win(1));
fprintf('Meets_spec: ripple <= %g dB and attenuation >= %g dB on the CURRENT\n', p.Apass, p.Astop);
fprintf('common edges %s Hz. False means the candidate changes the specification.\n', mat2str(p.edges));

writetable(R, fullfile(perfDir, 'tuning_IIR.csv'));

%% Figure: best gain against high-pass order and low-pass order, per family
fig = figure('Name', 'IIR tuning', 'Position', [80 80 1150 450]);
subplot(1, 2, 1); hold on;
for a = 1:numel(families)
    y = arrayfun(@(n) max([-Inf; Rok.Gain_mean_dB(Rok.Family == families{a} & Rok.HP_order == n)]), hpOrders);
    plot(hpOrders, y, '-o', 'LineWidth', 1.5);
end
yline(sB.gain, 'k--', sprintf('baseline %+.2f dB', sB.gain)); hold off; grid on;
xticks(hpOrders);
xlabel('High-pass order'); ylabel('Best mean SNR gain (dB)');
title('Effect of the high-pass order');
legend(families, 'Location', 'best');
subplot(1, 2, 2); hold on;
for a = 1:numel(families)
    y = arrayfun(@(n) max([-Inf; Rok.Gain_mean_dB(Rok.Family == families{a} & Rok.LP_order == n)]), lpOrders);
    plot(lpOrders, y, '-o', 'LineWidth', 1.5);
end
yline(sB.gain, 'k--', sprintf('baseline %+.2f dB', sB.gain)); hold off; grid on;
xticks(lpOrders);
xlabel('Low-pass order'); ylabel('Best mean SNR gain (dB)');
title('Effect of the low-pass order');
exportgraphics(fig, fullfile(figDir, 'tuning_IIR.jpg'), 'Resolution', 200);
fprintf('Saved tuning_IIR.csv and tuning_IIR.jpg\n');

%% Local functions
function s = score_iir(sos, X0, T, win, shifts, snrIn, idx, nLev, p)
% Causal filtering, lowest-RMSE shift, then SNR gain and RMSE on the window
Yraw = sosfilt(sos, X0);
rmseByShift = zeros(size(shifts));
for k = 1:numel(shifts)
    [~, e] = calculate_metrics(Yraw(win + shifts(k), :), T(win, :));
    rmseByShift(k) = mean(e);
end
[~, k] = min(rmseByShift);
s.shift = shifts(k);
[snrOut, rmse] = calculate_metrics(Yraw(win + s.shift, :), T(win, :));
g = snrOut - snrIn;
gLev = arrayfun(@(j) mean(g(idx == j)), 1:nLev);
s.gain    = mean(g);
s.worst   = min(gLev);
s.levText = strjoin(compose('%+.2f', gLev), ' / ');
s.rmse    = mean(rmse);

% Transient must die out before the window starts (same test as SEDS_main.m)
h = sosfilt(sos, [1; zeros(6000 - 1, 1)]);
n1pct = find(abs(h) > 0.01*max(abs(h)), 1, 'last');
s.settled = (n1pct - s.shift) < win(1);

% Response and group delay as products / sums over the sections
H  = ones(numel(p.fvec), 1);
gd = zeros(p.nGdPts, 1);
ws = warning('off', 'all');
for j = 1:size(sos, 1)
    H = H .* freqz(sos(j, 1:3), sos(j, 4:6), p.fvec, p.fs);
    [g, fgd] = grpdelay(sos(j, 1:3), sos(j, 4:6), p.nGdPts, p.fs);
    gd = gd + g;
end
warning(ws);
m = measure_response(H, p.fvec, p.edges, p.Apass, p.Astop);
s.meets = m.meets;
[s.f3L, s.f3H] = band_3db(H, p.fvec);
s.gdMax = max(gd(fgd >= p.Fpass1 & fgd <= p.Fpass2));
end

function [z, q, k] = iir_section(family, n, Wn, type, Rp, Rs)
switch family
    case 'Butterworth',  [z, q, k] = butter(n, Wn, type);
    case 'Chebyshev I',  [z, q, k] = cheby1(n, Rp, Wn, type);
    case 'Chebyshev II', [z, q, k] = cheby2(n, Rs, Wn, type);
    case 'Elliptic',     [z, q, k] = ellip(n, Rp, Rs, Wn, type);
end
end

function [f3L, f3H] = band_3db(H, f)
% Lowest and highest frequency where the gain is within 3 dB of its peak
a = abs(H);
in = find(a >= max(a) / sqrt(2));
f3L = f(in(1));
f3H = f(in(end));
end
