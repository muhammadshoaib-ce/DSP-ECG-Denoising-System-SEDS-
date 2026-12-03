function plot_ecg_results(stage, D)
%PLOT_ECG_RESULTS  Draws one SEDS figure and saves it as D.folder/D.name.jpg.
%   Stages: time_analysis, freq_analysis, cutoff, fir_response, fir_time,
%   iir_response, iir_time, iir_polezero, fir_vs_iir, alignment,
%   output_time, output_freq, performance.

switch stage

    case 'time_analysis'
        nL = numel(D.idx);
        fig = figure('Name', 'Time-domain analysis', 'Position', [40 40 1200 250*nL]);
        axL = gobjects(nL, 1);
        for k = 1:nL
            i = D.idx(k);
            axL(k) = subplot(nL, 2, 2*k-1);
            plot(D.t, D.X(:, i), 'Color', D.cNoisy); hold on;
            plot(D.t, D.T(:, i), 'b', 'LineWidth', 1); hold off;
            grid on; xlim([0 D.t(end)]);
            title(sprintf('Noisy vs clean | segment %d | input SNR %.2f dB', i, D.levels(k)));
            ylabel('Amplitude (mV)');
            if k == 1, legend('Noisy x[n]', 'Clean t[n]', 'Location', 'eastoutside'); end
            if k == nL, xlabel('Time (s)'); end

            subplot(nL, 2, 2*k);
            plot(D.t, D.X(:, i) - D.T(:, i), 'Color', [0.8 0 0]);
            grid on; xlim([0 D.t(end)]);
            title(sprintf('Added noise x[n] - t[n] | segment %d', i));
            ylabel('Amplitude (mV)');
            if k == nL, xlabel('Time (s)'); end
        end
        sgtitle(sprintf('Noisy ECG analysis (%s)', D.split));
        match_width(axL);
        save_jpg(fig, D);

    case 'freq_analysis'
        fig = figure('Name', 'Frequency-domain analysis', 'Position', [60 40 1200 800]);
        subplot(2, 2, 1);
        plot(D.f, 10*log10(D.Pclean), 'b', 'LineWidth', 1.5); hold on;
        plot(D.f, 10*log10(D.Pnoise)); hold off;
        grid on; xlim([0 D.fs/2]);
        title('Average PSD: clean ECG and added noise');
        xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');
        legend([{'Clean'}, compose('Noise @ %g dB', D.levels)], 'Location', 'northeast');

        subplot(2, 2, 2);
        plot(D.f, 10*log10(D.Pclean), 'b', 'LineWidth', 1.5); hold on;
        plot(D.f, 10*log10(D.Pnoise)); hold off;
        grid on; xlim([0 D.fH + 5]);
        title(sprintf('Average PSD: zoom 0 to %g Hz (upper stopband edge)', D.fH + 5));
        xlabel('Frequency (Hz)'); ylabel('PSD (dB, mV^2/Hz)');

        subplot(2, 2, 3);
        plot(D.f, 10*log10(D.Pclean ./ D.Pnoise)); hold on;
        yline(0, 'k--', 'LineWidth', 1.2);
        xline(D.fL, 'k:', 'f_L'); xline(D.fH, 'k:', 'f_H'); hold off;
        grid on; xlim([0 D.fH + 5]);
        title('Clean PSD over noise PSD (above 0 dB the ECG is stronger)');
        xlabel('Frequency (Hz)'); ylabel('Ratio (dB)');
        lgd = legend(compose('%g dB', D.levels), 'Location', 'southoutside', ...
            'Orientation', 'horizontal');
        lgd.Title.String = 'Input SNR';

        subplot(2, 2, 4);
        plot(D.f, 100*D.cumClean, 'b', 'LineWidth', 1.5); hold on;
        plot(D.f, 100*D.cumNoise, 'r', 'LineWidth', 1.5);
        xline(D.fL, 'k:', 'f_L'); xline(D.fH, 'k:', 'f_H'); hold off;
        grid on; xlim([0 D.fH + 5]); ylim([0 100]);
        title('Cumulative power');
        xlabel('Frequency (Hz)'); ylabel('Cumulative power (%)');
        legend('Clean', 'Noise', 'Location', 'southeast');
        save_jpg(fig, D);

    case 'cutoff'
        gL = squeeze(D.gain(:, D.jSel, :));          % gain against f_L at the chosen f_H
        gH = squeeze(D.gain(D.iSel, :, :));          % gain against f_H at the chosen f_L
        fig = figure('Name', 'Cutoff selection', 'Position', [80 80 1200 450]);

        subplot(1, 2, 1);
        plot(D.fLgrid, gL, '-o', 'LineWidth', 1.2); hold on;
        plot(D.fLgrid, mean(gL, 2), 'k--o', 'LineWidth', 1.5);
        yline(0, 'k-');
        plot(D.fLgrid(D.iSel), mean(gL(D.iSel, :), 2), 'ks', ...
            'MarkerSize', 14, 'LineWidth', 1.5); hold off;
        grid on;
        title(sprintf('Ideal SNR gain against f_L (f_H = %g Hz)', D.fHsel));
        xlabel('High-pass cutoff f_L (Hz)'); ylabel('Ideal SNR gain (dB)');
        legend([compose('Level %g dB', D.levels), {'Mean', 'Zero gain', 'Selected'}], ...
            'Location', 'northwest');

        subplot(1, 2, 2);
        plot(D.fHgrid, gH, '-o', 'LineWidth', 1.2); hold on;
        plot(D.fHgrid, mean(gH, 2), 'k--o', 'LineWidth', 1.5);
        plot(D.fHgrid(D.jSel), mean(gH(D.jSel, :), 2), 'ks', ...
            'MarkerSize', 14, 'LineWidth', 1.5);
        if ~isnan(D.fMains)
            xline(D.fMains - 5, 'r--', 'mains guard');
        end
        hold off; grid on;
        title(sprintf('Ideal SNR gain against f_H (f_L = %g Hz)', D.fLsel));
        xlabel('Low-pass cutoff f_H (Hz)'); ylabel('Ideal SNR gain (dB)');
        save_jpg(fig, D);

    case {'fir_response', 'iir_response'}
        isFir = strcmp(stage, 'fir_response');
        fig = figure('Name', D.name, 'Position', [60 60 1100 750]);
        subplot(2, 2, 1);
        plot(D.f, 20*log10(abs(D.H) + eps), 'b'); grid on;
        xlim([0 D.fs/2]); ylim([-80 5]);
        spec_mask(D.edges, D.Apass, D.Astop, D.fs/2, isFir);
        title(sprintf('%s magnitude response (%s, order %d)', D.tag, D.method, D.order));
        xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

        subplot(2, 2, 2);
        plot(D.f, 20*log10(abs(D.H) + eps), 'b'); grid on;
        xlim([0 5]); ylim([-40 5]);
        spec_mask(D.edges, D.Apass, D.Astop, D.fs/2, isFir);
        title('Magnitude: zoom on the low edge (0 to 5 Hz)');
        xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

        subplot(2, 2, 3);
        plot(D.f, unwrap(angle(D.H)), 'b'); grid on; xlim([0 50]);
        title('Phase response (unwrapped)');
        xlabel('Frequency (Hz)'); ylabel('Phase (rad)');

        subplot(2, 2, 4);
        plot(D.fgd, D.gd, 'b'); grid on;
        if isFir
            xlim([0 D.fs/2]); ylim([D.delay-10 D.delay+10]);
            yline(D.delay, 'r--', sprintf('%d samples', D.delay));
            title('Group delay: constant, so the phase is linear');
        else
            xlim([0 50]);
            title('Group delay: not constant, so the phase is not linear');
        end
        xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
        save_jpg(fig, D);

    case 'fir_time'
        n = numel(D.b) - 1;
        fig = figure('Name', 'FIR time response', 'Position', [100 60 1000 650]);
        subplot(2, 1, 1);
        stem(0:n, D.b, 'filled', 'MarkerSize', 2); grid on; xlim([0 n]);
        xline(D.delay, 'r--', 'centre');
        title(sprintf('FIR impulse response h[n] (%d taps, symmetric)', n+1));
        xlabel('Sample n'); ylabel('h[n]');
        subplot(2, 1, 2);
        plot(0:n, cumsum(D.b), 'b', 'LineWidth', 1); grid on; xlim([0 n]);
        title('FIR step response');
        xlabel('Sample n'); ylabel('Amplitude');
        save_jpg(fig, D);

    case 'iir_time'
        nShow = max(D.n999, 400);
        h = D.h(1:nShow);
        fig = figure('Name', 'IIR time response', 'Position', [100 60 1000 650]);
        subplot(2, 1, 1);
        plot(0:nShow-1, h, 'b'); grid on; xlim([0 nShow-1]);
        xline(D.n999, 'r--', '99.9% of the energy');
        title('IIR impulse response h[n]');
        xlabel('Sample n'); ylabel('h[n]');
        subplot(2, 1, 2);
        plot(0:nShow-1, cumsum(h), 'b', 'LineWidth', 1); grid on; xlim([0 nShow-1]);
        title('IIR step response');
        xlabel('Sample n'); ylabel('Amplitude');
        save_jpg(fig, D);

    case 'iir_polezero'
        fig = figure('Name', 'IIR pole-zero', 'Position', [150 60 1000 480]);
        subplot(1, 2, 1);
        zplane(D.zeros, D.poles); grid on;
        title(sprintf('IIR pole-zero plot (order %d, largest pole radius %.4f)', ...
            D.order, D.maxPole));
        subplot(1, 2, 2);
        zplane(D.zeros, D.poles); grid on; axis([0.85 1.02 -0.12 0.12]);
        title('Zoom near z = 1: the high-pass poles');
        save_jpg(fig, D);

    case 'fir_vs_iir'
        fig = figure('Name', 'FIR vs IIR', 'Position', [60 60 1100 750]);
        subplot(2, 2, 1);
        plot(D.f, 20*log10(abs(D.HF) + eps), 'Color', D.cFIR); hold on;
        plot(D.f, 20*log10(abs(D.HI) + eps), 'Color', D.cIIR); hold off;
        grid on; xlim([0 D.fs/2]); ylim([-80 5]);
        title('Magnitude response: the same specification is met by both');
        xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
        legend('FIR (Kaiser)', ['IIR (' D.iirName ')'], 'Location', 'northeast');

        subplot(2, 2, 2);
        plot(D.f, 20*log10(abs(D.HF) + eps), 'Color', D.cFIR); hold on;
        plot(D.f, 20*log10(abs(D.HI) + eps), 'Color', D.cIIR); hold off;
        grid on; xlim([0 5]); ylim([-40 5]);
        title('Magnitude: zoom 0 to 5 Hz');
        xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

        subplot(2, 2, [3 4]);
        plot(D.fgd, D.gdF, 'Color', D.cFIR); hold on;
        plot(D.fgd, D.gdI, 'Color', D.cIIR); hold off;
        grid on; xlim([0 50]);
        title('Group delay: constant for the FIR, frequency dependent for the IIR');
        xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
        legend('FIR', 'IIR', 'Location', 'east');
        save_jpg(fig, D);

    case 'alignment'
        i = D.idx;
        fig = figure('Name', 'Delay removal and alignment', 'Position', [40 40 1200 900]);
        subplot(3, 2, 1);
        plot(D.t, D.Tshow, 'b', 'LineWidth', 1); hold on;
        plot(D.t, D.YrawF(:, i), 'Color', [0.85 0.4 0]);
        plot(D.t, D.YF(:, i), 'Color', D.cFIR); hold off;
        grid on; xlim([0 D.t(end)]);
        title(sprintf('FIR | segment %d: the raw output is %.3f s late', i, D.DF/D.fs));
        xlabel('Time (s)'); ylabel('Amplitude (mV)');
        legend('Clean', 'FIR raw', sprintf('FIR shifted by %d', D.DF), 'Location', 'best');

        subplot(3, 2, 2);
        plot(D.shiftsF, D.rmseShiftF, 'b-o', 'MarkerSize', 4); grid on;
        xline(D.DF, 'r--', sprintf('design value %d', D.DF));
        title('FIR: mean RMSE on the design split against the applied shift');
        xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');

        subplot(3, 2, 3);
        plot(D.t, D.Tshow, 'b', 'LineWidth', 1); hold on;
        plot(D.t, D.YrawI(:, i), 'Color', [0.85 0.4 0]);
        plot(D.t, D.YI(:, i), 'Color', D.cIIR); hold off;
        grid on; xlim([0 D.t(end)]);
        title(sprintf('IIR | segment %d: raw output and shifted output', i));
        xlabel('Time (s)'); ylabel('Amplitude (mV)');
        legend('Clean', 'IIR raw', sprintf('IIR shifted by %d', D.DI), 'Location', 'best');

        subplot(3, 2, 4);
        plot(D.shiftsI, D.rmseShiftI, 'b-o', 'MarkerSize', 4); grid on;
        xline(D.DI, 'k--', sprintf('chosen %d', D.DI));
        title('IIR: mean RMSE on the design split against the applied shift');
        xlabel('Shift (samples)'); ylabel('Mean RMSE (mV)');

        subplot(3, 2, [5 6]);
        plot(D.t, D.rmsF, 'Color', D.cFIR, 'LineWidth', 1); hold on;
        plot(D.t, D.rmsI, 'Color', D.cIIR, 'LineWidth', 1);
        xline(D.t(D.win(1)), 'k--', 'window start');
        xline(D.t(D.win(end)), 'k--', 'window end'); hold off;
        grid on; xlim([0 D.t(end)]);
        title('RMS error against time, averaged over all segments (transient check)');
        xlabel('Time (s)'); ylabel('RMS error (mV)');
        legend('FIR', 'IIR', 'Location', 'best');
        save_jpg(fig, D);

    case 'output_time'
        nL = numel(D.idx);
        tw = D.t(D.win);
        fig = figure('Name', 'Output Y: time domain', 'Position', [60 40 1150 270*nL]);
        ax = gobjects(nL, 1);
        for k = 1:nL
            i = D.idx(k);
            ax(k) = subplot(nL, 1, k);
            plot(tw, D.X(D.win, i)  - mean(D.X(D.win, i)),  'Color', D.cNoisy); hold on;
            plot(tw, D.T(D.win, i)  - mean(D.T(D.win, i)),  'b', 'LineWidth', 1.2);
            plot(tw, D.YF(D.win, i) - mean(D.YF(D.win, i)), 'Color', D.cFIR, 'LineWidth', 1);
            plot(tw, D.YI(D.win, i) - mean(D.YI(D.win, i)), 'Color', D.cIIR, 'LineWidth', 1);
            hold off; grid on; xlim([tw(1) tw(end)]);
            title(sprintf(['Segment %d | input SNR %g dB | output SNR (window): ' ...
                'FIR %.2f dB, IIR %.2f dB'], i, D.levels(k), D.snrF(i), D.snrI(i)));
            ylabel('Amplitude (mV)');
            if k == 1
                legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'eastoutside');
            end
        end
        xlabel('Time (s)  (common evaluation window)');
        sgtitle(sprintf('Output Y in the time domain (%s)', D.split));
        match_width(ax);
        save_jpg(fig, D);

    case 'output_freq'
        nL = size(D.Pclean, 2);
        dB = @(P) 10*log10(P + eps);
        fig = figure('Name', 'Output Y: frequency domain', 'Position', [60 40 1150 270*nL]);
        for k = 1:nL
            subplot(nL, 2, 2*k-1);
            plot(D.f, dB(D.Pnoisy(:, k)), 'Color', D.cNoisy); hold on;
            plot(D.f, dB(D.Pclean(:, k)), 'b', 'LineWidth', 1.2);
            plot(D.f, dB(D.Pfir(:, k)), 'Color', D.cFIR);
            plot(D.f, dB(D.Piir(:, k)), 'Color', D.cIIR); hold off;
            grid on; xlim([0 60]);
            title(sprintf('Output PSD | input SNR %g dB', D.levels(k)));
            ylabel('PSD (dB, mV^2/Hz)');
            if k == 1
                legend('Noisy', 'Clean', 'FIR output', 'IIR output', 'Location', 'northeast');
            end
            if k == nL, xlabel('Frequency (Hz)'); end

            subplot(nL, 2, 2*k);
            plot(D.f, dB(D.Eraw(:, k)), 'Color', D.cNoisy); hold on;
            plot(D.f, dB(D.Efir(:, k)), 'Color', D.cFIR);
            plot(D.f, dB(D.Eiir(:, k)), 'Color', D.cIIR); hold off;
            grid on; xlim([0 60]);
            title(sprintf('Error PSD (output - clean) | input SNR %g dB', D.levels(k)));
            ylabel('PSD (dB, mV^2/Hz)');
            if k == 1
                legend('Before filtering', 'FIR error', 'IIR error', 'Location', 'northeast');
            end
            if k == nL, xlabel('Frequency (Hz)'); end
        end
        save_jpg(fig, D);

    case 'performance'
        cats = reordercats(categorical(D.labels), cellstr(D.labels));
        fig = figure('Name', 'Performance comparison', 'Position', [100 100 1100 420]);
        subplot(1, 2, 1);
        bh = bar(cats, [D.gainF D.gainI]); grid on;
        bh(1).FaceColor = D.cFIR; bh(2).FaceColor = D.cIIR;
        yline(0, 'k');
        title('Mean SNR gain (output SNR minus input SNR)');
        xlabel('Input SNR level'); ylabel('Gain (dB)');
        legend('FIR', 'IIR', 'Location', 'best');
        subplot(1, 2, 2);
        bh = bar(cats, [D.rmseIn D.rmseF D.rmseI]); grid on;
        bh(1).FaceColor = D.cNoisy; bh(2).FaceColor = D.cFIR; bh(3).FaceColor = D.cIIR;
        title('Mean RMSE against the clean reference');
        xlabel('Input SNR level'); ylabel('RMSE (mV)');
        legend('Noisy input', 'FIR', 'IIR', 'Location', 'best');
        save_jpg(fig, D);

    otherwise
        error('SEDS:plot', 'Unknown figure stage "%s".', stage);
end
end

% -------------------------------------------------------------------------
function spec_mask(edges, Apass, Astop, fmax, centred)
%SPEC_MASK  Draws the specification limits as red dashed lines.
%   centred = true  : ripple band of +-Apass/2 about 0 dB (window FIR)
%   centred = false : ripple band from 0 to -Apass (IIR cascade, peak 0 dB)
hold on;
plot([0 edges(1)], [-Astop -Astop], 'r--');
plot([edges(4) fmax], [-Astop -Astop], 'r--');
if centred
    plot(edges(2:3), [ Apass/2  Apass/2], 'r--');
    plot(edges(2:3), [-Apass/2 -Apass/2], 'r--');
else
    plot(edges(2:3), [0 0], 'r--');
    plot(edges(2:3), [-Apass -Apass], 'r--');
end
hold off;
end

% -------------------------------------------------------------------------
function match_width(ax)
% The legend sits outside the first axes and narrows it; align the others to it
drawnow;
w = ax(1).Position(3);
for k = 2:numel(ax)
    ax(k).Position(3) = w;
end
end

% -------------------------------------------------------------------------
function save_jpg(fig, D)
% Save as a 200 dpi JPG without the axes toolbar
ax = findall(fig, 'Type', 'axes');
for k = 1:numel(ax)
    ax(k).Toolbar.Visible = 'off';
end
drawnow;
exportgraphics(fig, fullfile(D.folder, [D.name '.jpg']), 'Resolution', 200);
end