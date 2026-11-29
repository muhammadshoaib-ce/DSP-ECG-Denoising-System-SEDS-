# Design Decisions

Why each main choice was made. Values are from the 29-Nov-2026 run log and the
measured spectra; they are not assumed.

## Data split usage

- Design (noise analysis, cutoff selection, alignment-shift selection): **XValid**.
- Evaluation (filtering, SNR, RMSE, final figures): **XTest**.
- **XTrain is not used.** FIR and IIR filters are computed from a specification,
  not learned from data, so there is nothing to train. Using the training split
  would add data volume but no design value and would blur the line between
  filter design and machine learning.

This keeps the test split out of every design choice, including the alignment
shift (see below), which is the only place test data had previously leaked in.

## Filter specification (same for FIR and IIR)

From the validation-split spectra:

- Clean ECG energy: 50% below 3.66 Hz, 90% below 13.33 Hz, 99% below 26.29 Hz.
- Baseline wander dominates below about 1 Hz; muscle and motion noise dominate
  above about 40 Hz.

Chosen band-pass specification:

| Parameter              | Value   |
|------------------------|---------|
| Lower stopband edge    | 0.5 Hz  |
| Lower passband edge    | 1.5 Hz  |
| Upper passband edge    | 35 Hz   |
| Upper stopband edge    | 45 Hz   |
| Passband ripple        | 1 dB    |
| Stopband attenuation   | 20 dB   |

Reasoning:

- The high-pass edge removes baseline wander while keeping the P and T waves.
  A higher cutoff would distort the ST segment and low-frequency wave shapes.
- The low-pass edge keeps the QRS complex (about 10 to 40 Hz) and removes most
  muscle and motion noise.
- Both filters use the **same** specification, the **same** noisy input, and the
  **same** evaluation window, so the comparison is fair.

### Cutoff choice note

The ideal-gain grid (Part 4) peaks near fL = 2 Hz, but fL = 1 Hz was selected
(the centre of the 0.5 to 1.5 Hz transition band). The 2 Hz choice maximises the
ideal-SNR metric, but that metric does not penalise low-frequency ECG
distortion. 1 Hz protects the P and T wave morphology and still gives positive
ideal gain at every SNR level.

## Powerline (50 Hz)

The 50 Hz line is present in **both** the noisy signal and the clean reference
(powerline check: 50 Hz peak is 8.41 dB in noisy, 12.08 dB in clean). Removing
it would make the output "cleaner" than the reference and inflate the error, so
it is intentionally left in place.

## FIR design (Method 1)

- Method: Kaiser window, linear phase.
- Final order 384 (385 taps), group delay 192 samples (0.640 s).
- Equiripple was tested and rejected: with unequal transition widths (1 Hz and
  10 Hz) it produced a gain peak in the 35 to 45 Hz band.
- Linear phase is the key property: a constant group delay of 192 samples
  shifts every frequency equally, so the ECG shape is preserved.

## IIR design (Method 2)

- Method: Butterworth high-pass + low-pass cascade, order 14 (3 + 11).
- A single band-pass Butterworth (order 20) was tested and rejected: it forces
  the high order of the narrow 35 to 45 Hz transition onto the 1 Hz edge, which
  lengthens the transient. The cascade settles faster (99.9% energy at 171
  samples vs 478).
- Analysed and filtered as second-order sections (SOS); a direct-form version is
  cross-checked against the SOS output (max difference about 2.8e-7 mV).
- Nonlinear phase: passband group delay varies from about 9.6 to 69.5 samples
  (126 samples at 1 Hz, about 10 at 10 to 20 Hz).

## Alignment rule (Rev3)

- Each filter output is shifted left to undo its delay before computing metrics.
- The shift is chosen on **XValid** by minimum mean RMSE against the clean
  reference, then frozen and applied unchanged to XTest.
  - FIR best shift: 192 samples (equals the theoretical linear-phase delay).
  - IIR best shift: 8 samples (an interior minimum, confirmed on XValid).
- A single integer shift cannot align the IIR fully, because its passband group
  delay spans about 60 samples. The shift of 8 aligns the QRS band; the slower
  waves remain slightly misaligned. This is an inherent limitation of causal IIR
  filtering on a wide-band signal, and it is the main reason the FIR wins.

## Evaluation

- SNR = 10*log10( sum(t^2) / sum((y - t)^2) ), in dB.
- RMSE = sqrt( mean((y - t)^2) ), in mV.
- Each signal has its window mean removed first (the filters block DC, so the
  comparison is AC-coupled). Stated here so the metrics are not misread.
- Metrics are computed on a common window (samples 193 to 832) that excludes the
  FIR edge and the IIR transient, identical for both filters.

## Stopband attenuation: kept at 20 dB

Raising Astop to 30 dB was evaluated and rejected. It would push the FIR order
to about 490 to 500 and the group delay to about 245 samples, shrinking the
valid window from 640 to roughly 530 samples per segment, for little benefit:
the dominant residual sits in the fixed 0.5 to 1.5 Hz transition band, which
stopband depth does not change. It would also lengthen the IIR transient and
widen its group-delay spread, worsening the one comparison the IIR is already
weak on. Kept at 20 dB.
