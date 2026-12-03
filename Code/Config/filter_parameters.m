function p = filter_parameters()
%FILTER_PARAMETERS  Fixed settings of the SEDS project.

% Dataset
p.fs           = 300;                     % sampling frequency (Hz), from readme.txt
p.readmeLevels = [-2.5 0 2.5 5 7.5];      % target input SNRs listed in readme.txt (dB)

% Cutoffs. Frozen here; SEDS_main.m re-runs the selection rule on XValid
% and warns if the rule no longer returns this pair.
p.fL = 1.0;                               % high-pass cutoff (Hz)
p.fH = 40;                                % low-pass cutoff (Hz)
p.fLgrid = [0.3 0.5 0.67 0.8 1.0 1.2 1.5 2.0 2.5];
p.fHgrid = [20 25 30 35 40 45 50 60];

% Band edges: lower transition fL/2 to 1.5*fL, upper fH-5 to fH+5
p.Fstop1 = p.fL / 2;
p.Fpass1 = 1.5 * p.fL;
p.Fpass2 = p.fH - 5;
p.Fstop2 = p.fH + 5;
p.edges  = [p.Fstop1 p.Fpass1 p.Fpass2 p.Fstop2];

% Common specification for both methods
p.Apass = 1;                              % max passband ripple, peak to peak (dB)
p.Astop = 20;                             % min stopband attenuation (dB)

% Analysis settings
p.nfft        = 4096;                     % FFT length for PSD estimates
p.nFreqPts    = 2^14;                     % points for response checks
p.nGdPts      = 4096;                     % points for group delay
p.maxFirOrder = 1000;                     % limit for the FIR order search
p.maxIirShift = 60;                       % IIR alignment search range (samples)
p.mainsGuard  = 6;                        % dB above local median that counts as a mains line

% Response grid. The band edges are included so stopband checks are exact.
p.fvec = unique([linspace(0, p.fs/2, p.nFreqPts), p.edges]).';

% Figure colours
p.cFIR   = [1 0 0];
p.cIIR   = [0 0.6 0];
p.cNoisy = [0.7 0.7 0.7];
end
