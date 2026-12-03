<a name="top"></a>
<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:0F2027,50:203A43,100:2C5364&height=220&section=header&text=Simple%20ECG%20Denoising%20System&fontSize=38&fontColor=FFFFFF&fontAlignY=35&desc=FIR%20vs%20IIR%20%7C%20MATLAB%20%7C%20Digital%20Signal%20Processing%20CEP&descAlignY=55&descSize=16&animation=fadeIn" width="100%"/>

<img src="https://readme-typing-svg.demolab.com/?font=Fira+Code&weight=600&size=20&pause=1200&color=2C5364&center=true&vCenter=true&width=700&lines=FIR+Kaiser+Window+vs+IIR+Elliptic;Real+PhysioNet+MIT-BIH+ECG+Data;Evaluated+on+2880+Unseen+Segments;Result%3A+FIR+wins+by+%2B2.07+dB" alt="Typing SVG"/>

<br/>

![MATLAB](https://img.shields.io/badge/-MATLAB-0076A8?style=for-the-badge&logo=mathworks&logoColor=white)
![Signal Processing](https://img.shields.io/badge/-Signal_Processing_Toolbox-4F46E5?style=for-the-badge)
![Course](https://img.shields.io/badge/EEN--325-Digital%20Signal%20Processing-7C3AED?style=for-the-badge)
![Dataset](https://img.shields.io/badge/-PhysioNet%20MIT--BIH-E53935?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen?style=for-the-badge)

<a href="#-overview"><img src="https://img.shields.io/badge/📖%20Overview-2C5364?style=for-the-badge"/></a>
<a href="#-the-problem"><img src="https://img.shields.io/badge/🫀%20The%20Problem-2C5364?style=for-the-badge"/></a>
<a href="#-step-2-choose-the-cutoff-frequencies"><img src="https://img.shields.io/badge/🎯%20Why%20These%20Cutoffs-2C5364?style=for-the-badge"/></a>
<a href="#-step-8-the-results"><img src="https://img.shields.io/badge/📊%20Results-2C5364?style=for-the-badge"/></a>
<a href="#-getting-started"><img src="https://img.shields.io/badge/🚀%20Get%20Started-2C5364?style=for-the-badge"/></a>

<br/><br/>

<img src="Results/Figures/fig09_FIR_vs_IIR_comparison.jpg" alt="FIR vs IIR comparison" width="100%">

**Course:** Digital Signal Processing (EEN-325) · **Semester:** 5th · **Session:** Fall 2026
**Department of Computer Engineering, Bahria University Islamabad**

</div>

<br/>

<details>
<summary><b>📑 Table of Contents</b> (click to expand)</summary>
<br/>

- [📖 Overview](#-overview)
- [🫀 The Problem](#-the-problem)
- [🧭 How to Read This README](#-how-to-read-this-readme)
- [🔬 Step 1: Understand the Signal](#-step-1-understand-the-signal)
- [🎯 Step 2: Choose the Cutoff Frequencies](#-step-2-choose-the-cutoff-frequencies)
- [📋 Step 3: Write One Common Specification](#-step-3-write-one-common-specification)
- [🅰️ Step 4: Design the FIR Filter](#️-step-4-design-the-fir-filter)
- [🅱️ Step 5: Design the IIR Filter](#️-step-5-design-the-iir-filter)
- [⚖️ Step 6: Compare the Two Filters](#️-step-6-compare-the-two-filters)
- [⏱️ Step 7: Remove the Delay](#️-step-7-remove-the-delay)
- [📊 Step 8: The Results](#-step-8-the-results)
- [🏆 Conclusion](#-conclusion)
- [🎛️ Every Parameter and Why](#️-every-parameter-and-why)
- [🗂️ Repository Structure](#️-repository-structure)
- [🚀 Getting Started](#-getting-started)
- [🖥️ Sample Console Output](#️-sample-console-output)
- [💡 Key Learnings](#-key-learnings)
- [⚠️ Limitations](#️-limitations)
- [🔮 Future Improvements](#-future-improvements)
- [📚 References](#-references)
- [👤 Author](#-author)

</details>

---

## 📖 Overview

This project takes **real ECG recordings corrupted with real noise**, cleans them with two different digital filters, and then proves with measured numbers which filter does the better job.

The two filters are:

| | Filter | Design method |
|---|---|---|
| 🅰️ | **FIR** (Finite Impulse Response) | Kaiser window |
| 🅱️ | **IIR** (Infinite Impulse Response) | Elliptic, high-pass followed by low-pass |

Both filters are designed to meet the **exact same specification** and are applied to the **exact same noisy signals**. That is what makes the comparison fair. Neither filter gets an easier job than the other.

The data comes from the **PhysioNet MIT-BIH ECG Denoising dataset**, which pairs every noisy ECG segment with its matching clean version. Because the clean reference is known, the error can be measured exactly instead of being judged by eye.

> [!NOTE]
> **Every number in this README comes from an actual MATLAB run.** Nothing is estimated or copied from a textbook. Run `Code/SEDS_main.m` yourself and you will get the same values.

**The short answer:** the FIR filter wins. It gives **+2.07 dB** average SNR gain against the IIR filter's **-0.47 dB**, and it has higher output SNR in **86.0%** of 2880 test segments. The reason is explained in [Step 8](#-step-8-the-results), and it is more interesting than "one filter is just better".

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🫀 The Problem

An ECG records the electrical activity of the heart. The signal is tiny, only a few millivolts, so it picks up noise very easily.

| Noise source | What it does to the trace | Where it lives in frequency |
|---|---|---|
| 🌊 **Baseline wander** | Breathing and body movement make the whole line drift up and down | Below 1 Hz |
| 💪 **Muscle artifact (EMG)** | Muscle activity adds a rough, grassy texture | Spread across the band |
| ⚡ **Electrode motion** | Electrodes shifting on the skin cause sudden jumps | Low frequency, very high energy |

If this noise is not removed, the P wave, QRS complex and T wave become hard to read, and automatic heart rate or arrhythmia detection fails.

### You can see the problem here

<div align="center">
<img src="Results/Figures/fig01_time_domain_analysis.jpg" alt="Noisy vs clean ECG at five noise levels" width="100%">
</div>

**Left column:** the noisy signal (grey) drawn on top of the clean reference (blue), at five different noise levels.
**Right column:** the noise on its own, which is just noisy minus clean.

Look at the top row. At **-2.5 dB** the heartbeat is almost buried. Look at the bottom row. At **+7.5 dB** the shape is visible but still rough. The job of the filter is to turn the top row into something closer to the blue line.

### Why this is harder than it looks

The obvious idea is "the noise is at different frequencies, so just cut those frequencies away". The measured data says it is not that simple:

| Band (Hz) | Clean ECG power | Noise power | Verdict |
|---|---|---|---|
| **0 to 1** | 11.5% | **51.0%** | ✅ Easy win, cut this |
| **1 to 5** | **49.8%** | 39.3% | ⚠️ The hard part, both live here |
| **5 to 15** | 31.1% | 8.0% | ✅ Keep this |
| **15 to 40** | 7.4% | 1.5% | ✅ Keep this |
| **40 to 150** | 0.2% | 0.2% | ✅ Nothing to lose, cut this |

Half of the noise sits below 1 Hz, which is good news. But **half of the ECG sits in the 1 to 5 Hz band where the noise is also strong**. Any cutoff you pick there throws away some heartbeat along with the noise. There is no perfect answer, only a best trade-off, and [Step 2](#-step-2-choose-the-cutoff-frequencies) finds it by measurement.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🧭 How to Read This README

The script `Code/SEDS_main.m` runs **eight stages** in order. The sections below follow those same stages, in the same order, with the figure each stage produces.

```
Step 1  Understand the signal      →  fig01, fig02
Step 2  Choose the cutoffs         →  fig03
Step 3  Write the specification    →  (text only)
Step 4  Design the FIR             →  fig04, fig05
Step 5  Design the IIR             →  fig06, fig07, fig08
Step 6  Compare the two            →  fig09
Step 7  Remove the delay           →  fig10
Step 8  Measure and conclude       →  fig11, fig12, fig13, fig14
```

If you only have two minutes, read [The Problem](#-the-problem), then jump straight to [Step 8](#-step-8-the-results).

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🔬 Step 1: Understand the Signal

**Goal:** find out exactly where the ECG lives and where the noise lives, before designing anything.

### The dataset

| Split | Variables | Segments | Noise levels | Used for |
|---|---|---|---|---|
| Train | `XTrain` / `TTrain` | 38,400 | 5 levels | Reserved, not used by the pipeline |
| **Validation** | `XValid` / `TValid` | **4,800** | -2.5, 0, 2.5, 5, 7.5 dB | 🔧 **Design** work |
| **Test** | `XTest` / `TTest` | **2,880** | -1, 3, 7 dB | 📊 **Final scoring only** |

Every segment is **1024 samples at 300 Hz**, which is 3.41 seconds of ECG. In each pair, `X` is the noisy signal and `T` is the clean reference.

> [!IMPORTANT]
> Every design decision (cutoffs, filter order, delay shift) is made on **XValid**, then applied to **XTest** without any change. The filters never see the test data while they are being designed. This is what makes the final numbers honest rather than self-flattering.

### What the spectrum shows

<div align="center">
<img src="Results/Figures/fig02_frequency_domain_analysis.jpg" alt="Frequency domain analysis" width="100%">
</div>

Reading the four panels:

- **Top left:** average power of the clean ECG (blue) and of the noise, across the whole band.
- **Top right:** the same thing zoomed into 0 to 45 Hz, where everything that matters happens.
- **Bottom left:** clean power divided by noise power. **Above the 0 dB line the ECG is stronger than the noise, below it the noise wins.** This panel alone tells you roughly where the passband should start and end.
- **Bottom right:** cumulative power. It answers "how much of the signal have I collected by this frequency".

Two findings come out of this stage, and both change the design:

**1. The ECG effectively ends at 49.7 Hz.**
99.9% of the clean ECG power lies below 49.7 Hz. There is nothing worth keeping above that, so the low-pass edge can be placed safely below 50 Hz.

**2. There is a 50 Hz mains line inside the clean reference itself.**
The measured 50 Hz peak is **+12.1 dB above its neighbours in the CLEAN reference**, and only **+0.2 dB in the noise**.

> [!WARNING]
> A 50 Hz notch filter is a standard, almost automatic step in ECG processing. **Here it would be a mistake.** The mains line is part of the reference signal we are being scored against, so notching it out would remove something the reference still contains and make the measured error *worse*. This project therefore uses **no notch**, and simply keeps the low-pass edge below 50 Hz. This is a good example of why you measure the data first instead of applying a standard recipe.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🎯 Step 2: Choose the Cutoff Frequencies

**Goal:** pick the low cutoff `f_L` and high cutoff `f_H` using evidence, not guesswork.

### The method

Picking cutoffs by hand would be arbitrary. Instead the code sweeps a grid of `f_L` and `f_H` values. For each pair it computes the **ideal SNR gain**, which is the best improvement a *perfect brick wall* band-pass filter could possibly deliver on this data. That sets a realistic ceiling before any real filter exists.

Three rules decide the winner:

| # | Rule | Reason |
|---|---|---|
| 1 | Highest mean ideal SNR gain | We want the best average result |
| 2 | Gain must be **positive at every level**, not just on average | A filter that helps noisy signals but damages clean ones is not acceptable |
| 3 | `f_H + 5 Hz` must stay **below 50 Hz** | Keeps the mains line out of the transition band (see Step 1) |

### The result

<div align="center">
<img src="Results/Figures/fig03_cutoff_selection.jpg" alt="Cutoff selection sweep" width="100%">
</div>

**Left panel:** ideal SNR gain as `f_L` moves, with `f_H` fixed at 40 Hz.
**Right panel:** ideal SNR gain as `f_H` moves, with `f_L` fixed at 1 Hz.
The black dashed line is the mean across all levels, and the black square marks the chosen value.

> ### ✅ Selected: `f_L` = **1 Hz**, `f_H` = **40 Hz**, mean ideal gain **1.90 dB**

Per noise level, that pair gives: **+2.78, +2.54, +2.14, +1.50, +0.56 dB**. Positive everywhere, so rule 2 is satisfied.

### Why not the higher-scoring pair?

The sweep also found that `f_L` = 2 Hz with `f_H` = 35 Hz scores **2.14 dB**, which is better than 1.90 dB on average. It was **rejected** because it fails rule 2: at the cleanest noise level it goes negative, meaning it would actively damage signals that were already good. A filter has to help everywhere, not just on average.

### Why these two numbers make physical sense

| Cutoff | Value | Justification |
|---|---|---|
| `f_L` | **1 Hz** | Baseline wander holds 51% of the noise below 1 Hz. Cutting at 1 Hz removes most of it while keeping the 1 to 5 Hz band that carries 49.8% of the ECG. Going higher starts eating the heartbeat. |
| `f_H` | **40 Hz** | The ECG is 99.9% complete by 49.7 Hz, and above 15 Hz it holds under 8% of its power. 40 Hz keeps the QRS complex sharp, and leaves a 10 Hz gap below the 50 Hz mains line. |

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 📋 Step 3: Write One Common Specification

**Goal:** make the comparison fair.

If the FIR filter had a stricter target than the IIR filter, or an easier one, the whole comparison would be meaningless. So one specification is written first, and **both filters must satisfy it**.

```
Stopband 1 : 0    to 0.5 Hz        →  kill baseline wander
Passband   : 1.5  to 35 Hz         →  keep the heartbeat
Stopband 2 : 45 Hz to Nyquist      →  kill high frequency noise, stay under 50 Hz

Passband ripple       : 1 dB maximum
Stopband attenuation  : 20 dB minimum
```

<details>
<summary><b>Why each specification number was chosen</b> (click to expand)</summary>
<br/>

| Parameter | Value | Why this value |
|---|---|---|
| Stopband 1 edge | 0.5 Hz | Gives a 0.5 Hz transition width below `f_L` = 1 Hz. Any narrower and the filter order explodes for no real benefit. |
| Passband start | 1.5 Hz | Gives a 0.5 Hz transition width above `f_L` = 1 Hz, keeping the band symmetric around the chosen cutoff. |
| Passband end | 35 Hz | Sits 5 Hz below `f_H` = 40 Hz, so the full passband is flat before the rolloff begins. |
| Stopband 2 edge | 45 Hz | 5 Hz above `f_H`, and 5 Hz below the 50 Hz mains line, so the transition finishes before mains. |
| Ripple | 1 dB | ECG diagnosis depends on relative wave amplitudes. More than 1 dB of in-band ripple starts changing the apparent height of the P, QRS and T waves. |
| Attenuation | 20 dB | 20 dB is a power reduction of 100 times. Pushing to 40 or 60 dB would roughly double or triple the filter order, and the measured gain is already limited to about 1.90 dB by the signal overlap, so the extra cost buys almost nothing. |

</details>

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🅰️ Step 4: Design the FIR Filter

### Why an FIR filter at all

| Property | What it means here |
|---|---|
| ✅ **Linear phase is possible** | If the coefficients are symmetric, every frequency is delayed by the same amount. The wave shape survives. For an ECG, shape is the diagnosis. |
| ✅ **Always stable** | There is no feedback path, so there are no poles to go unstable. |
| ❌ **High order needed** | Sharp edges cost many taps, which costs computation. |

### Why the Kaiser window method

| Method | Why not used |
|---|---|
| Rectangular window | Severe Gibbs ringing, cannot meet a 20 dB stopband cleanly |
| Hamming / Hanning | Attenuation is fixed by the window shape, cannot be tuned to the specification |
| **Kaiser** ✅ | **The `beta` parameter directly trades ripple against transition width**, so the window can be tuned to this exact specification. `kaiserord` even estimates the required order from the specification. |
| Parks-McClellan (`firpm`) | Gives a lower order, but is an optimisation routine outside the scope of this course |

### How the order was found

`kaiserord` estimated **order 353**. That estimate is approximate, so the code does not trust it blindly. It **raises the order in steps of 2 and re-checks the real magnitude response each time**, stopping only when the specification is genuinely met. The final order is **390**.

| Property | Value | Specification | Status |
|---|---|---|---|
| Order | **390** (391 taps) | - | - |
| Kaiser beta | 1.297 | - | - |
| Passband ripple | 0.989 dB | ≤ 1 dB | ✅ |
| Stopband attenuation (low) | 21.07 dB | ≥ 20 dB | ✅ |
| Stopband attenuation (high) | 39.60 dB | ≥ 20 dB | ✅ |
| Passband overshoot | -0.071 dB | - | ✅ |
| Symmetric coefficients | Yes | - | ✅ Linear phase |
| Group delay | **195 samples (0.650 s), constant** | - | - |
| Multiplications per sample | 391 | - | - |

### Frequency response

<div align="center">
<img src="Results/Figures/fig04_FIR_frequency_response.jpg" alt="FIR frequency response" width="100%">
</div>

The **red dashed lines are the specification mask**. The blue curve must stay inside them, and it does.

The bottom right panel is the important one. **The group delay is a flat horizontal line at 195 samples.** Every frequency is delayed by exactly the same amount. That is linear phase, and it is the reason this filter preserves the ECG shape.

### Time response

<div align="center">
<img src="Results/Figures/fig05_FIR_time_response.jpg" alt="FIR impulse and step response" width="100%">
</div>

**Top:** the impulse response `h[n]`. Notice it is **perfectly symmetric around sample 195**, the red dashed centre line. Symmetry in time is exactly what produces linear phase in frequency. The delay of 195 is simply 390 / 2, the centre of the filter.

**Bottom:** the step response.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🅱️ Step 5: Design the IIR Filter

### Why an IIR filter at all

| Property | What it means here |
|---|---|
| ✅ **Very low order** | Feedback means it meets the same specification with a fraction of the coefficients |
| ✅ **Cheap to run** | Fewer multiplications per sample, which matters on real hardware |
| ❌ **Cannot have linear phase** | Different frequencies are delayed by different amounts, which distorts shape |
| ❌ **Can be unstable** | Poles must stay inside the unit circle, so stability has to be checked |

### Why the Elliptic type

| Type | Order needed for this spec | Why not chosen |
|---|---|---|
| Butterworth | Highest | Flattest passband, but needs by far the most sections |
| Chebyshev I | Medium | Ripple only in the passband |
| Chebyshev II | Medium | Ripple only in the stopband |
| **Elliptic** ✅ | **Lowest (order 6)** | **Allows ripple in both bands, and in exchange meets any given specification with the lowest order of all the classical types.** Since the specification allows 1 dB of ripple, that ripple should be spent rather than wasted. |

### Why high-pass plus low-pass instead of one band-pass

This is a design decision worth explaining, because it was tested rather than assumed:

| Approach | Order | Settling time (99.9% energy) |
|---|---|---|
| Single band-pass Butterworth | **20** | **478 samples** |
| **Elliptic HP + LP cascade** ✅ | **6** | **166 samples** |

A segment is only 1024 samples long. A filter that needs 478 samples to settle wastes nearly half the segment on its own start-up transient. The cascade settles in roughly a third of that time, with a third of the order.

The filter is also converted into **second order sections** (`zp2sos` and `sosfilt`) rather than direct form. A direct-form order 6 filter is numerically fragile, and small rounding errors in the coefficients can push poles outside the unit circle. Second order sections avoid that.

| Property | Value | Specification | Status |
|---|---|---|---|
| Order | **6** (high-pass 2 + low-pass 4) | - | - |
| Sections | 3 second order sections | - | - |
| Passband ripple | 0.459 dB | ≤ 1 dB | ✅ |
| Stopband attenuation (both) | 21.45 dB | ≥ 20 dB | ✅ |
| Stability | Largest pole radius **0.9866** | < 1 | ✅ Stable |
| Group delay | **3.1 to 51.6 samples** (varies) | - | ❌ Not linear |
| Transient settles | Below 1% of peak after 186 samples | - | - |
| Multiplications per sample | **15** | - | - |

### Frequency response

<div align="center">
<img src="Results/Figures/fig06_IIR_frequency_response.jpg" alt="IIR frequency response" width="100%">
</div>

Same specification mask, and it fits inside. But look at the bottom right panel and compare it with the FIR version. **The group delay is not a flat line.** It swings between 3.1 and 51.6 samples depending on frequency. A 5 Hz component and a 30 Hz component come out of this filter at different times, so the shape of the QRS complex gets smeared. This single panel predicts the final result of the whole project.

### Time response

<div align="center">
<img src="Results/Figures/fig07_IIR_time_response.jpg" alt="IIR impulse and step response" width="100%">
</div>

The impulse response is **not symmetric**, which confirms there is no linear phase. The red dashed line marks where 99.9% of the energy has been delivered. Everything before that point is the start-up transient, and [Step 7](#️-step-7-remove-the-delay) makes sure it is excluded from the scoring.

### Pole-zero plot, the stability proof

<div align="center">
<img src="Results/Figures/fig08_IIR_pole_zero.jpg" alt="IIR pole zero plot" width="100%">
</div>

**Left:** all poles (×) and zeros (○). Every pole sits inside the unit circle, so the filter is stable.

**Right:** zoom near `z = 1`. The high-pass poles sit extremely close to the unit circle at radius **0.9866**. This is normal and necessary. Cutting at 1 Hz when the sample rate is 300 Hz is a very narrow cut, and a narrow cut near DC requires poles very close to `z = 1`. It is also exactly why this filter has a long start-up transient: poles that close to the circle decay slowly.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## ⚖️ Step 6: Compare the Two Filters

<div align="center">
<img src="Results/Figures/fig09_FIR_vs_IIR_comparison.jpg" alt="FIR vs IIR comparison" width="100%">
</div>

**Top panels:** both magnitude responses drawn together. They sit almost on top of each other, which is the point. **Both filters do the same job in the frequency domain.** The specification forced that.

**Bottom panel:** group delay. Here they are nothing alike. The FIR is a flat line. The IIR swings all over the passband. **This is the only real difference between the two filters, and it decides everything.**

| | 🅰️ FIR (Kaiser) | 🅱️ IIR (Elliptic) |
|---|---|---|
| Order | 390 | **6** |
| Multiplications per sample | 391 | **15** |
| Passband ripple | 0.989 dB | **0.459 dB** |
| Stopband attenuation | 21.07 / 39.60 dB | 21.45 / 21.45 dB |
| Phase | **Linear** ✅ | Not linear ❌ |
| Group delay | **Constant, 195 samples** ✅ | Varies, 3.1 to 51.6 ❌ |
| Delay removable exactly | **Yes** ✅ | No ❌ |
| Stability | Always stable | Stable, needs checking |

The IIR filter is **26 times cheaper to run**. The FIR filter is the only one that preserves wave shape. Which matters more is answered by the measurements, not by opinion.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## ⏱️ Step 7: Remove the Delay

**Goal:** make sure the comparison is not sabotaged by timing.

This step is easy to skip and would ruin everything. **Every filter delays its output.** If a delayed output is compared against the clean reference sample by sample, the error is enormous even when the filtering itself was perfect. The delay has to be removed first.

<div align="center">
<img src="Results/Figures/fig10_delay_and_alignment.jpg" alt="Delay removal and alignment" width="100%">
</div>

| Filter | Shift applied | How it was found |
|---|---|---|
| 🅰️ FIR | **195 samples** | Known exactly in advance. A symmetric FIR of order N always delays by N/2, so 390/2 = 195. The code then searched anyway and confirmed 195 really is the lowest-RMSE shift. Theory and measurement agree. |
| 🅱️ IIR | **2 samples** | No single correct value exists, because the delay changes with frequency. The code searched on **XValid** for the lowest-RMSE shift, found 2, and applied that same value to XTest unchanged. |

**Top row:** the FIR raw output (orange) is visibly late. After shifting back by 195 it lands on the clean reference.
**Middle row:** the same for the IIR, plus its shift search curve.
**Bottom panel:** RMS error against time, averaged over all segments. The error is high at the start while the filters settle, then drops and stays flat. The two dashed lines mark the evaluation window.

> ### 🪟 Evaluation window: samples **196 to 829** (634 samples, 2.11 s)
> This window starts **after both filters have fully settled**, so no start-up transient leaks into the scores, and it is **identical for both filters**. Same window, same segments, same data.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 📊 Step 8: The Results

All numbers below are measured on **XTest**, 2880 segments that the filters never saw during design.

### How the metrics are computed

With the mean removed from both signals first, so that any DC offset does not pollute the result:

```
SNR (dB)  = 10 · log10( Σ clean²  /  Σ error² )      higher is better
RMSE (mV) = sqrt( mean( error² ) )                    lower is better
```

### What the output looks like

<div align="center">
<img src="Results/Figures/fig12_output_Y_time_domain_XTest.jpg" alt="Final filtered output in time domain" width="100%">
</div>

Noisy (grey), clean reference (blue), FIR output, IIR output, all on the same axis for the three test noise levels.

### The numbers

| Input level | SNR in | SNR FIR | SNR IIR | **Gain FIR** | **Gain IIR** | RMSE in | RMSE FIR | RMSE IIR | FIR better |
|---|---|---|---|---|---|---|---|---|---|
| -1 dB | -2.25 | 0.69 | -0.64 | **🟢 +2.94** | 🟢 +1.61 | 0.4436 | 0.3199 | 0.3623 | 74.1% |
| 3 dB | 1.75 | 3.97 | 1.51 | **🟢 +2.22** | 🔴 -0.24 | 0.2799 | 0.2163 | 0.2802 | 88.3% |
| 7 dB | 5.75 | 6.78 | 2.97 | **🟢 +1.03** | 🔴 -2.78 | 0.1766 | 0.1552 | 0.2368 | 95.5% |
| **All** | **1.75** | **3.82** | **1.28** | **🟢 +2.07** | **🔴 -0.47** | **0.3000** | **0.2305** | **0.2931** | **86.0%** |

SNR in dB, RMSE in mV.

<div align="center">
<img src="Results/Figures/fig14_performance_comparison.jpg" alt="Performance comparison bar charts" width="100%">
</div>

### 🔍 Why the FIR wins, and why the IIR gets *worse* as the input gets cleaner

This is the most interesting result in the project. Reporting the SNR alone would hide the reason, so the error is split into two separate parts:

- **Distortion** = how much the filter damaged the clean ECG itself
- **Residual noise** = how much of the original noise survived

| Input level | Distortion FIR | Distortion IIR | Residual noise FIR | Residual noise IIR |
|---|---|---|---|---|
| -1 dB | **0.0851** | 0.1979 | 0.3015 | **0.2867** |
| 3 dB | **0.0851** | 0.1979 | 0.1902 | **0.1809** |
| 7 dB | **0.0851** | 0.1979 | 0.1200 | **0.1141** |
| **All** | **0.0851** | 0.1979 | 0.2039 | **0.1939** |

All values in mV. Bold marks the better of the pair.

Read the two halves separately and the story becomes clear:

**1. The IIR filter is actually the better noise remover.**
0.1939 mV of residual noise against the FIR's 0.2039 mV. It wins that column at every single level.

**2. But it damages the ECG 2.3 times more.**
0.1979 mV of distortion against the FIR's 0.0851 mV. That is the non-linear group delay from [Step 5](#️-step-5-design-the-iir-filter) smearing the QRS complex.

**3. Distortion is a fixed cost that does not care about the noise level.**
Look at the distortion columns: 0.0851 and 0.1979 at *every* level, unchanged. The filter damages the signal by the same amount whether the input was noisy or clean.

**4. So as the input gets cleaner, the fixed damage takes over.**
At -1 dB there is plenty of noise to remove, so the IIR still gains +1.61 dB. At 7 dB there is barely any noise left to remove, but the IIR still charges its full 0.1979 mV of distortion. The result is **-2.78 dB**: the filter does more harm than good.

That is the complete explanation. The FIR wins not because it removes more noise (it removes slightly less), but because **it barely touches the signal while doing it**.

### Frequency view of the same result

<div align="center">
<img src="Results/Figures/fig13_output_Y_frequency_domain.jpg" alt="Output frequency domain and error spectrum" width="100%">
</div>

**Left column:** output spectra. Both filters clearly suppress the low frequency noise and the high frequency region.
**Right column:** the error spectrum, output minus clean. This shows exactly which frequencies each filter got wrong.

### Design split check

<div align="center">
<img src="Results/Figures/fig11_output_Y_time_domain_XValid.jpg" alt="Output on the validation split" width="100%">
</div>

The same outputs on the **XValid** design split, across all five noise levels. The behaviour matches XTest, which confirms the design generalises instead of being tuned to one split.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🏆 Conclusion

<div align="center">

### 🅰️ The FIR filter is better, on both metrics

</div>

| Metric | 🅰️ FIR | 🅱️ IIR | Winner |
|---|---|---|---|
| Mean SNR gain | **+2.07 dB** | -0.47 dB | 🅰️ FIR |
| Mean RMSE | **0.2305 mV** | 0.2931 mV | 🅰️ FIR |
| Signal distortion | **0.0851 mV** | 0.1979 mV | 🅰️ FIR |
| Residual noise | 0.2039 mV | **0.1939 mV** | 🅱️ IIR |
| Higher SNR per segment | **86.0%** of 2880 | 14.0% | 🅰️ FIR |
| Filter order | 390 | **6** | 🅱️ IIR |
| Multiplications per sample | 391 | **15** | 🅱️ IIR |

**The FIR costs 26 times more computation, and for ECG that price is worth paying.**

Linear phase keeps the waveform intact, and the 1 to 5 Hz band that carries 49.8% of the ECG power is exactly where phase distortion does the most damage. A diagnosis made from an ECG depends on the *shape* of the P, QRS and T waves. A filter that removes slightly more noise while bending that shape has not helped the doctor.

**The IIR filter is not a bad filter.** It meets the same specification with order 6, it stays stable, and it removes marginally more noise. It is the right choice when computation is tight and exact waveform shape is not required, for example a wearable device running on a coin cell that only needs a heart rate count. For a diagnostic ECG, shape is the whole point, and the FIR wins.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🎛️ Every Parameter and Why

<details open>
<summary><b>Click to view / collapse the full parameter table</b></summary>
<br/>

All of these live in one file, `Code/Config/filter_parameters.m`. Nothing is hard coded inside the functions, so any value can be changed in one place and the whole project re-run.

| Parameter | Value | Where it comes from |
|---|---|---|
| `fs` | 300 Hz | Fixed by the dataset |
| Segment length | 1024 samples (3.41 s) | Fixed by the dataset |
| `fL` | **1 Hz** | Chosen by the ideal-gain sweep in Step 2. Removes 51% of the noise while keeping the ECG's strongest band. |
| `fH` | **40 Hz** | Chosen by the same sweep. ECG is 99.9% complete by 49.7 Hz, and 40 Hz leaves a 10 Hz guard below the mains line. |
| `Fstop1` | 0.5 Hz | 0.5 Hz transition below `fL`. Narrower would raise the order for no real benefit. |
| `Fpass1` | 1.5 Hz | 0.5 Hz transition above `fL`, symmetric with `Fstop1`. |
| `Fpass2` | 35 Hz | 5 Hz below `fH`, so the passband is flat before rolloff starts. |
| `Fstop2` | 45 Hz | 5 Hz above `fH` and 5 Hz below mains, so the transition ends before 50 Hz. |
| `Apass` | 1 dB | More ripple than this starts altering apparent P, QRS and T wave heights. |
| `Astop` | 20 dB | 100x power reduction. Higher values multiply the order, and the achievable gain is already capped near 1.90 dB by the signal overlap. |
| Mains guard | 5 Hz | Keeps `fH + 5` under the 50 Hz line found in Step 1. |
| FIR method | Kaiser window | `beta` tunes ripple against transition width, so the window fits this exact spec. |
| FIR order | **390** | `kaiserord` estimated 353; the code raised it in steps of 2 until the real response actually met spec. |
| IIR family | Elliptic | Lowest order of all classical types for a given specification. |
| IIR topology | HP + LP cascade | Order 6 and 166 samples settling, against order 20 and 478 samples for a single band-pass. |
| IIR form | Second order sections | Direct form at order 6 is numerically fragile and can push poles outside the unit circle. |
| FIR shift | 195 samples | Exactly order/2. Confirmed by RMSE search. |
| IIR shift | 2 samples | Found by RMSE search on XValid, applied unchanged to XTest. |
| Evaluation window | Samples 196 to 829 | Starts after both transients have died out. Identical for both filters. |
| 50 Hz notch | **Not used** | The mains line is +12.1 dB in the clean reference, so notching it would increase the measured error. |

</details>

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🗂️ Repository Structure

<details>
<summary><b>Click to expand the full folder tree</b></summary>
<br/>

```
DSP-ECG-Denoising-System-SEDS/
│
├── Code/
│   ├── SEDS_main.m                       # ▶️ The only file you run
│   ├── Config/
│   │   └── filter_parameters.m           # Every fixed parameter, in one place
│   └── Functions/
│       ├── load_dataset.m                # Loads ECG.mat, measures levels, checks structure
│       ├── design_fir_filter.m           # Kaiser window FIR design
│       ├── design_iir_filter.m           # Elliptic HP + LP IIR design
│       ├── measure_response.m            # Checks a response against the specification
│       ├── calculate_metrics.m           # SNR and RMSE
│       └── plot_ecg_results.m            # Draws and saves every figure
│
├── Dataset/
│   └── PhysioNet_MITBIH/
│       ├── ECG.txt                       # Download link and dataset description
│       ├── readme.txt                    # Comes with the dataset
│       └── license.txt                   # Comes with the dataset
│                                         # ⚠️ ECG.mat goes here, not tracked by git
│
├── Results/
│   ├── Figures/                          # fig01 to fig14, JPG at 200 dpi
│   └── Performance/
│       ├── comparison_table.csv          # SNR and RMSE per level
│       └── filter_characteristics.csv    # Order, delay, ripple, attenuation
│
├── docs/
│   └── CEP DSP.pdf                       # The assignment
│
├── .gitignore
└── README.md
```

</details>

### Figure index

| Figure | Shows |
|---|---|
| `fig01_time_domain_analysis.jpg` | Noisy against clean ECG at 5 levels, plus the noise alone |
| `fig02_frequency_domain_analysis.jpg` | PSD of signal and noise, their ratio, cumulative power |
| `fig03_cutoff_selection.jpg` | Ideal SNR gain sweep, with the selected cutoffs marked |
| `fig04_FIR_frequency_response.jpg` | FIR magnitude, phase, group delay against the spec mask |
| `fig05_FIR_time_response.jpg` | FIR impulse (symmetric) and step response |
| `fig06_IIR_frequency_response.jpg` | IIR magnitude, phase, group delay against the same mask |
| `fig07_IIR_time_response.jpg` | IIR impulse response and transient decay |
| `fig08_IIR_pole_zero.jpg` | Pole zero plot with a zoom near z = 1 |
| `fig09_FIR_vs_IIR_comparison.jpg` | Both responses overlaid, plus the group delay difference |
| `fig10_delay_and_alignment.jpg` | Raw vs shifted output, shift search, transient check |
| `fig11_output_Y_time_domain_XValid.jpg` | Final outputs on the design split, 5 levels |
| `fig12_output_Y_time_domain_XTest.jpg` | Final outputs on the test split, 3 levels |
| `fig13_output_Y_frequency_domain.jpg` | Output PSD and error PSD per level |
| `fig14_performance_comparison.jpg` | Bar charts of SNR gain and RMSE |

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🚀 Getting Started

- [x] Install **MATLAB R2020a or newer** with the **Signal Processing Toolbox**
- [ ] Download the dataset ZIP from the link below
- [ ] Copy `ECG.mat` into `Dataset/PhysioNet_MITBIH/`
- [ ] Open `Code/SEDS_main.m` in MATLAB
- [ ] Press **Run** (or F5)
- [ ] Check `Results/Figures/` and `Results/Performance/`

### Step 1: Get the dataset

`ECG.mat` is about **420 MB**, so it is **not stored in this repository**. Download it yourself:

```
https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip
```

Extract the ZIP and copy `ECG.mat` into `Dataset/PhysioNet_MITBIH/`. Full details are in [`Dataset/PhysioNet_MITBIH/ECG.txt`](Dataset/PhysioNet_MITBIH/ECG.txt).

After this step the folder must look like:

```
Dataset/PhysioNet_MITBIH/
├── ECG.mat          ← you add this
├── ECG.txt
├── license.txt
└── readme.txt
```

### Step 2: Run the code

Open `Code/SEDS_main.m` and press **Run**. The script adds its own paths, so it does not matter which folder MATLAB starts in.

> [!TIP]
> **`SEDS_main.m` is the only file you run.** Everything in `Code/Functions/` is a function that the main script calls with arguments. Running one of them directly gives a `Not enough input arguments` error, which is expected, not a bug.

### Step 3: Collect the output

The run takes a few minutes and writes everything automatically:

| Output | Location |
|---|---|
| 14 figures (JPG, 200 dpi) | `Results/Figures/` |
| Performance table (CSV) | `Results/Performance/comparison_table.csv` |
| Filter properties (CSV) | `Results/Performance/filter_characteristics.csv` |
| Full text summary | MATLAB Command Window |

### Requirements

- MATLAB **R2020a or newer**
- **Signal Processing Toolbox**, for `kaiserord`, `fir1`, `ellipord`, `ellip`, `zp2sos`, `sosfilt`, `freqz`, `grpdelay`, `zplane`
- About **1 GB free RAM** for the dataset
- No other toolbox is needed

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🖥️ Sample Console Output

<details open>
<summary><b>Click to view / collapse the run log</b></summary>

```
=== 1. DATASET ===
Sampling rate : 300 Hz | segment length 1024 samples (3.41 s)
Design split  : XValid, 4800 segments, levels -2.5, 0, 2.5, 5, 7.5 dB
Eval split    : XTest , 2880 segments, levels -1, 3, 7 dB
Structure     : same clean ECG per level, noise scaled copy (max err 1.8e-15 mV)

=== 2. SIGNAL ANALYSIS (XValid) ===
Band (Hz)       Clean %   Noise % SNR @ worst dB
0 - 1             11.53     50.98         -11.22
1 - 5             49.81     39.25          -3.73
5 - 15            31.05      7.99           1.13
15 - 40            7.43      1.54           2.06
40 - 150           0.19      0.23          -5.65
99.9% of the clean ECG power lies below 49.7 Hz
Mains line    : 50 Hz, +12.1 dB in the CLEAN reference, +0.2 dB in the noise

=== 3. CUTOFF SELECTION (XValid) ===
Rule selects : f_L = 1 Hz, f_H = 40 Hz (mean ideal gain 1.90 dB)
Unconstrained best: f_L = 2 Hz, f_H = 35 Hz (2.14 dB), meets rule: 0
Selected pair, ideal gain per level (dB): +2.78 +2.54 +2.14 +1.50 +0.56

=== 4. COMMON FILTER SPECIFICATION ===
Stop 0-0.5 Hz | pass 1.5-35 Hz | stop 45 Hz-Nyquist | ripple <= 1 dB | atten >= 20 dB

=== 5. METHOD 1: FIR (Kaiser window) ===
kaiserord estimate 353, beta 1.297 | final order 390 (391 taps)
Ripple 0.989 dB | stopband 21.07 / 39.60 dB | spec met 1
Symmetric (linear phase) 1 | delay 195 samples (0.650 s)

=== 6. METHOD 2: IIR (Elliptic HP + LP) ===
Order 6 (HP 2 + LP 4), 3 second-order sections
Ripple 0.459 dB | stopband 21.45 / 21.45 dB | spec met 1
Stable 1 (largest pole radius 0.986598)
Transient: below 1% of peak after 186 samples
Passband group delay 3.1 to 51.6 samples (not linear phase)
Single band-pass Butterworth alternative: order 20, 99.9% energy in 478 samples

=== 7. FILTERING AND ALIGNMENT ===
FIR shift : 195 samples (design); lowest-RMSE shift on XValid: 195
IIR shift : 2 samples, chosen on XValid, applied unchanged to XTest
Evaluation window: samples 196 to 829 (634 samples, 2.11 s), same for both methods

=== 10. CONCLUSION (XTest, all segments) ===
Mean SNR gain : FIR +2.07 dB | IIR -0.47 dB
Mean RMSE     : input 0.3000 | FIR 0.2305 | IIR 0.2931 mV
FIR output SNR higher than IIR in 86.0% of segments
Distortion    : FIR 0.0851 | IIR 0.1979 mV
Residual noise: FIR 0.2039 | IIR 0.1939 mV
Better on both metrics: FIR
Cost per sample: FIR 391 mults (filter), IIR 15 mults (sosfilt)
```

</details>

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 💡 Key Learnings

- **Cutoff frequencies should be measured, not guessed.** The 1 Hz and 40 Hz choice here is backed by a sweep over an ideal-gain surface, with a rule that rejects a higher-scoring pair for failing at one noise level.
- **Linear phase is not a detail, it is the whole result.** Both filters met the same magnitude specification. The group delay panel is where they differ, and it is what decided the comparison.
- **Delay must be removed and transients must be excluded before any metric is computed,** or the numbers are meaningless.
- **Splitting error into distortion and residual noise turns a result into an explanation.** Without that split, "the IIR got worse as the input got cleaner" has no visible cause.
- **Design on one split, score on another.** Otherwise the result flatters itself.
- **A standard step is not always the right step.** The 50 Hz notch is routine for ECG, but measuring the data showed the mains line lives inside the reference signal here, so notching it would have made the score worse.
- **Cheaper is not automatically worse.** The IIR runs 26 times cheaper and removes slightly more noise. It lost on a different axis entirely.

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## ⚠️ Limitations

<details>
<summary><b>Click to expand known limitations</b></summary>
<br/>

- Only one FIR method (Kaiser window) and one IIR family (Elliptic) are compared in the final pipeline. Other families were checked separately but are not part of the main run.
- Filtering is **causal**, using `filter()` rather than `filtfilt()`. Zero-phase filtering would remove the IIR's phase disadvantage, but it is non-causal and was outside the scope of this course.
- The achievable improvement is capped near **1.90 dB** by the overlap between ECG and noise in the 1 to 5 Hz band. No linear band-pass filter can beat that ceiling on this data.
- Cutoffs are fixed for the whole dataset. They are not adapted per segment or per patient.
- The IIR alignment shift (2 samples) is a single compromise value, because a non-linear-phase filter has no single correct delay.
- Only SNR and RMSE are used. Clinically relevant measures such as QRS amplitude error or ST segment deviation are not computed.

</details>

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 🔮 Future Improvements

<details>
<summary><b>Click to expand the roadmap</b></summary>
<br/>

- Zero-phase filtering with `filtfilt()` to see how much of the IIR's loss is purely phase related
- Adaptive filtering (LMS or RLS) that tracks changing noise instead of using fixed cutoffs
- Wavelet based denoising, which handles the 1 to 5 Hz overlap better than a fixed band-pass
- Per-patient cutoff selection instead of one setting for the whole dataset
- Clinically meaningful metrics such as QRS amplitude error and ST segment deviation
- Fixed point implementation and a cost comparison on real embedded hardware
- A deep learning baseline (the dataset was originally published for exactly that purpose)

</details>

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

## 📚 References

1. Moody, G., & Mark, R. (2005). *MIT-BIH Arrhythmia Database* (version 1.0.0). PhysioNet. https://doi.org/10.13026/C2F305
2. Moody, G. B., Muldrow, W. E., & Mark, R. G. (1984). A noise stress test for arrhythmia detectors. *Computers in Cardiology*, 11, 381-384.
3. Goldberger, A., et al. (2000). PhysioBank, PhysioToolkit, and PhysioNet: Components of a new research resource for complex physiologic signals. *Circulation*, 101(23), e215-e220.
4. Oppenheim, A. V., & Schafer, R. W. (2010). *Discrete-Time Signal Processing* (3rd ed.). Pearson.
5. Proakis, J. G., & Manolakis, D. G. (2007). *Digital Signal Processing: Principles, Algorithms and Applications* (4th ed.). Pearson.
6. Kaiser, J. F. (1974). Nonrecursive digital filter design using the I0-sinh window function. *Proc. IEEE International Symposium on Circuits and Systems*, 20-23.
7. MathWorks. PhysioNet MIT-BIH ECG data set. https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip

<div align="right"><a href="#top">⬆️ Back to Top</a></div>

---

<div align="center">

## 👤 Author

**Muhammad Shoaib**

[![GitHub](https://img.shields.io/badge/GitHub-100000?style=for-the-badge&logo=github&logoColor=white)](https://github.com/muhammadshoaib-ce)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://linkedin.com/in/muhammadshoaib-ce)

**Department of Computer Engineering, Bahria University Islamabad**
Subject: Digital Signal Processing (EEN-325)

<br/>

### 🔗 Related Work

[![LTI Image Noise Reduction](https://img.shields.io/badge/-LTI%20Image%20Noise%20Reduction%20(EEN--313%20CEP)-4F46E5?style=for-the-badge)](https://github.com/muhammadshoaib-ce/lti-based-image-noise-reduction)

The Signals and Systems CEP from the previous semester: removing Gaussian, Salt and Pepper and Speckle noise from images in the frequency domain.

<br/>

⭐ **If this project helped you, consider giving it a star!** ⭐

<a href="#top">⬆️ Back to Top</a>

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:2C5364,50:203A43,100:0F2027&height=120&section=footer" width="100%"/>

</div>
