# Dataset

This project uses the **PhysioNet MIT-BIH ECG Denoising Dataset**, packaged by
MathWorks. The dataset file is large (about 420 MB) and is **not committed** to
this repository. Download it and place it in the folder shown below before
running `SEDS_main.m`.

## Download

Download `PhysionetMITBIH.zip` from the MathWorks support files server:

```
https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip
```

Or download it programmatically from MATLAB:

```matlab
dataUrl = "https://ssd.mathworks.com/supportfiles/SPT/data/PhysionetMITBIH.zip";
downloadFolder = pwd;                         % project root
zipFile = fullfile(downloadFolder, "PhysionetMITBIH.zip");
if ~isfile(zipFile)
    websave(zipFile, dataUrl);
    unzip(zipFile, downloadFolder);
end
```

## Required folder layout

`SEDS_main.m` expects `ECG.mat` at this path, relative to the project root:

```
<project root>/
└── PhysionetMITBIH/
    └── PhysionetMITBIH/
        ├── ECG.mat
        ├── readme.txt
        └── license.txt
```

The script also accepts `PhysionetMITBIH/ECG.mat` (one level less) as a
fallback. If the file is missing, the script stops with a clear error.

## What is in ECG.mat

Verified from the local file (run log, 29-Nov-2026):

- Six cell arrays: `XTrain / XValid / XTest` (noisy) and `TTrain / TValid / TTest` (clean).
- Counts: Train 38,400, Validation 4,800, Test 2,880. Total 46,080 segments.
- Each segment is 1024 samples at 300 Hz (about 3.41 s).
- Noise is baseline wander, muscle artifact and electrode motion, combined and
  rescaled to target input SNRs.
  - Validation levels present: -2.5, 0, 2.5, 5, 7.5 dB (960 segments each).
  - Test levels present: about -1, 3, 7 dB (960 segments each).
- Within a split, the same clean ECG is repeated at every SNR level, and the
  added noise at a level is a scaled copy of the first level (confirmed by the
  script's structure check).

How this project uses the splits:

- **XValid / TValid** — noise analysis, cutoff selection, and alignment-shift
  selection (design stage).
- **XTest / TTest** — filtering and final SNR / RMSE evaluation only.
- **XTrain / TTrain** — not used. Classical FIR/IIR filters are designed from a
  specification, not trained, so the training split has no role here.

## Sampling rate note

The dataset `readme.txt` states 300 Hz, so the script uses `fs = 300`. The
original MIT-BIH Arrhythmia database is natively 360 Hz; the MathWorks package
is resampled to 300 Hz. Use 300 Hz for this project.

## License and attribution

The dataset contains information from the PhysioNet MIT-BIH Arrhythmia Database
and the PhysioNet MIT-BIH Noise Stress Test Database, made available under the
**Open Data Commons Attribution License (ODC-By) v1.0**:
https://opendatacommons.org/licenses/by/1-0/

### Citations

1. Goldberger, A., et al. "PhysioBank, PhysioToolkit, and PhysioNet: Components
   of a new research resource for complex physiologic signals." *Circulation*
   101(23): e215-e220 (2000).
2. Moody, G. B., and R. G. Mark. "The impact of the MIT-BIH Arrhythmia
   Database." *IEEE Eng in Med and Biol* 20(3): 45-50 (2001). (PMID: 11446209)
3. Moody, G. B., W. E. Muldrow, and R. G. Mark. "A noise stress test for
   arrhythmia detectors." *Computers in Cardiology* 11: 381-384 (1984).

Source databases:
- MIT-BIH Arrhythmia Database: https://physionet.org/content/mitdb/1.0.0/
- MIT-BIH Noise Stress Test Database: https://physionet.org/content/nstdb/1.0.0/
