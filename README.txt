SIMPLE ECG DENOISING SYSTEM (SEDS)
Digital Signal Processing (EEN-325), Complex Engineering Problem, Fall 2026
Department of Computer Engineering, Bahria University Islamabad


1. WHAT THIS PROJECT DOES
-------------------------
Noisy ECG segments from the PhysioNet MIT-BIH ECG denoising dataset are
filtered by two methods that use the same cutoff frequencies and run on the
same input:

  Method 1  FIR band-pass, Blackman window, order 250
  Method 2  IIR band-pass, Elliptic high-pass (order 1) + low-pass (order 2)

Both outputs are compared with the clean reference signal using SNR and RMSE
on one common evaluation window.

Result on all 2880 test segments:

  Mean SNR gain   FIR  +3.19 dB      IIR  +1.53 dB
  Mean RMSE       input 0.3129 mV    FIR  0.2059 mV    IIR  0.2558 mV
  FIR output SNR higher than IIR in 85.1 percent of segments

The FIR filter is the better choice for this task. It wins on both metrics at
every noise level. The IIR filter is about 25 times cheaper per sample
(10 multiplications against 251) and distorts the waveform slightly less, but
it leaves far more noise behind.


2. DATASET
----------
The dataset is not included in this repository. Download ECG.mat and place it
here:

  Dataset/PhysioNet_MITBIH/ECG.mat

It is the PhysioNet MIT-BIH ECG denoising dataset: real ECG from the MIT-BIH
Arrhythmia Database with baseline wander, muscle artifact and electrode motion
from the MIT-BIH Noise Stress Test Database added at target SNRs. All signals
are sampled at 300 Hz and segmented to 1024 samples.

  MIT-BIH Arrhythmia Database
  https://physionet.org/content/mitdb/1.0.0/

  MIT-BIH Noise Stress Test Database
  https://physionet.org/content/nstdb/1.0.0/

Keep readme.txt and license.txt from the dataset beside ECG.mat.

Split usage in this project:

  XTest    the only split loaded. 2880 segments, 960 unique ECG recordings,
           each repeated at three measured input SNR levels of -1, 3 and 7 dB
  XTrain   not used
  XValid   not used

The code reports the SNR levels it measures and never relabels them.


3. HOW TO RUN
-------------
Requirements: MATLAB R2020a or newer with the Signal Processing Toolbox.

  1. Open MATLAB.
  2. Run Code/SEDS_main.m. It finds the dataset through relative paths, so the
     project folder can be moved or renamed. If ECG.mat is missing it stops
     with a clear error message.
  3. A popup appears with one slider per noise level. Choose which segment is
     plotted for each level, or press OK to accept the defaults. To skip the
     popup, set askSegments = false in the PARAMETERS section.

The segment choice changes only which segments are drawn. Every SNR value,
RMSE value, table and CSV file is computed over all 2880 segments, so the
results cannot change. Segments n, n+960 and n+1920 are the same ECG at three
different noise levels.


4. FOLDER LAYOUT
----------------
  README.md                                   full project documentation
  README.txt                                  this file

  Code/SEDS_main.m                            the complete pipeline, run this
  Code/Tuning/tune_fir.m                      FIR parameter search
  Code/Tuning/tune_iir.m                      IIR parameter search

  Dataset/PhysioNet_MITBIH/ECG.mat            dataset, added by the user
  Dataset/PhysioNet_MITBIH/readme.txt         from the dataset
  Dataset/PhysioNet_MITBIH/license.txt        from the dataset

  Results/Figures/                            figures 01 to 16
  Results/Figures/Design_Process/             figures D01 to D09
  Results/Performance/                        CSV result tables

  docs/SEDS_CEP_Report.pdf                    project report
  docs/CEP DSP.pdf                            assignment brief
  assets/                                     images used by README.md

Only Code/SEDS_main.m is needed to reproduce the published results. The two
tuning scripts record how the parameters were chosen and are not part of the
pipeline.


5. OUTPUTS
----------
Written to Results/Figures/

  fig01_time_domain_analysis.jpg       noisy, clean and added noise
  fig02_frequency_domain_analysis.jpg  average PSDs and cumulative power
  fig03_cutoff_selection.jpg           ideal SNR gain against each cutoff
  fig04_FIR_frequency_response.jpg     magnitude, phase, group delay
  fig05_FIR_time_response.jpg          impulse and step response
  fig06_IIR_frequency_response.jpg     magnitude, phase, group delay
  fig07_IIR_time_response.jpg          impulse and step response
  fig08_IIR_pole_zero.jpg              pole-zero plot and stability
  fig09_FIR_vs_IIR_comparison.jpg      both responses on one axis
  fig10_delay_and_alignment.jpg        delay removal and transient check
  fig11_output_Y_time_SNR_-1dB.jpg     output at input SNR -1 dB
  fig12_output_Y_time_SNR_3dB.jpg      output at input SNR 3 dB
  fig13_output_Y_time_SNR_7dB.jpg      output at input SNR 7 dB
  fig14_output_Y_time_domain.jpg       all three levels on one axis
  fig15_output_Y_frequency_domain.jpg  output and error spectra
  fig16_performance_comparison.jpg     mean SNR gain and mean RMSE

Written to Results/Performance/

  comparison_table.csv                 SNR, RMSE and the error split per level
                                       (Dist = distortion of the ECG,
                                        Noise = residual noise, both RMS in mV)
  filter_characteristics.csv           order, cost, delay, measured response

Already present, written by the tuning scripts

  fir_tuning_results.csv               240 FIR candidates ranked by SNR gain
  iir_tuning_results.csv               1008 IIR candidates ranked by SNR gain

Figures D01 to D09 in Results/Figures/Design_Process/ record the filter design
history: the initial designs, the problems they ran into, the parameter sweeps
and the final responses.


6. DESIGN SUMMARY
-----------------
Cutoffs: 1.5 Hz to 40 Hz, the same for both filters.

The code sweeps a grid of cutoff pairs and computes the ideal SNR gain, which
is the best a perfect brick-wall band-pass could deliver on this data. A pair
must give a positive gain at every input SNR level, and its upper stopband edge
must stay below the mains line found in the clean reference. The final pair was
confirmed by the measured gain of the real filters in the two tuning scripts.

FIR filter, measured

  design              fir1 with a Blackman window, band-pass
  order               250 (251 taps)
  -3 dB band          2.12 Hz to 39.4 Hz
  passband ripple     2.543 dB
  attenuation         11.36 dB low, 76.5 dB high
  phase               linear, group delay constant at 125 samples
  cost                251 multiplications per sample

IIR filter, measured

  design              ellip high-pass order 1 + ellip low-pass order 2,
                      applied as second order sections with sosfilt
  total order         3
  -3 dB band          0.56 Hz to 52.6 Hz
  passband ripple     0.65 dB
  attenuation         2.02 dB low, 1.15 dB high
  phase               not linear, passband group delay 1.2 to 5.4 samples
  stability           all poles inside the unit circle, checked on every run
  cost                10 multiplications per sample

No 50 Hz notch filter is used. The script measures the 50 Hz line and finds it
strong in the clean reference and weak in the noise, so notching it would
remove something the reference still contains and make the measured error
worse. The low-pass edge is simply kept below 50 Hz instead.

Delay alignment

  FIR   shifted back by 125 samples, which is order / 2. The code searches for
        the lowest-RMSE shift as well and confirms the same value.
  IIR   shifted back by 1 sample, found by the lowest-RMSE search. No exact
        value exists because the delay changes with frequency.

The evaluation window starts after both filters have settled and is identical
for both. Its exact sample range is printed in the console on every run.

All parameters live in the PARAMETERS section at the top of SEDS_main.m.


7. LIMITATIONS
--------------
  1. Filter parameters were tuned on XTest and the final results are also
     measured on XTest. The FIR against IIR comparison is fair, because both
     filters got the same treatment, but the absolute gain figures are likely
     optimistic for unseen data.
  2. Causal filtering only, using filter and sosfilt rather than filtfilt, to
     match what was covered in the course labs.
  3. The IIR is deliberately low order to keep its start-up transient short
     inside a 1024 sample segment, which also limits its stopband attenuation.
  4. Everything assumes a 300 Hz sampling rate, as packaged in ECG.mat.
  5. This is academic coursework and not a medical device. Do not use it for
     diagnosis or any clinical purpose.


8. AUTHOR
---------
Muhammad Shoaib
Computer Engineering, Bahria University Islamabad
https://github.com/muhammadshoaib-ce
