function [X, T, snrLevels, levelIdx, info] = load_dataset(dataFile, split)
%LOAD_DATASET  Loads one split of ECG.mat and checks its structure.
%   SPLIT is 'Train', 'Valid' or 'Test'. Column k of X is a noisy segment
%   and column k of T is its clean reference. ECG.mat has no SNR labels,
%   so the input SNR of each segment is measured and grouped into levels.

xName = ['X' split];
tName = ['T' split];
S = load(dataFile, xName, tName);
if ~isfield(S, xName) || ~isfield(S, tName)
    error('SEDS:split', '%s / %s not found in %s', xName, tName, dataFile);
end

X = cell2mat(S.(xName)(:).');
T = cell2mat(S.(tName)(:).');
clear S
if ~isequal(size(X), size(T))
    error('SEDS:pairing', 'X%s and T%s have different sizes.', split, split);
end
[info.nSamples, info.nSegments] = size(X);

% Measured input SNR (dataset definition, DC included), grouped at 0.01 dB
noise = X - T;
snrMeasured = 10*log10(sum(T.^2, 1) ./ sum(noise.^2, 1));
[snrLevels, ~, levelIdx] = unique(round(snrMeasured, 2));
snrLevels = snrLevels(:).';
snrLevels(snrLevels == 0) = 0;            % print 0 instead of -0
levelIdx  = levelIdx(:).';

% Structure check: equal blocks per level, same clean ECG in every block,
% noise of each block a scaled copy of the first block.
info.structureOk  = false;
info.blockSize    = NaN;
info.maxCleanDiff = NaN;
info.maxNoiseErr  = NaN;

nLev = numel(snrLevels);
if mod(info.nSegments, nLev) ~= 0
    return
end
nBlock = info.nSegments / nLev;
if ~isequal(levelIdx, repelem(1:nLev, nBlock))
    return
end

base = 1:nBlock;
dClean = 0;
dNoise = 0;
for k = 2:nLev
    idxK   = (k-1)*nBlock + base;
    dClean = max(dClean, max(abs(T(:, idxK) - T(:, base)), [], 'all'));
    gainK  = 10^(-(snrLevels(k) - snrLevels(1)) / 20);
    dNoise = max(dNoise, max(abs(noise(:, idxK) - gainK*noise(:, base)), [], 'all'));
end
info.structureOk  = true;
info.blockSize    = nBlock;
info.maxCleanDiff = dClean;
info.maxNoiseErr  = dNoise;
end
