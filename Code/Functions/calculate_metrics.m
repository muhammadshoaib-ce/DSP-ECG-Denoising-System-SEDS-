function [snrDb, rmse] = calculate_metrics(Y, T)
%CALCULATE_METRICS  Output SNR (dB) and RMSE (mV) for every column.
%   Y: signals under test, T: matching clean references (same size).
%   The mean of each column is removed first, so a DC offset is not
%   counted as error. Pass the noisy signal as Y to get the input values.

if ~isequal(size(Y), size(T))
    error('SEDS:metricsSize', 'Y and T must have the same size.');
end

Tc = T - mean(T, 1);
e  = (Y - mean(Y, 1)) - Tc;

snrDb = 10*log10(sum(Tc.^2, 1) ./ sum(e.^2, 1));
rmse  = sqrt(mean(e.^2, 1));
end
