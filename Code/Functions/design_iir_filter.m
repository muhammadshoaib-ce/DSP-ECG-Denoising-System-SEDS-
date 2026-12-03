function [sos, order, m, info] = design_iir_filter(p)
%DESIGN_IIR_FILTER  Elliptic band-pass IIR as a high-pass + low-pass cascade.
%   Each section gets its own order, so the narrow 35-45 Hz edge does not
%   set the order of the 1 Hz edge. Elliptic meets the common
%   specification at the lowest order of the four classical families.
%   Returned as second-order sections for sosfilt.

nyq = p.fs / 2;
Wp1 = p.Fpass1 / nyq;  Ws1 = p.Fstop1 / nyq;
Wp2 = p.Fpass2 / nyq;  Ws2 = p.Fstop2 / nyq;

% Two sections in series add their ripple and share the stopband budget,
% so each section gets about half the ripple and 1 dB extra attenuation.
halfApass   = 0.9 * p.Apass / 2;
AstopMargin = p.Astop + 1;

[nHp, WnHp] = ellipord(Wp1, Ws1, halfApass, AstopMargin);
[nLp, WnLp] = ellipord(Wp2, Ws2, halfApass, AstopMargin);
[zHp, pHp, kHp] = ellip(nHp, halfApass, AstopMargin, WnHp, 'high');
[zLp, pLp, kLp] = ellip(nLp, halfApass, AstopMargin, WnLp, 'low');

z = [zHp; zLp];
q = [pHp; pLp];
sos   = zp2sos(z, q, kHp * kLp);
order = nHp + nLp;

H = sos_response(sos, p.fvec, p.fs);
m = measure_response(H, p.fvec, p.edges, p.Apass, p.Astop);

info.family     = 'Elliptic';
info.H          = H;
info.zeros      = z;
info.poles      = q;
info.nHp        = nHp;
info.nLp        = nLp;
info.sections   = size(sos, 1);
info.stable     = all(abs(q) < 1);
info.maxPole    = max(abs(q));
info.multSos    = 5 * info.sections;     % as run by sosfilt()
info.multDirect = 2 * order + 1;         % equivalent direct form

% Impulse response and transient length
nImp = 6000;
h = sosfilt(sos, [1; zeros(nImp-1, 1)]);
info.h     = h;
info.n999  = find(cumsum(h.^2) / sum(h.^2) >= 0.999, 1);
info.n1pct = find(abs(h) > 0.01*max(abs(h)), 1, 'last');

% Group delay of a cascade is the sum over the sections
ws = warning('off', 'all');
info.gd = zeros(p.nGdPts, 1);
for s = 1:info.sections
    [g, info.fgd] = grpdelay(sos(s, 1:3), sos(s, 4:6), p.nGdPts, p.fs);
    info.gd = info.gd + g;
end
warning(ws);

% Rejected alternative: one band-pass Butterworth over the same edges
[nAlt, WnAlt] = buttord([Wp1 Wp2], [Ws1 Ws2], p.Apass, p.Astop);
[zAlt, pAlt, kAlt] = butter(nAlt, WnAlt, 'bandpass');
hAlt = sosfilt(zp2sos(zAlt, pAlt, kAlt), [1; zeros(nImp-1, 1)]);
info.altOrder = 2 * nAlt;
info.altN999  = find(cumsum(hAlt.^2) / sum(hAlt.^2) >= 0.999, 1);
end

% -------------------------------------------------------------------------
function H = sos_response(sos, f, fs)
% Product of the section responses (avoids one high-order polynomial)
H = ones(numel(f), 1);
for s = 1:size(sos, 1)
    H = H .* freqz(sos(s, 1:3), sos(s, 4:6), f, fs);
end
end
