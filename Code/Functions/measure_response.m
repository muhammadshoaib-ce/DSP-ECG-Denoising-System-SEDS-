function m = measure_response(H, f, edges, Apass, Astop)
%MEASURE_RESPONSE  Checks a magnitude response against the specification.
%   edges = [Fstop1 Fpass1 Fpass2 Fstop2] (Hz); f must contain them.
%   m.ripple     peak-to-peak passband ripple (dB)
%   m.atten1/2   lower / upper stopband attenuation (dB, positive)
%   m.overshoot  highest gain outside the passband relative to the passband peak (dB)
%   m.meets      true when all limits are met

magdB = 20*log10(abs(H) + eps);
pb = (f >= edges(2)) & (f <= edges(3));

m.ripple    = max(magdB(pb)) - min(magdB(pb));
m.atten1    = -max(magdB(f <= edges(1)));
m.atten2    = -max(magdB(f >= edges(4)));
m.overshoot = max(magdB(~pb)) - max(magdB(pb));   % catches a peak in a transition band
m.meets     = m.ripple <= Apass && m.atten1 >= Astop && ...
              m.atten2 >= Astop && m.overshoot <= 0.01;
end
