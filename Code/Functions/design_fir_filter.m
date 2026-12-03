function [b, order, m, info] = design_fir_filter(p)
%DESIGN_FIR_FILTER  Band-pass FIR filter, Kaiser window method.
%   kaiserord gives a starting order and beta. The order is raised in
%   steps of 2 until the realised response meets the specification. An
%   even order gives an integer group delay of order/2 samples.

devPass = (10^(p.Apass/20) - 1) / (10^(p.Apass/20) + 1);
devStop = 10^(-p.Astop/20);
[nEst, Wn, beta, ftype] = kaiserord(p.edges, [0 1 0], [devStop devPass devStop], p.fs);

info.estOrder = nEst;
info.beta     = beta;

order = nEst + mod(nEst, 2);
while order <= p.maxFirOrder
    b = fir1(order, Wn, ftype, kaiser(order+1, beta), 'noscale');
    H = freqz(b, 1, p.fvec, p.fs);
    m = measure_response(H, p.fvec, p.edges, p.Apass, p.Astop);
    if m.meets
        info.H          = H;
        info.delay      = order / 2;
        info.symmetric  = max(abs(b - fliplr(b))) < 1e-12;
        info.multDirect = order + 1;          % as run by filter()
        info.multFolded = order/2 + 1;        % if symmetry were exploited
        ws = warning('off', 'all');           % grpdelay warns at zeros on the unit circle
        [info.gd, info.fgd] = grpdelay(b, 1, p.nGdPts, p.fs);
        warning(ws);
        return
    end
    order = order + 2;
end
error('SEDS:fir', 'FIR specification not met at or below order %d.', p.maxFirOrder);
end
