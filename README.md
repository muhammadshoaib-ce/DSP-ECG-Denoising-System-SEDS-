<a name="top"></a>

<div align="center">

# Simple ECG Denoising System (SEDS)

**FIR vs IIR band-pass denoising of real ECG signals in MATLAB**

![MATLAB](https://img.shields.io/badge/MATLAB-R2020a%2B-0076A8?style=for-the-badge&logo=mathworks&logoColor=white)
![Toolbox](https://img.shields.io/badge/Signal%20Processing%20Toolbox-required-4F46E5?style=for-the-badge)
![Course](https://img.shields.io/badge/EEN--325-Digital%20Signal%20Processing-7C3AED?style=for-the-badge)
![Dataset](https://img.shields.io/badge/PhysioNet-MIT--BIH-E53935?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen?style=for-the-badge)

**Complex Engineering Problem (CEP), Fall 2026**
Department of Computer Engineering, Bahria University Islamabad

</div>

<br>

<div align="center">

<img src="assets/seds_banner.png.png" alt="Simple ECG Denoising System" width="92%">

</div>

---

<details>
<summary><b>Table of Contents</b></summary>
<br>

- [Overview](#overview)
- [The Problem](#the-problem)
- [The Dataset](#the-dataset)
- [Pipeline](#pipeline)
- [Step 1: Understand the Signal](#step-1-understand-the-signal)
- [Step 2: Choose the Cutoff Frequencies](#step-2-choose-the-cutoff-frequencies)
- [Step 3: How the Filters Were Designed](#step-3-how-the-filters-were-designed)
- [Step 4: Final FIR Filter](#step-4-final-fir-filter)
- [Step 5: Final IIR Filter](#step-5-final-iir-filter)
- [Step 6: FIR vs IIR Side by Side](#step-6-fir-vs-iir-side-by-side)
- [Step 7: Remove the Filter Delay](#step-7-remove-the-filter-delay)
- [Step 8: Results](#step-8-results)
- [Why the FIR Wins](#why-the-fir-wins)
- [Conclusion](#conclusion)
- [Every Parameter and Why](#every-parameter-and-why)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
- [Limitations](#limitations)
- [Future Work](#future-work)
- [References](#references)
- [Author](#author)

</details>

---

## Overview

An ECG is a very small signal, only a few millivolts, so it picks up noise from breathing, muscle activity and electrode movement. This project builds a band-pass denoising system in MATLAB and uses it to answer one question: for this task, does a FIR filter or an IIR filter do the better job?

A 250th order FIR band-pass designed with a Blackman window is compared against a 3rd order IIR band-pass built as an Elliptic high-pass and low-pass cascade. Both filters use the same cutoff frequencies, run on the same noisy input, and are scored on the same evaluation window, which is what makes the comparison fair. The data is the PhysioNet MIT-BIH ECG Denoising dataset, where every noisy segment is paired with its matching clean version, so the error can be measured exactly instead of judged by eye.

Performance is reported as SNR and RMSE against that clean reference across all 2880 test segments at three input noise levels. The total error is then split into signal distortion and residual noise, which is what explains why one filter wins and the other does not.

> [!NOTE]
> Every number in this README comes from an actual MATLAB run and from the CSV files in `Results/Performance/`. Nothing is estimated. Run `Code/SEDS_main.m` and you will get the same values.

<div align="right"><a href="#top">Back to top</a></div>

---

## The Problem

| Noise source | Effect on the trace | Where it lives |
|---|---|---|
| **Baseline wander** | Breathing and body motion make the whole line drift | Below about 1 Hz |
| **Muscle artifact (EMG)** | Adds a rough, grassy texture | Spread across the band |
| **Electrode motion** | Sudden jumps when electrodes shift | Low frequency, high energy |

If this noise stays, the P wave, QRS complex and T wave become hard to read, and automatic heart rate or arrhythmia detection fails.

<div align="center">
<img src="Results/Figures/fig01_time_domain_analysis.jpg" alt="Noisy vs clean ECG" width="66%">
</div>

**Left:** the noisy signal (grey) drawn over the clean reference (blue), at the three test noise levels.
**Right:** the noise on its own, which is simply noisy minus clean.

At **-1 dB** the heartbeat is almost buried. At **+7 dB** the shape is visible but still rough. The filter has to turn the grey line into something close to the blue line.

### Why this is harder than it looks

The obvious idea is to cut the frequencies where the noise lives. The measured spectra show that this is not clean, because the ECG and the noise **share the low frequency band**. Any cutoff placed there throws away some heartbeat along with the noise. There is no perfect answer, only a best trade-off, and [Step 2](#step-2-choose-the-cutoff-frequencies) finds it by measurement instead of by guesswork.

<div align="right"><a href="#top">Back to top</a></div>

---

## The Dataset

**PhysioNet MIT-BIH ECG Denoising dataset**, packaged as `ECG.mat`. It takes real ECG from the MIT-BIH Arrhythmia Database and adds baseline wander, muscle artifact and electrode motion from the MIT-BIH Noise Stress Test Database.

| Property | Value |
|---|---|
| Sampling frequency | 300 Hz |
| Segment length | 1024 samples (3.41 s) |
| Split used | `XTest` (noisy) and `TTest` (clean) |
| Segments | **2880** |
| Measured input SNR levels | **-1, 3 and 7 dB** |
| Unique ECG recordings | 960, each repeated at all three noise levels |

> [!IMPORTANT]
> This project uses **only the XTest split**. The `XTrain` and `XValid` splits are not loaded. Filter parameters were tuned on XTest and also evaluated on XTest, so these results should be read as a controlled comparison between two filters on the same data, not as a generalisation test. See [Limitations](#limitations).

### Getting the dataset

The `.mat` file is not stored in this repository because of its size. Download it from the PhysioNet links in [References](#references) and place it here:

```
Dataset/PhysioNet_MITBIH/ECG.mat
```

<div align="right"><a href="#top">Back to top</a></div>

---

## Pipeline

`Code/SEDS_main.m` runs these stages in order, and the sections below follow the same order.

```
Step 1   Understand the signal        ->  fig01, fig02
Step 2   Choose the cutoffs           ->  fig03
Step 3   Design both filters          ->  D01 to D09, tuning_FIR, tuning_IIR
Step 4   Final FIR                    ->  fig04, fig05
Step 5   Final IIR                    ->  fig06, fig07, fig08
Step 6   Compare the two              ->  fig09
Step 7   Remove the delay             ->  fig10
Step 8   Measure and conclude         ->  fig11 to fig16
```

In a hurry? Read [The Problem](#the-problem), then jump to [Step 8](#step-8-results).

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 1: Understand the Signal

**Goal:** find out where the ECG lives and where the noise lives, before designing anything.

<div align="center">
<img src="Results/Figures/fig02_frequency_domain_analysis.jpg" alt="Frequency domain analysis" width="66%">
</div>

Reading the four panels:

- **Top left:** average power of the clean ECG (blue) and of the noise, across the whole band.
- **Top right:** the same view zoomed into the band that matters.
- **Bottom left:** clean power divided by noise power. Above the 0 dB line the ECG is stronger than the noise, below it the noise wins. This panel alone shows roughly where the passband should start and end.
- **Bottom right:** cumulative power, which answers how much of the signal has been collected by a given frequency.

Two findings come out of this stage, and both change the design.

**1. The ECG effectively ends well below the Nyquist limit.**
Almost all the clean ECG power sits at low frequency, so the low-pass edge can be placed safely below 50 Hz without losing anything useful.

**2. There is a 50 Hz mains line inside the clean reference itself.**

> [!WARNING]
> A 50 Hz notch filter is an almost automatic step in ECG processing. **Here it would be a mistake.** The script measures the 50 Hz peak and finds it strong in the **clean reference** and weak in the **noise**. Notching it out would remove something the reference still contains, which would make the measured error worse, not better. This project therefore uses **no notch** and simply keeps the low-pass edge below 50 Hz. This is a good example of why you measure the data before applying a standard recipe.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 2: Choose the Cutoff Frequencies

**Goal:** pick the low cutoff `fL` and the high cutoff `fH` using evidence, not guesswork.

### The method

The code sweeps a grid of `fL` and `fH` values. For each pair it computes the **ideal SNR gain**, which is the best improvement a perfect brick-wall band-pass filter could possibly deliver on this data. This sets a realistic ceiling before any real filter exists.

Three rules decide the winner:

| # | Rule | Reason |
|:--:|---|---|
| 1 | Highest mean ideal SNR gain | We want the best average result |
| 2 | Gain must be **positive at every level**, not just on average | A filter that helps noisy signals but damages clean ones is not acceptable |
| 3 | `fH + 5 Hz` must stay **below 50 Hz** | Keeps the mains line out of the transition band |

<div align="center">
<img src="Results/Figures/fig03_cutoff_selection.jpg" alt="Cutoff selection sweep" width="66%">
</div>

**Left:** ideal SNR gain as `fL` moves, with `fH` fixed at 40 Hz.
**Right:** ideal SNR gain as `fH` moves, with `fL` fixed at 1.5 Hz.
The black dashed line is the mean across all levels, and the black square marks the chosen value.

> ### Selected: `fL` = 1.5 Hz, `fH` = 40 Hz
> The ideal sweep gives the theoretical ceiling. The final pair was then confirmed by the **measured gain of the real filters** in `Code/Tuning/tune_fir.m` and `Code/Tuning/tune_iir.m`.

### Why these two numbers make physical sense

| Cutoff | Value | Justification |
|---|:--:|---|
| `fL` | **1.5 Hz** | Most of the noise energy is baseline wander below this point. Cutting here removes it while keeping the low frequency content that carries the P and T waves. Going higher starts eating the heartbeat. |
| `fH` | **40 Hz** | The ECG holds very little power above this point. 40 Hz keeps the QRS complex sharp and leaves a 10 Hz gap below the 50 Hz mains line. |

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 3: How the Filters Were Designed

This section is the honest design history. The final filters were not the first ones tried.

<div align="center">

| | |
|:--:|:--:|
| <img src="Results/Figures/Design_Process/D01_stage1_spec_designs.jpg" width="100%"><br>**D01** Initial designs driven by a strict specification | <img src="Results/Figures/Design_Process/D02_stage1_problem.jpg" width="100%"><br>**D02** The problem those designs ran into |
| <img src="Results/Figures/Design_Process/D03_stage2_elliptic.jpg" width="100%"><br>**D03** Moving the IIR to an Elliptic cascade | <img src="Results/Figures/Design_Process/D04_FIR_window_order_sweep.jpg" width="100%"><br>**D04** FIR window and order sweep |
| <img src="Results/Figures/Design_Process/D05_IIR_order_sweep.jpg" width="100%"><br>**D05** IIR high-pass and low-pass order sweep | <img src="Results/Figures/Design_Process/D06_IIR_family_comparison.jpg" width="100%"><br>**D06** Butterworth vs Chebyshev vs Elliptic |
| <img src="Results/Figures/Design_Process/D07_cutoff_sweep_real_filters.jpg" width="100%"><br>**D07** Cutoff sweep using the real filters | <img src="Results/Figures/Design_Process/D08_initial_vs_final_responses.jpg" width="100%"><br>**D08** Initial vs final responses |

<br>

<img src="Results/Figures/Design_Process/D09_design_evolution.jpg" width="49%">

**D09** Design evolution, first attempt to final

</div>

### The parameter search

Two scripts search a grid of design choices, score every candidate on the same evaluation window as the main script, and rank them by mean SNR gain.

<div align="center">

| FIR search | IIR search |
|:--:|:--:|
| <img src="Results/Figures/tuning_FIR.jpg" width="100%"> | <img src="Results/Figures/tuning_IIR.jpg" width="100%"> |
| `Code/Tuning/tune_fir.m` | `Code/Tuning/tune_iir.m` |
| 240 candidates | 1008 candidates |

</div>

| Script | What it varies | Output |
|---|---|---|
| `tune_fir.m` | Window (Rectangular, Hamming, Hann, Blackman, Kaiser), order (250, 390), `fL`, `fH` | `Results/Performance/fir_tuning_results.csv` |
| `tune_iir.m` | Family (Butterworth, Chebyshev I, Chebyshev II, Elliptic), high-pass order, low-pass order, `fL`, `fH` | `Results/Performance/iir_tuning_results.csv` |

**What the search selected:**

| | Winner | Measured mean gain in the sweep |
|---|---|:--:|
| FIR | Blackman window, order 250, 1.5 / 40 Hz | 2.88 dB |
| IIR | Elliptic, high-pass 1 + low-pass 2, 1.5 / 40 Hz | 1.29 dB |

The Blackman window was chosen over Kaiser because it scored higher on the measured data. The Elliptic family was chosen because it reaches the same response with the lowest order of all the classical types, and in the sweep it was effectively tied with the best alternative while keeping a shorter start-up transient.

> [!NOTE]
> These two scripts only explore. The final design is re-run from scratch inside `SEDS_main.m`, so the published results never depend on a tuning run.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 4: Final FIR Filter

### Why an FIR filter

| Property | What it means here |
|---|---|
| **Linear phase is possible** | Symmetric coefficients delay every frequency by the same amount, so the wave shape survives. For an ECG, shape is the diagnosis. |
| **Always stable** | No feedback path, so there are no poles that can go unstable. |
| **High order needed** | Sharp edges cost many taps, which costs computation. |

### Why the Blackman window

| Window | Why not used |
|---|---|
| Rectangular | Severe Gibbs ringing, poor stopband |
| Hamming / Hann | Usable, but scored lower on the measured data |
| Kaiser | Tunable through `beta`, but scored lower here than Blackman |
| **Blackman** | **Highest measured SNR gain in the sweep, with a very deep upper stopband.** |

### Measured characteristics

| Property | Value |
|---|---|
| Design | `fir1` with a Blackman window, band-pass |
| Order | **250** (251 taps) |
| Design cutoffs | 1.5 Hz and 40 Hz |
| Measured -3 dB band | 2.12 Hz to 39.4 Hz |
| Passband ripple | 2.543 dB |
| Attenuation, low stopband | 11.36 dB |
| Attenuation, high stopband | 76.5 dB |
| Linear phase | **Yes** |
| Group delay | **125 samples (0.417 s), constant** |
| Multiplications per sample | 251 |

<div align="center">
<img src="Results/Figures/fig04_FIR_frequency_response.jpg" alt="FIR frequency response" width="66%">
</div>

The bottom right panel is the important one. **The group delay is a flat horizontal line at 125 samples.** Every frequency is delayed by exactly the same amount. That is linear phase, and it is the reason this filter preserves the ECG shape.

<div align="center">
<img src="Results/Figures/fig05_FIR_time_response.jpg" alt="FIR impulse and step response" width="59%">
</div>

**Top:** the impulse response `h[n]`, **perfectly symmetric around sample 125**, which is simply 250 / 2. Symmetry in time is exactly what produces linear phase in frequency.
**Bottom:** the step response.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 5: Final IIR Filter

### Why an IIR filter

| Property | What it means here |
|---|---|
| **Very low order** | Feedback reaches a similar response with a fraction of the coefficients |
| **Cheap to run** | Far fewer multiplications per sample, which matters on real hardware |
| **Cannot have linear phase** | Different frequencies are delayed by different amounts, which distorts shape |
| **Can be unstable** | Poles must stay inside the unit circle, so stability has to be checked |

### Why Elliptic, and why a cascade

An Elliptic filter allows ripple in both the passband and the stopband. In exchange it meets a given specification with the **lowest order of all the classical types**. Since some ripple is acceptable here, that ripple is better spent than wasted.

The filter is built as a **high-pass followed by a low-pass** rather than a single band-pass design. A single band-pass needs a much higher order and takes far longer to settle, and a segment is only 1024 samples long. A filter that spends hundreds of samples on its own start-up transient wastes a large part of every segment.

It is also converted into **second order sections** (`zp2sos`, `sosfilt`) instead of direct form. A direct-form filter is numerically fragile, and small rounding errors in the coefficients can push poles outside the unit circle.

### Measured characteristics

| Property | Value |
|---|---|
| Design | `ellip` high-pass (order 1) + `ellip` low-pass (order 2) |
| Total order | **3** |
| Per-section ripple / attenuation | 0.45 dB / 21 dB |
| Design cutoffs | 1.5 Hz and 40 Hz |
| Measured -3 dB band | 0.56 Hz to 52.6 Hz |
| Passband ripple | 0.65 dB |
| Attenuation, low stopband | 2.02 dB |
| Attenuation, high stopband | 1.15 dB |
| Linear phase | **No** |
| Passband group delay | **1.2 to 5.4 samples (varies with frequency)** |
| Multiplications per sample | **10** |

<div align="center">
<img src="Results/Figures/fig06_IIR_frequency_response.jpg" alt="IIR frequency response" width="66%">
</div>

Look at the bottom right panel and compare it with the FIR version. **The group delay is not a flat line.** A low frequency component and a high frequency component leave this filter at different times, so the shape of the wave gets smeared. This single panel predicts the final result of the whole project.

<div align="center">
<img src="Results/Figures/fig07_IIR_time_response.jpg" alt="IIR impulse and step response" width="59%">
</div>

The impulse response is **not symmetric**, which confirms there is no linear phase. The red dashed line marks where 99.9% of the energy has been delivered. Everything before that point is the start-up transient, and [Step 7](#step-7-remove-the-filter-delay) makes sure it is excluded from the scoring.

### Stability proof

<div align="center">
<img src="Results/Figures/fig08_IIR_pole_zero.jpg" alt="IIR pole zero plot" width="59%">
</div>

**Left:** all poles and zeros. Every pole sits inside the unit circle, so the filter is stable. The script checks this automatically and stops with an error if any pole radius reaches 1.

**Right:** zoom near `z = 1`. The high-pass pole sits very close to the unit circle. This is normal and necessary. Cutting at 1.5 Hz when the sample rate is 300 Hz is a very narrow cut near DC, and a narrow cut near DC requires a pole very close to `z = 1`. It is also exactly why an IIR high-pass has a longer start-up transient than its order suggests.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 6: FIR vs IIR Side by Side

<div align="center">
<img src="Results/Figures/fig09_FIR_vs_IIR_comparison.jpg" alt="FIR vs IIR comparison" width="66%">
</div>

**Top panels:** both magnitude responses drawn together. They cover the same band, which is the point. Both filters are asked to do the same job.

**Bottom panel:** group delay. Here they are nothing alike. The FIR is a flat line. The IIR varies across the band. **This is the main difference between the two filters, and it decides everything.**

| | **FIR (Blackman)** | **IIR (Elliptic)** |
|---|:--:|:--:|
| Order | 250 | **3** |
| Multiplications per sample | 251 | **10** |
| Measured -3 dB band | 2.12 to 39.4 Hz | 0.56 to 52.6 Hz |
| Passband ripple | 2.543 dB | **0.65 dB** |
| Attenuation, low / high | 11.36 / **76.5 dB** | 2.02 / 1.15 dB |
| Phase | **Linear** | Not linear |
| Group delay | **Constant, 125 samples** | Varies, 1.2 to 5.4 |
| Delay removable exactly | **Yes** | No |
| Stability | Always stable | Stable, needs checking |

The IIR filter is about **25 times cheaper to run**. The FIR filter has a far sharper transition and a much deeper high stopband. Which matters more is answered by the measurements, not by opinion.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 7: Remove the Filter Delay

**Goal:** make sure the comparison is not sabotaged by timing.

This step is easy to skip and would ruin everything. **Every filter delays its output.** If a delayed output is compared against the clean reference sample by sample, the error is huge even when the filtering itself was perfect.

<div align="center">
<img src="Results/Figures/fig10_delay_and_alignment.jpg" alt="Delay removal and alignment" width="66%">
</div>

| Filter | Shift applied | How it was found |
|---|:--:|---|
| **FIR** | **125 samples** | Known exactly in advance. A symmetric FIR of order N always delays by N/2, so 250 / 2 = 125. The code searched anyway and confirmed that 125 really is the lowest-RMSE shift. Theory and measurement agree. |
| **IIR** | **1 sample** | No single correct value exists, because the delay changes with frequency. The code searches for the shift that gives the lowest mean RMSE and uses it. |

**Top row:** the FIR raw output (orange) is visibly late. After shifting back by 125 it lands on the clean reference.
**Middle row:** the same for the IIR, plus its shift search curve.
**Bottom panel:** RMS error against time, averaged over all segments. The error is high at the start while the filters settle, then drops and stays flat. The two dashed lines mark the evaluation window.

> ### Evaluation window
> The window starts **after both filters have fully settled**, so no start-up transient leaks into the scores, and it is **identical for both filters**. Same window, same segments, same data. The exact sample range is printed in the console on every run.

<div align="right"><a href="#top">Back to top</a></div>

---

## Step 8: Results

All numbers below are measured on all **2880 XTest segments**.

### How the metrics are computed

The mean is removed from both signals first, so that a DC offset cannot pollute the result.

```
SNR (dB)  = 10 * log10( sum(clean^2) / sum(error^2) )     higher is better
RMSE (mV) = sqrt( mean( error^2 ) )                        lower is better
```

### The numbers

| Input level | SNR in | SNR FIR | SNR IIR | **Gain FIR** | **Gain IIR** | RMSE in | RMSE FIR | RMSE IIR | FIR better |
|---|:--:|:--:|:--:|:--:|:--:|:--:|:--:|:--:|:--:|
| -1 dB | -2.58 | 1.95 | -0.31 | **+4.53** | +2.27 | 0.4627 | **0.2733** | 0.3589 | 95.3% |
| 3 dB | 1.42 | 4.82 | 3.11 | **+3.40** | +1.69 | 0.2919 | **0.1944** | 0.2396 | 87.2% |
| 7 dB | 5.42 | 7.05 | 6.05 | **+1.63** | +0.63 | 0.1842 | **0.1499** | 0.1690 | 72.8% |
| **All** | **1.42** | **4.61** | **2.95** | **+3.19** | **+1.53** | **0.3129** | **0.2059** | **0.2558** | **85.1%** |

SNR in dB, RMSE in mV. Source: [`Results/Performance/comparison_table.csv`](Results/Performance/comparison_table.csv)

<div align="center">
<img src="Results/Figures/fig16_performance_comparison.jpg" alt="Performance comparison bar charts" width="66%">
</div>

Both filters improve the signal at every noise level. The FIR gain is larger at every level, and the advantage is biggest where the input is worst.

### What the output looks like

<div align="center">
<img src="Results/Figures/fig14_output_Y_time_domain.jpg" alt="Final filtered output in time domain" width="78%">
</div>

Noisy (grey), clean reference (blue), FIR output (red) and IIR output (green), on the same axis for the three test noise levels.

<div align="center">

| Input SNR -1 dB | Input SNR 3 dB | Input SNR 7 dB |
|:--:|:--:|:--:|
| <img src="Results/Figures/fig11_output_Y_time_SNR_-1dB.jpg" width="100%"> | <img src="Results/Figures/fig12_output_Y_time_SNR_3dB.jpg" width="100%"> | <img src="Results/Figures/fig13_output_Y_time_SNR_7dB.jpg" width="100%"> |

</div>

Each figure stacks the noisy input, the clean reference, the FIR output and the IIR output for one segment, with its own SNR and RMSE printed in the panel titles.

### Frequency view of the same result

<div align="center">
<img src="Results/Figures/fig15_output_Y_frequency_domain.jpg" alt="Output frequency domain and error spectrum" width="66%">
</div>

**Left column:** output spectra. Both filters suppress the low frequency noise.
**Right column:** the error spectrum, which is output minus clean. This shows exactly which frequencies each filter got wrong.

<div align="right"><a href="#top">Back to top</a></div>

---

## Why the FIR Wins

Reporting the SNR alone would hide the reason, so the total error is split into two separate parts:

- **Distortion** is how much the filter damaged the clean ECG itself, measured by passing the clean reference through the filter.
- **Residual noise** is how much of the original noise survived.

| Input level | Distortion FIR | Distortion IIR | Residual noise FIR | Residual noise IIR |
|---|:--:|:--:|:--:|:--:|
| -1 dB | 0.1050 | **0.0891** | **0.2448** | 0.3437 |
| 3 dB | 0.1050 | **0.0891** | **0.1544** | 0.2169 |
| 7 dB | 0.1050 | **0.0891** | **0.0974** | 0.1368 |
| **All** | 0.1050 | **0.0891** | **0.1656** | 0.2325 |

All values in mV. Bold marks the better of each pair.

Read the two halves separately and the story becomes clear.

**1. The IIR filter is actually gentler on the signal.**
0.0891 mV of distortion against the FIR's 0.1050 mV. Its passband is wider, so it leaves more of the clean ECG untouched.

**2. But it leaves far more noise behind.**
0.2325 mV of residual noise against the FIR's 0.1656 mV, at every single level. Its stopband attenuation is only around 1 to 2 dB, against the FIR's 11.36 dB low and 76.5 dB high. It simply does not cut enough.

**3. Distortion is a fixed cost that does not depend on the noise level.**
Look at the distortion columns: 0.1050 and 0.0891 at every level, unchanged. The filter damages the signal by the same amount whether the input was noisy or clean.

**4. Noise rejection is what decides the winner here.**
The FIR pays slightly more distortion and gets much better noise rejection in return. That trade is worth it at every level, which is why the FIR wins on both SNR and RMSE.

**5. The margin shrinks as the input gets cleaner.**
At -1 dB the FIR is better in 95.3% of segments. At 7 dB it is 72.8%. There is less noise left to remove, so the FIR's advantage matters less and its slightly higher distortion starts to count.

> So the FIR does **not** win by being gentler. It wins because **its sharper transition and deeper stopband remove far more noise**, and the extra distortion it pays for that is small by comparison.

<div align="right"><a href="#top">Back to top</a></div>

---

## Conclusion

| Criterion | Winner |
|---|---|
| Mean SNR gain | **FIR** (+3.19 dB vs +1.53 dB) |
| Mean RMSE | **FIR** (0.2059 mV vs 0.2558 mV) |
| Consistency across segments | **FIR** (higher SNR in 85.1% of 2880 segments) |
| Signal preservation (distortion) | IIR (0.0891 mV vs 0.1050 mV) |
| Noise rejection | **FIR** (0.1656 mV vs 0.2325 mV residual) |
| Phase linearity | **FIR** (constant 125 sample delay) |
| Computational cost | IIR (10 multiplications per sample vs 251) |

**For this ECG denoising task the FIR filter is the better choice.** It wins on both required metrics, SNR and RMSE, at every noise level, and its linear phase means the delay can be removed exactly.

**The IIR filter is not useless.** It is about 25 times cheaper per sample and it distorts the waveform less. On a low power wearable device where computation is the limit and some residual noise is acceptable, a higher order IIR design would be worth revisiting.

<div align="right"><a href="#top">Back to top</a></div>

---

## Every Parameter and Why

| Parameter | Value | Reason |
|---|:--:|---|
| `fs` | 300 Hz | Fixed by the dataset |
| `fL` | 1.5 Hz | Removes baseline wander while keeping the P and T waves |
| `fH` | 40 Hz | Keeps the QRS sharp and stays clear of the 50 Hz mains line |
| `firOrder` | 250 | Highest measured SNR gain in the window and order sweep. Even, so the delay is an exact integer, 125 |
| `iirHpOrder` | 1 | Lowest order that still cuts the baseline wander, which keeps the start-up transient short |
| `iirLpOrder` | 2 | Enough rolloff above 40 Hz at minimal cost |
| `iirRipple` | 0.45 dB | Per section, so the two sections together stay under about 1 dB |
| `iirAtten` | 21 dB | Per section. 21 dB is a power reduction of over 100 times |
| `mainsFreq` | 50 Hz | Used to detect the mains line, not to notch it |
| `nfft` | 4096 | Frequency resolution of about 0.07 Hz for the PSD |
| `maxIirShift` | 60 | Upper limit of the alignment search |
| `askSegments` | `true` | Shows the popup that selects which segments are plotted |

<div align="right"><a href="#top">Back to top</a></div>

---

## Repository Structure

```
DSP-ECG-Denoising-System-SEDS/
|
|-- Code/
|   |-- SEDS_main.m                 <- run this, the complete pipeline
|   `-- Tuning/
|       |-- tune_fir.m              exploration only, not needed to reproduce
|       `-- tune_iir.m              exploration only, not needed to reproduce
|
|-- Dataset/
|   `-- PhysioNet_MITBIH/
|       |-- ECG.mat                 <- download separately, see References
|       |-- readme.txt
|       `-- license.txt
|
|-- Results/
|   |-- Figures/
|   |   |-- fig01 ... fig16         main pipeline figures
|   |   |-- tuning_FIR.jpg
|   |   |-- tuning_IIR.jpg
|   |   `-- Design_Process/
|   |       `-- D01 ... D09         filter design history
|   `-- Performance/
|       |-- comparison_table.csv        SNR and RMSE per noise level
|       |-- filter_characteristics.csv  measured filter properties
|       |-- fir_tuning_results.csv      240 FIR candidates ranked
|       `-- iir_tuning_results.csv      1008 IIR candidates ranked
|
|-- docs/
|   |-- SEDS_CEP_Report.pdf         project report
|   `-- CEP DSP.pdf                 assignment brief
|
|-- assets/                         README images
`-- README.md
```

| File | Purpose | Needed to reproduce the results? |
|---|---|:--:|
| `Code/SEDS_main.m` | **Run this.** Full pipeline, all figures, all tables | **Yes** |
| `Code/Tuning/tune_fir.m` | FIR parameter search | No |
| `Code/Tuning/tune_iir.m` | IIR parameter search | No |

<div align="right"><a href="#top">Back to top</a></div>

---

## Getting Started

### Requirements

- MATLAB **R2020a** or newer
- **Signal Processing Toolbox**

### Steps

**1. Clone the repository**

```bash
git clone https://github.com/muhammadshoaib-ce/DSP-ECG-Denoising-System-SEDS-.git
```

**2. Add the dataset**

Download `ECG.mat` (see [References](#references)) and place it here:

```
Dataset/PhysioNet_MITBIH/ECG.mat
```

The script uses relative paths, so the project folder can be moved or renamed. If the file is missing it stops with a clear error message instead of failing silently.

**3. Run the main script**

```matlab
run('Code/SEDS_main.m')
```

**4. Choose which segments to plot**

A popup appears with one slider per noise level.

<div align="center">
<img src="assets/segment_selection_popup.png" alt="Segment selection popup" width="46%">
</div>

Pick any segment inside each range, or press OK to accept the defaults. To skip the popup entirely, set `askSegments = false` in the Parameters section.

> [!NOTE]
> The selection changes **only which segments are drawn**. Every SNR value, RMSE value, table and CSV is computed over all 2880 segments, so the results cannot change. Segments `n`, `n + 960` and `n + 1920` are the **same ECG at three different noise levels**.

**5. Collect the output**

| Location | Contents |
|---|---|
| `Results/Figures/` | 16 JPG figures |
| `Results/Performance/` | `comparison_table.csv` and `filter_characteristics.csv` |
| Command Window | Dataset summary, signal analysis, cutoff analysis, filter properties, alignment, results table and conclusion |

<div align="right"><a href="#top">Back to top</a></div>

---

## Limitations

Stated openly, because they affect how the results should be read.

1. **Parameters were tuned and evaluated on the same split.** Both tuning scripts search on `XTest`, and the final results are also measured on `XTest`. The comparison between FIR and IIR is fair, because both filters got the same treatment, but the absolute gain figures are likely optimistic for unseen data.
2. **Only the XTest split is used.** `XTrain` and `XValid` are present in `ECG.mat` but are not loaded by `SEDS_main.m`.
3. **Causal filtering only.** `filter` and `sosfilt` are used instead of `filtfilt`, to match what was covered in the course labs. Zero-phase filtering would remove the IIR phase problem completely, but it is not causal and cannot run in real time.
4. **The IIR is deliberately low order.** Order 3 keeps the start-up transient short inside a 1024 sample segment, but it also limits the stopband attenuation to only a few dB. A higher order IIR would close much of the gap.
5. **No 50 Hz notch.** This is correct for this dataset, because the mains line is part of the clean reference, but it would be wrong for raw clinical recordings.
6. **Fixed sampling rate.** Everything assumes 300 Hz, as packaged in `ECG.mat`.

<div align="right"><a href="#top">Back to top</a></div>

---

## Future Work

- Score the final design on `XTrain` and `XValid` to measure how well it generalises
- Compare causal filtering against `filtfilt` to isolate the phase effect
- Sweep higher IIR orders with a longer evaluation window to test the cost and quality trade-off
- Add a per noise type breakdown (baseline wander, muscle artifact, electrode motion)
- Add a wavelet or adaptive filter as a third method

<div align="right"><a href="#top">Back to top</a></div>

---

## References

1. Moody G.B., Mark R.G. **The impact of the MIT-BIH Arrhythmia Database.** IEEE Engineering in Medicine and Biology, 20(3):45-50, 2001. https://physionet.org/content/mitdb/1.0.0/
2. Moody G.B., Muldrow W.E., Mark R.G. **A noise stress test for arrhythmia detectors.** Computers in Cardiology, 11:381-384, 1984. https://physionet.org/content/nstdb/1.0.0/
3. Goldberger A.L. et al. **PhysioBank, PhysioToolkit, and PhysioNet.** Circulation, 101(23):e215-e220, 2000. https://physionet.org/
4. Proakis J.G., Manolakis D.G. **Digital Signal Processing: Principles, Algorithms and Applications.** 4th edition, Pearson, 2007.
5. Oppenheim A.V., Schafer R.W. **Discrete-Time Signal Processing.** 3rd edition, Pearson, 2010.
6. MathWorks. **Signal Processing Toolbox documentation.** https://www.mathworks.com/help/signal/

<div align="right"><a href="#top">Back to top</a></div>

---

## Author

<div align="center">

**Muhammad Shoaib**
Computer Engineering, Bahria University Islamabad
Digital Signal Processing (EEN-325), Complex Engineering Problem, Fall 2026

[![GitHub](https://img.shields.io/badge/GitHub-muhammadshoaib--ce-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/muhammadshoaib-ce)

**Related project:** [LTI Based Image Noise Reduction](https://github.com/muhammadshoaib-ce/lti-based-image-noise-reduction)

</div>

---

<div align="center">

This project is academic coursework and is **not a medical device**.
Do not use it for diagnosis or any clinical purpose.

<sub>If this repository helped you, a star is appreciated.</sub>

<a href="#top">Back to top</a>

</div>
