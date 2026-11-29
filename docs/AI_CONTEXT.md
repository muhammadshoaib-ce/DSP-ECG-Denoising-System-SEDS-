# AI Context

A short brief for an AI assistant (ChatGPT or Claude) asked to review, debug or
document this project. Read this first, then `PROJECT_STATUS.md` and
`DESIGN_DECISIONS.md`.

## What this project is

Simple ECG Denoising System (SEDS). A university DSP course project
(EEN-325 CEP, Bahria University Islamabad). It designs an FIR and an IIR
band-pass filter in MATLAB, applies both to the same noisy ECG from the
PhysioNet MIT-BIH denoising dataset, and compares them by SNR, RMSE, and
time/frequency plots.

It uses **classical filter design only**. It is **not** a machine-learning
project. Do not propose neural networks, adaptive filters, wavelets, or any
method outside standard FIR/IIR design. The CEP is the scope.

## Ground rules for changes

- Do not delete, overwrite, or significantly change existing work without
  explaining why and getting the author's approval first.
- Do not invent SNR values, RMSE values, MATLAB outputs, or results. Use only
  numbers from the run log (`SEDS_Output/Results/SEDS_log.txt`).
- Clearly label any claim as one of: completed work, pending work, an actual
  measured result, or a proposed improvement.
- Keep the code readable and the structure simple. Avoid adding features.

## How it runs

- `SEDS_main.m` is the whole pipeline (Parts 0 to 13). Run it from the project
  root with the dataset in place (see `DATASET.md`).
- The script finds the dataset and writes outputs relative to its own location,
  so do not move it into a subfolder without updating the paths in Part 0.
- Requires MATLAB R2020a or newer and the Signal Processing Toolbox.

## Key facts (verified from the 29-Nov-2026 log)

- Sampling rate 300 Hz; segments 1024 samples.
- Design on XValid, evaluation on XTest, XTrain unused.
- FIR: Kaiser window, order 384, linear phase, delay 192 samples.
- IIR: Butterworth HP + LP cascade, order 14, nonlinear phase.
- Common spec: band-pass 1.5 to 35 Hz, stopbands at 0.5 and 45 Hz, 1 dB ripple,
  20 dB attenuation.
- Result: FIR +2.09 dB SNR gain, IIR -1.90 dB; RMSE FIR 0.2305, IIR 0.3440 mV;
  FIR better in 95.4% of segments.
- Reason FIR wins: linear phase. The IIR's group delay varies across the
  passband (about 9.6 to 69.5 samples), so one integer shift cannot align the
  whole ECG band.

## Current open items

- Part 0 log banner still prints "Script revision 2"; should say revision 3.
- Report not yet written.
- `SEDS_diag.m` not yet reviewed for running from the repo root.
- `lowpass.m`: if present in the project folder, it shadows the toolbox
  `lowpass` function; confirm whether it belongs here.
