# Project Status

Last updated from the run log dated 29-Nov-2026 (MATLAB R2023b).

Status is split into four kinds so they are never mixed:
**Completed**, **Pending**, **Actual measured results**, and
**Proposed improvements**.

---

## Completed

- Dataset loaded and verified (splits, counts, segment length, SNR levels,
  block structure).
- Time-domain and frequency-domain analysis of the noisy ECG (validation split).
- Noise identified: baseline wander below about 1 Hz, muscle and motion noise
  above about 40 Hz, powerline line at 50 Hz (also present in the clean
  reference, so left in place).
- Cutoff selection from the measured spectra (validation split).
- Common filter specification (same for FIR and IIR).
- FIR design: Kaiser window band-pass, order 384.
- IIR design: Butterworth high-pass + low-pass cascade, order 14.
- Both filters applied to the same noisy test input (causal `filter`).
- Delay removal and alignment: FIR and IIR shifts selected on the validation
  split and applied unchanged to the test split (Rev3 change).
- SNR and RMSE evaluation on a common window, per SNR level and overall.
- Comparative tables (performance, filter characteristics, per-band error).
- 14 output figures saved as JPG.
- Results saved as CSV, XLSX, MAT and a text log.

## Pending

- Update the Part 0 log banner text: it still prints "Script revision 2".
  It should say revision 3 and note that the alignment shifts are chosen on
  XValid. Two `fprintf` lines; changes no results. **Needs approval.**
- Short technical report (methodology, findings, conclusions, references).
- README finalisation and repository packaging.
- `SEDS_diag.m`: not yet reviewed for running from the repo root.

## Actual measured results (from the 29-Nov-2026 log)

Performance on the common window (samples 193 to 832, 640 samples), mean over
all test segments:

| Metric            | Input  | FIR    | IIR    |
|-------------------|--------|--------|--------|
| Mean SNR (dB)     | 1.73   | 3.81   | -0.17  |
| Mean SNR gain (dB)| --     | +2.09  | -1.90  |
| Mean RMSE (mV)    | 0.3008 | 0.2305 | 0.3440 |

- FIR output SNR higher than IIR in 95.4% of segments.
- Alignment shifts: FIR 192 samples (0.640 s), IIR 8 samples (0.027 s).
- Cost per output sample: FIR 385 multiplies, IIR 29 multiplies.
- Stopband (worst of grid and exact edge): FIR meets 20 dB with 1.0 dB margin;
  IIR meets 20 dB exactly (zero margin).
- Per-band error (mean, mV^2): in the 1 to 5 Hz band the IIR leaves more error
  than the input (FIR 0.051, IIR 0.112, input 0.058), which is phase distortion
  inside the ECG band, not insufficient attenuation.

**Conclusion (measured):** FIR is the better filter for this task. It improves
SNR and lowers RMSE at the pooled level; the IIR's only advantage is lower
computation. The reason FIR wins is linear phase. The IIR's passband group
delay varies from about 9.6 to 69.5 samples, so no single integer shift aligns
the whole ECG band, and the misalignment shows up as error in the signal's own
frequency range.

## Proposed improvements (not applied)

- **Astop 20 -> 30 dB:** rejected. It would raise the FIR order to about 490 to
  500 and the group delay to about 245 samples, cutting the valid window from
  640 to roughly 530 samples per segment, for little benefit (the dominant
  residual is in the fixed 0.5 to 1.5 Hz transition band, not the stopband
  floor). Kept at 20 dB.
- Zero-phase filtering (`filtfilt`) would remove the IIR alignment problem but
  is out of the CEP scope (the project uses causal filtering) and is not used.

## Notes and unverified items

- `lowpass.m` appeared as an editor tab in a screenshot. If it sits in the
  project folder it shadows the Signal Processing Toolbox `lowpass` function.
  Confirm whether it belongs in the repo before committing.
- Whether the dataset split is by patient or by segment is not stated in the
  readme and is not verified.
