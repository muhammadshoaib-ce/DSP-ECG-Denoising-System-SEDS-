<div align="center">

# 🫀 SEDS — Simple ECG Denoising System

### A Classical FIR vs. IIR Filter Design & Comparison Pipeline for Biomedical Signal Denoising

![MATLAB](https://img.shields.io/badge/MATLAB-R2020a%2B-orange?style=for-the-badge&logo=mathworks&logoColor=white)
![Signal Processing Toolbox](https://img.shields.io/badge/Toolbox-Signal%20Processing-blue?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-In%20Progress-yellow?style=for-the-badge)
![Course](https://img.shields.io/badge/Course-EEN--325%20DSP-9cf?style=for-the-badge)
![University](https://img.shields.io/badge/University-Bahria%20University-800000?style=for-the-badge)
![Dataset](https://img.shields.io/badge/Dataset-PhysioNet%20MIT--BIH-success?style=for-the-badge)

*Two classical filters. One noisy ECG. No shortcuts — the numbers decide which one wins.*

[Overview](#-overview) •
[Problem Statement](#-problem-statement) •
[Features](#-features) •
[Dataset](#-dataset) •
[Methodology](#-methodology) •
[Results](#-results) •
[Figures](#-generated-figures) •
[Getting Started](#-getting-started) •
[Project Structure](#-project-structure) •
[Design Decisions](#-key-design-decisions) •
[Limitations](#-known-limitations--open-items) •
[Roadmap](#-roadmap) •
[Deliverables](#-deliverables--marking-criteria)

</div>

---

## 📖 Overview

**SEDS (Simple ECG Denoising System)** is a Complex Engineering Problem (CEP) built for the **EEN-325 Digital Signal Processing** course at **Bahria University, Islamabad** (Class BEE-6A, Fall 2026, Instructor: **Prof. Dr. Amina Jameel**).

In real clinical acquisition, ECG signals are almost never clean. They arrive contaminated by:

- **Baseline wander** — slow drift below ~1 Hz, usually caused by patient breathing or movement.
- **Muscle (EMG) artifact and electrode motion noise** — broadband high-frequency noise above ~40 Hz.
- **Powerline interference** — a sharp 50/60 Hz spike from mains electricity.

This project designs **two independent classical filters** — an **FIR filter** using the Kaiser window method, and an **IIR filter** using a cascaded Butterworth design — both built to the *exact same specification*, applied to the *exact same noisy ECG segments*, and scored on the *exact same evaluation window*. The goal isn't just to "denoise an ECG" — it's to produce a **fair, reproducible, numbers-backed answer** to the question every DSP course asks eventually: *when should you reach for an FIR filter, and when does an IIR filter actually make sense?*

The dataset used is the real **PhysioNet MIT-BIH ECG Denoising Dataset** (packaged and resampled to 300 Hz by MathWorks), which pairs noisy ECG segments with their clean ground-truth references at multiple controlled SNR levels — making this a genuine signal-recovery benchmark rather than a synthetic toy problem.

> **Scope note:** This project is intentionally restricted to **classical FIR/IIR filter design**. It does **not** use machine learning, adaptive filters, or wavelet-based denoising — the comparison is specifically about frequency-selective filtering, as required by the CEP brief.

## 🎯 Problem Statement

In biomedical signal acquisition, ECG signals are frequently contaminated by noise and artifacts from multiple sources — baseline wander, muscle activity, electrode motion, and electrical interference — all of which can obscure the features clinicians rely on for diagnosis (the P wave, QRS complex, and T wave). Digital filtering is the standard tool for suppressing this noise while preserving the signal's diagnostic characteristics.

This project implements a **Simple ECG Denoising System (SEDS)** that:

1. Analyzes a noisy ECG signal in both the time and frequency domains to characterize its noise.
2. Designs an **FIR filter (Method 1)** to suppress the identified noise.
3. Designs an **IIR filter (Method 2)**, built to the same specification, as an independent solution.
4. Applies both filters to the same noisy input and recovers an estimate of the clean signal.
5. Evaluates both outputs against the true clean reference using time-domain plots, frequency responses, SNR, and RMSE.
6. Determines — with justification, not assumption — which filter is actually better suited to ECG denoising.

### Course Objectives (CLOs)

| CLO | Description | Taxonomy Level |
|---|---|:---:|
| **CLO-3** | Evaluate design problems related to frequency-selective processing and design FIR/IIR filters | C5 |
| **CLO-4** | Demonstrate the tasks required to complete project work, individually or as a team | A3 |

## ✨ Features

| | Feature | Description |
|---|---|---|
| 🔎 | **Time & Frequency Noise Analysis** | Characterizes the noisy ECG's spectrum before any filter is designed, locating where baseline wander and muscle/motion noise actually live in frequency |
| 📐 | **Data-Driven Cutoff Selection** | Filter cutoffs are chosen from the *measured* validation-split spectra, not guessed — including a documented trade-off between the ideal-SNR-maximizing cutoff and preserving ECG wave morphology |
| 🎛️ | **FIR Filter (Method 1)** | A linear-phase Kaiser-window band-pass filter, chosen specifically so every frequency component is delayed equally |
| ⚙️ | **IIR Filter (Method 2)** | A Butterworth high-pass + low-pass cascade, implemented and analyzed as numerically stable second-order sections (SOS) |
| ⚖️ | **Apples-to-Apples Comparison** | Both filters share the identical specification, the identical noisy test input, and the identical scoring window — nothing is tuned differently between them |
| 🧮 | **Causal Delay Alignment (Rev3)** | Each filter's output delay is estimated and corrected using a shift selected on the *validation* split only, then frozen and applied unchanged to the *test* split — keeping test data out of every design decision |
| 📈 | **SNR & RMSE Evaluation** | Metrics computed per noise level and pooled overall, on a common window that excludes filter-specific edge effects and transients |
| 🧾 | **Per-Band Error Breakdown** | Error is broken down by frequency band to separate "not enough attenuation" from "phase distortion inside the signal band" — a distinction a single RMSE number can't show |
| 🖼️ | **14 Auto-Generated Figures** | Time/frequency responses, pole-zero maps, delay alignment, error curves, and final side-by-side comparisons, exported as JPG |
| 📑 | **Exportable Result Tables** | Comparison, filter-characteristic, and band-error tables exported as CSV, a combined XLSX workbook, a MATLAB `.mat` results file, and a full human-readable run log |

## 🗂 Dataset

This project uses the real **PhysioNet MIT-BIH ECG Denoising Dataset**, repackaged and resampled to 300 Hz by MathWorks as a Signal Processing Toolbox support file.

| Property | Value |
|---|---|
| Source | PhysioNet MIT-BIH Arrhythmia Database + MIT-BIH Noise Stress Test Database |
| Sampling rate | 300 Hz (resampled from the original 360 Hz) |
| Segment length | 1024 samples (~3.41 s) per segment |
| Total segments | 46,080 (noisy + clean pairs) |
| Train / Validation / Test split | 38,400 / 4,800 / 2,880 segments |
| Noise sources | Baseline wander, muscle artifact, electrode motion — combined and rescaled to target SNRs |
| Validation SNR levels | -2.5, 0, 2.5, 5, 7.5 dB (960 segments each) |
| Test SNR levels | ~ -1, 3, 7 dB (960 segments each) |
| License | [Open Data Commons Attribution License (ODC-By) v1.0](https://opendatacommons.org/licenses/by/1-0/) |

**How the splits are actually used in this project:**

- **`XValid` / `TValid`** → noise analysis, cutoff selection, and alignment-shift selection (everything that counts as "design").
- **`XTest` / `TTest`** → filtering and the final SNR/RMSE evaluation, and *only* that.
- **`XTrain` / `TTrain`** → intentionally unused. These are specification-based classical filters, not learned models — there's nothing to "train," and using the training split would add data volume without adding design value.

Within each split, the same underlying clean ECG is repeated at every SNR level, and the noise at each level is a scaled copy of the noise at the first level — a structural property confirmed by the pipeline's own integrity checks before any analysis begins.

> 📥 Dataset download instructions are in [`docs/DATASET.md`](docs/DATASET.md) and the [Getting Started](#-getting-started) section below — the dataset itself (~420 MB) is **not committed** to this repository.

## 🧠 Methodology

The full pipeline lives in `SEDS_main.m` and runs as a single linear script, broken into clearly numbered parts — from loading and verifying the dataset all the way to exporting the final comparison tables and figures.

```
 Part 0   Initialization, dataset path resolution, log banner
    │
 Part 1   Load ECG.mat, verify splits / counts / structure
    │
 Part 2   Time-domain analysis of the noisy ECG (XValid)
    │
 Part 3   Frequency-domain analysis — locate noise bands
    │
 Part 4   Cutoff selection from the ideal-gain grid (XValid)
    │
 Part 5   Common filter specification (shared by FIR and IIR)
    │
 Part 6   FIR filter design — Kaiser window, Method 1
    │
 Part 7   IIR filter design — Butterworth cascade, Method 2
    │
 Part 8   Apply both filters to the noisy test input (XTest)
    │
 Part 9   Delay estimation & alignment (shift chosen on XValid)
    │
 Part 10  SNR / RMSE evaluation on the common window
    │
 Part 11  Comparative tables (performance, filter characteristics, per-band error)
    │
 Part 12  Figure generation (14 JPG exports)
    │
 Part 13  Results export — CSV, XLSX, MAT, text log
```

### Common Filter Specification

Both filters are designed to **exactly the same** band-pass specification, derived from the measured validation-split spectra rather than textbook defaults:

| Parameter | Value | Rationale |
|---|:---:|---|
| Lower stopband edge | 0.5 Hz | Below this, it's almost entirely baseline wander |
| Lower passband edge | 1.5 Hz | Centre of the 0.5–1.5 Hz transition — protects P/T wave morphology |
| Upper passband edge | 35 Hz | Preserves the QRS complex (roughly 10–40 Hz energy) |
| Upper stopband edge | 45 Hz | Beyond this, muscle/motion noise dominates |
| Passband ripple | 1 dB | Standard moderate-ripple tolerance |
| Stopband attenuation | 20 dB | Kept conservative — see [Design Decisions](#-key-design-decisions) for why |

The clean reference ECG's own energy distribution (measured on `XValid`) justifies these edges directly: 50% of its energy sits below 3.66 Hz, 90% below 13.33 Hz, and 99% below 26.29 Hz.

### Method 1 — FIR Filter Design

- **Design method:** Kaiser window, band-pass.
- **Final order:** 384 (385 taps).
- **Group delay:** a *constant* 192 samples (0.640 s) across the entire spectrum.
- **Why Kaiser, and why this matters:** an FIR filter designed this way has **exactly linear phase** — every frequency component of the ECG is delayed by precisely the same number of samples. That means the filter can introduce a pure time shift without warping the shape of the waveform, which is exactly what you want when the output needs to still *look like* an ECG.
- **Alternative tested and rejected:** an equiripple FIR with unequal transition widths (1 Hz on the low edge, 10 Hz on the high edge) produced an unwanted gain peak in the 35–45 Hz band — right where muscle noise lives — so it was dropped in favour of the Kaiser design.

### Method 2 — IIR Filter Design

- **Design method:** Butterworth high-pass + low-pass cascade.
- **Final order:** 14 total (3 for the high-pass stage, 11 for the low-pass stage).
- **Implementation:** analyzed and filtered as **second-order sections (SOS)** for numerical stability, cross-checked against a direct-form implementation (maximum observed difference: ~2.8 × 10⁻⁷ mV — effectively floating-point noise).
- **Why a cascade instead of one band-pass filter:** a single band-pass Butterworth of equivalent order (order 20) was tested and rejected. Forcing one filter to handle both the narrow 35–45 Hz transition *and* the 1 Hz edge pushed the required order up and lengthened the transient response. The two-stage cascade settles to 99.9% of its final energy in **171 samples**, versus **478 samples** for the single band-pass design.
- **The catch — nonlinear phase:** the cascade's passband group delay is *not* constant. It varies from roughly **9.6 to 69.5 samples** across the passband (as high as ~126 samples right at 1 Hz, dropping to ~10 samples in the 10–20 Hz range). This single fact is the root cause of almost everything that goes wrong for the IIR filter later in the pipeline.

### Delay Alignment (Rev3 Rule)

Both filters introduce a processing delay that has to be corrected before any fair comparison is possible:

- The alignment shift for each filter is chosen by **minimizing mean RMSE against the clean reference on `XValid` only**, then frozen and applied unchanged to `XTest` — so no information from the test split ever leaks into the design.
- **FIR shift:** 192 samples — which, reassuringly, matches the filter's own theoretical linear-phase delay exactly.
- **IIR shift:** 8 samples — an *interior* RMSE minimum, not a theoretical value, because there is no single "correct" delay for a filter whose group delay isn't constant. A shift of 8 samples aligns the QRS band well; the slower waves remain slightly misaligned regardless of what shift is chosen. This is an inherent limitation of causal IIR filtering on a wide-bandwidth signal like an ECG — not a tuning mistake.

### Evaluation Methodology

- **SNR (dB):** `10·log10( Σt² / Σ(y − t)² )`, where `t` is the clean reference and `y` is the filtered output.
- **RMSE (mV):** `sqrt( mean((y − t)²) )`.
- Each signal has its window mean removed before scoring (both filters block DC, so comparing AC-coupled signals is the fair thing to do — this is stated explicitly so the metrics aren't misread).
- All metrics are computed on a **common window (samples 193–832, 640 samples)** that deliberately excludes the FIR's edge-effect region and the IIR's startup transient — identical boundaries for both filters, so neither gets an unfair head start.

## 📊 Results

All numbers below come directly from the pipeline's own run log (`SEDS_Output/Results/SEDS_log.txt`) and are measured, not estimated.

### Overall Performance (common window, mean over all test segments)

| Metric | Input (Noisy) | FIR | IIR |
|---|:---:|:---:|:---:|
| Mean SNR (dB) | 1.73 | **3.81** | -0.17 |
| Mean SNR gain (dB) | — | **+2.09** | -1.90 |
| Mean RMSE (mV) | 0.3008 | **0.2305** | 0.3440 |

### Filter Characteristics

| Characteristic | FIR | IIR |
|---|:---:|:---:|
| Order | 384 (385 taps) | 14 (3 + 11, cascaded) |
| Phase | Linear | Nonlinear |
| Group delay | Constant, 192 samples (0.640 s) | Varies, ~9.6–69.5 samples |
| Alignment shift used | 192 samples | 8 samples |
| Stopband attenuation achieved | 20 dB, with 1.0 dB margin | Exactly 20 dB, zero margin |
| Computational cost | 385 multiplies / output sample | 29 multiplies / output sample |

### Segment-Level Win Rate

- The **FIR filter produces a higher output SNR than the IIR filter in 95.4% of all test segments** — this isn't a narrow win on average, it's a consistent one.

### Per-Band Error (mean squared error, mV²)

| Frequency Band | Input (Noisy) | FIR | IIR |
|---|:---:|:---:|:---:|
| 1–5 Hz (inside the ECG band) | 0.058 | **0.051** | 0.112 |

This is the most telling number in the whole project: **the IIR filter leaves *more* error in the ECG's own frequency band than the unfiltered noisy input does.** That's not a stopband problem — the IIR comfortably meets its 20 dB attenuation target. It's **phase distortion**, and it's the direct, measurable consequence of the IIR's non-constant group delay discussed above.

### 🏆 Conclusion

**FIR is the better filter for this task.** It improves SNR and lowers RMSE at the pooled level across essentially the entire test set. The IIR filter's *only* real advantage is computational cost — at roughly 1/13th the multiplies per sample, it would be the clear choice in a hard real-time, resource-constrained setting. But for offline or near-real-time ECG denoising where signal fidelity matters more than compute budget, the constant group delay of the FIR filter — and the simple fact that one integer shift can realign its *entire* passband — makes it the right design choice here.

## 🖼 Generated Figures

All 14 figures are exported as JPG to `SEDS_Output/Figures/`:

| # | File | Contents |
|---|---|---|
| 01 | `fig01_time_domain_analysis.jpg` | Time-domain view of the noisy ECG vs. its clean reference |
| 02 | `fig02_frequency_domain_analysis.jpg` | Spectral analysis locating baseline wander, muscle noise, and the 50 Hz line |
| 03 | `fig03_cutoff_selection.jpg` | The ideal-gain grid used to justify the chosen filter cutoffs |
| 04 | `fig04_FIR_frequency_response.jpg` | FIR magnitude/phase response |
| 05 | `fig05_FIR_time_response.jpg` | FIR impulse/step response |
| 06 | `fig06_IIR_frequency_response.jpg` | IIR magnitude/phase response (cascade) |
| 07 | `fig07_IIR_time_response.jpg` | IIR impulse/step response |
| 08 | `fig08_IIR_pole_zero.jpg` | Pole-zero map of the IIR cascade |
| 09 | `fig09_FIR_vs_IIR_filter_responses.jpg` | Direct FIR vs. IIR frequency-response overlay |
| 10 | `fig10_delay_and_alignment.jpg` | Visualization of each filter's delay and the chosen alignment shift |
| 11 | `fig11_error_vs_time.jpg` | Instantaneous error curves for both filtered outputs |
| 12 | `fig12_output_Y_time_domain.jpg` | Final filtered output vs. clean reference, time domain |
| 13 | `fig13_output_Y_frequency_domain.jpg` | Final filtered output vs. clean reference, frequency domain |
| 14 | `fig14_performance_comparison.jpg` | Final side-by-side SNR/RMSE comparison summary |

## 🚀 Getting Started

### Prerequisites

- **MATLAB R2020a** or newer
- **Signal Processing Toolbox**

### 1. Clone the repository

```bash
git clone https://github.com/muhammadshoaib-ce/DSP-ECG-Denoising-System-SEDS-.git
cd DSP-ECG-Denoising-System-SEDS-
```

### 2. Download the dataset

The dataset (~420 MB) is **not** committed to this repo. Either download it directly:

```
https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip
```

...or fetch it programmatically from MATLAB:

```matlab
dataUrl = "https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip";
downloadFolder = pwd;                         % project root
zipFile = fullfile(downloadFolder, "PhysionetMITBIH.zip");
if ~isfile(zipFile)
    websave(zipFile, dataUrl);
    unzip(zipFile, downloadFolder);
end
```

Place it so the final layout looks like this (relative to the project root):

```
DSP-ECG-Denoising-System-SEDS-/
└── PhysionetMITBIH/
    └── PhysionetMITBIH/
        ├── ECG.mat
        ├── readme.txt
        └── license.txt
```

> The script also accepts `PhysionetMITBIH/ECG.mat` (one folder level less) as a fallback. If the file can't be found, `SEDS_main.m` stops with a clear error rather than failing silently.

### 3. Run the pipeline

```matlab
% From the project root:
SEDS_main
```

The script runs Parts 0–13 end to end. **Do not move `SEDS_main.m` into a subfolder** — it resolves the dataset path and writes all outputs relative to its own location.

### 4. Check the outputs

- Figures → `SEDS_Output/Figures/*.jpg`
- Tables & logs → `SEDS_Output/Results/`

## 📁 Project Structure

```
DSP-ECG-Denoising-System-SEDS-/
├── SEDS_main.m                          # Full pipeline — Parts 0 to 13, run from project root
├── docs/
│   ├── AI_CONTEXT.md                    # Ground rules & key facts for AI-assisted review/debugging
│   ├── DATASET.md                       # Dataset source, download instructions, folder layout, license
│   ├── DESIGN_DECISIONS.md              # Full rationale behind every filter/spec/alignment choice
│   ├── PROJECT_STATUS.md                # Completed / pending / measured results / proposed-but-rejected ideas
│   └── CEP-DSP-Fall-2026-*.pdf          # Official course CEP assignment brief
└── SEDS_Output/
    ├── Figures/                         # 14 JPG figures (see table above)
    └── Results/
        ├── band_error_table.csv         # Per-frequency-band error, FIR vs. IIR vs. input
        ├── comparison_table.csv         # Overall SNR / RMSE comparison
        ├── filter_table.csv             # Filter order, delay, cost, stopband margin per method
        ├── SEDS_comparison_tables.xlsx  # All comparison tables combined into one workbook
        ├── SEDS_log.txt                 # Full human-readable run log (source of every number above)
        └── SEDS_results.mat             # Raw MATLAB results for further analysis
```

## 🔧 Key Design Decisions

A full write-up of *why* each choice was made lives in [`docs/DESIGN_DECISIONS.md`](docs/DESIGN_DECISIONS.md). The highlights:

- **Data-split discipline.** Every design decision — cutoff selection, alignment shifts — comes from `XValid` alone. `XTest` is touched exactly once, at final evaluation, so there's no way for test data to have quietly influenced a design choice.
- **Cutoff at 1 Hz instead of the "ideal" 2 Hz.** The ideal-gain grid mathematically peaks near 2 Hz, but that metric doesn't account for the ECG's own low-frequency content. 1 Hz — the centre of the transition band — protects P- and T-wave morphology while still giving a positive ideal gain at every tested SNR level.
- **The 50 Hz powerline line is left untouched on purpose.** It measures 8.41 dB in the noisy signal and 12.08 dB in the *clean reference* — it's part of the ground truth, not noise. Filtering it out would make the output look artificially cleaner than the target it's being scored against.
- **FIR: Kaiser over equiripple.** Equiripple was tried first and rejected because its unequal transition bands produced a gain peak exactly where muscle noise lives.
- **IIR: cascade over a single band-pass filter.** A single order-20 Butterworth band-pass was rejected because it forced the narrow high-frequency transition's complexity onto the low-frequency edge too, nearly tripling the settling time.
- **Stopband attenuation deliberately kept at 20 dB.** Raising it to 30 dB was evaluated and rejected — it would have pushed the FIR order to ~490–500 and its group delay to ~245 samples, shrinking the usable evaluation window from 640 down to roughly 530 samples per segment, for a benefit that wouldn't materialize: the dominant residual error lives in the fixed 0.5–1.5 Hz transition band, which stopband depth doesn't touch.
- **`filtfilt` (zero-phase filtering) was deliberately not used.** It would eliminate the IIR's alignment problem entirely, but it's non-causal and explicitly out of scope — this CEP is about causal, realizable filtering, the kind you could actually run on a live signal.

## ⚠️ Known Limitations & Open Items

- The dataset's `readme.txt` doesn't state whether the train/validation/test split is **by patient** or **by segment**, and this hasn't been independently verified — worth checking before citing the split as patient-independent.
- A `lowpass.m` file has appeared as an editor tab during development. If it ends up committed inside the project folder, it will **shadow the Signal Processing Toolbox's own `lowpass` function** — needs to be confirmed as intentional (or removed) before it's treated as part of the repo.
- `SEDS_diag.m` has not yet been reviewed for standalone execution from the repository root.
- The Part 0 console log banner currently still prints **"Script revision 2"** even though the alignment logic has moved to Rev3 (selecting shifts on `XValid`). This is a two-line `fprintf` text fix with no effect on any result, but it's pending sign-off before being applied.

## 💡 Proposed Improvements (Evaluated, Not Applied)

- **Raising stopband attenuation (Astop) from 20 dB to 30 dB** — rejected. See the stopband bullet under [Design Decisions](#-key-design-decisions) above for the full cost/benefit reasoning.
- **Zero-phase filtering via `filtfilt`** — would remove the IIR's alignment problem outright, but is non-causal and therefore outside this CEP's causal-filtering scope.

## 🗺️ Roadmap

- [x] Dataset loading, verification, and structural integrity checks
- [x] Time- and frequency-domain noise analysis
- [x] Cutoff selection from measured spectra
- [x] FIR filter design (Kaiser window)
- [x] IIR filter design (Butterworth cascade)
- [x] Causal delay alignment (Rev3 rule)
- [x] SNR / RMSE evaluation on the common window
- [x] Comparative tables and all 14 figures
- [x] Results export (CSV, XLSX, MAT, log)
- [ ] Short technical report (methodology, findings, conclusions, references)
- [ ] Fix the Part 0 log banner text (revision 2 → revision 3), pending approval
- [ ] Review `SEDS_diag.m` for clean standalone execution from the repo root
- [ ] Resolve whether `lowpass.m` belongs in the committed project folder
- [ ] Final README/repository packaging pass

## 📝 Deliverables & Marking Criteria

Per the official CEP brief (total: 40 marks, weighted at 10% of the course):

| CLO | Description | Level | Marks |
|---|---|:---:|:---:|
| CLO-3 | Evaluate design problems related to frequency-selective processing and design FIR/IIR filters | C5 | 30 |
| CLO-4 | Demonstrate necessary tasks required in completion of project work, individually or as a team | A3 | 10 |

**Required deliverables:**

- [x] MATLAB code for Method 1 (FIR) and Method 2 (IIR)
- [x] A comparative table showing FIR vs. IIR performance
- [x] Results as JPG figures — time/frequency response of both designed filters, and time/frequency plots of the final filtered output
- [ ] A short written report with conclusions and references

> **Submission note:** Per the course brief, this CEP must be submitted in groups of exactly two students. Deadline: **7th December**.

## 📚 Dataset & Citations

This project is built entirely on the **PhysioNet MIT-BIH ECG Denoising Dataset**, which draws on:

1. Goldberger, A., et al. "PhysioBank, PhysioToolkit, and PhysioNet: Components of a new research resource for complex physiologic signals." *Circulation* 101(23): e215–e220 (2000).
2. Moody, G. B., and R. G. Mark. "The impact of the MIT-BIH Arrhythmia Database." *IEEE Engineering in Medicine and Biology* 20(3): 45–50 (2001). PMID: 11446209.
3. Moody, G. B., Muldrow, W. E., and Mark, R. G. "A noise stress test for arrhythmia detectors." *Computers in Cardiology* 11: 381–384 (1984).

**Source databases:**
- [MIT-BIH Arrhythmia Database](https://physionet.org/content/mitdb/1.0.0/)
- [MIT-BIH Noise Stress Test Database](https://physionet.org/content/nstdb/1.0.0/)

Dataset licensed under the **[Open Data Commons Attribution License (ODC-By) v1.0](https://opendatacommons.org/licenses/by/1-0/)**. Code in this repository is submitted as academic coursework for Bahria University's EEN-325 DSP course.

## 👤 Author

<div align="center">

**Muhammad Shoaib**
Computer Engineering Student, Bahria University Islamabad (BCE-4A)
Hardware Design Engineer Intern @ Oxeltech

[![GitHub](https://img.shields.io/badge/GitHub-muhammadshoaib--ce-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/muhammadshoaib-ce)

*Submitted as a two-student group CEP for EEN-325 Digital Signal Processing, Fall 2026, under Prof. Dr. Amina Jameel.*

</div>

---

<div align="center">

⭐ If this project helped you understand FIR vs. IIR trade-offs on a real biomedical signal, consider starring the repo!

</div>
