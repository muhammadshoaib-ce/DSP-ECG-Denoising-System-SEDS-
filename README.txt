SIMPLE ECG DENOISING SYSTEM (SEDS) - REVISION 3
Digital Signal Processing (EEN-325), CEP, Fall 2026
Bahria University, Islamabad


1. WHAT THIS PROJECT DOES
-------------------------
Noisy ECG segments from the PhysioNet MIT-BIH ECG denoising dataset are
filtered by two methods that are designed to the same band-pass
specification and applied to the same input:

  Method 1  FIR band-pass filter, Kaiser window
  Method 2  IIR band-pass filter, Elliptic high-pass + low-pass
            (family set in MATLAB/Config/filter_parameters.m, p.iir_family)

Both outputs are compared with the clean reference signal using SNR and
RMSE on one common evaluation window.


2. DATASET
----------
The dataset is not included in this folder. Place ECG.mat here:

  Data/Original/PhysioNet_MITBIH/ECG.mat

It is the PhysioNet MIT-BIH ECG denoising dataset: real ECG from the
MIT-BIH Arrhythmia Database with baseline wander, muscle artifact and
electrode motion from the MIT-BIH Noise Stress Test Database added at
target SNRs of -2.5, 0, 2.5, 5 and 7.5 dB. All signals are sampled at
300 Hz and segmented to 1024 samples.

  MIT-BIH Arrhythmia Database      https://physionet.org/content/mitdb/1.0.0/
  MIT-BIH Noise Stress Test Database  https://physionet.org/content/nstdb/1.0.0/

Keep readme.txt and license.txt from the dataset beside ECG.mat.

Split usage in this project:

  XTrain   used only by SEDS_design_analysis.m, which is optional
  XValid   design split: spectra, cutoff rule, alignment shift
  XTest    evaluation split, used only for the final numbers

XTest holds three measured input SNR levels (-1, 3 and 7 dB) rather than
the five documented in the dataset readme. The code reports the levels it
measures and never relabels them.


3. HOW TO RUN
-------------
Requirements: MATLAB R2020a or newer with the Signal Processing Toolbox.

  1. Open MATLAB.
  2. Run MATLAB/SEDS_main.m. It adds its own Functions and Config folders
     to the path and finds the dataset through relative paths, so the
     project folder can be moved or renamed.
  3. Optional: run MATLAB/SEDS_design_analysis.m. SEDS_main.m does not
     need it and does not read anything it writes.


4. FOLDER LAYOUT
----------------
  README.txt
  Data/Original/PhysioNet_MITBIH/ECG.mat      dataset, added by the user
  MATLAB/SEDS_main.m                          the full pipeline
  MATLAB/SEDS_design_analysis.m               optional checks on XTrain
  MATLAB/Config/filter_parameters.m           every fixed parameter
  MATLAB/Functions/load_dataset.m
  MATLAB/Functions/design_fir_filter.m
  MATLAB/Functions/design_iir_filter.m
  MATLAB/Functions/measure_response.m
  MATLAB/Functions/calculate_metrics.m
  MATLAB/Functions/plot_ecg_results.m
  Results/Figures/Signal_Analysis/            figures 01 to 03
  Results/Figures/Filter_Responses/           figures 04 to 09
  Results/Figures/Denoised_Signals/           figures 10 to 13
  Results/Output/                             comparison tables, CSV
  Report/                                     the written report


5. OUTPUTS
----------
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
  fig11_output_Y_time_domain.jpg       final output Y against time
  fig12_output_Y_frequency_domain.jpg  output and error spectra
  fig13_performance_comparison.jpg     mean SNR gain and mean RMSE

  comparison_table.csv                 SNR, RMSE, and the error split per level
                                       (Dist = distortion of the ECG,
                                        Noise = residual noise, both RMS in mV)
  filter_characteristics.csv           order, cost, delay, measured response


6. DESIGN SUMMARY
-----------------
Cutoffs: 1 Hz to 40 Hz. Chosen by the rule in SEDS_main.m from the measured
spectra of the design split: the highest mean ideal SNR gain among cutoff
pairs that give a positive gain at every input SNR level and that keep the
upper stopband edge below the mains line found in the clean reference.

Specification shared by both methods:
  stopband 0 to 0.5 Hz, passband 1.5 to 35 Hz, stopband 45 Hz to Nyquist
  passband ripple at most 1 dB, stopband attenuation at least 20 dB

The values in MATLAB/Config/filter_parameters.m are the single source of
truth. SEDS_main.m re-runs the cutoff rule on every run and reports whether
it still returns the configured pair.
