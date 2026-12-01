# Fifty-volume calibration and held-out verification

## Protocol

Experiment: drift50_20261201_215417, 2026-12-01.

Three training Grabs used the same starting calibration. Each acquired 53
five-plane volumes: one initial blank volume, exactly 50 stimulated volumes,
and two trailing volumes. The bar pattern illuminated planes 1, 3, and 5,
giving 150 expected illuminated frames per acquisition.

After all training runs, one correction was chosen by taking the equal-run
median of the proposed corrections. Starting offset was anchored to each
run's first frame rather than extrapolated from its long-record fit.
That correction was frozen before three new held-out Grabs. It was never
retuned using held-out measurements. The working inspection threshold,
declared before validation, was all measured top strip centers within ten
pixels of center, with both parities measured in at least 95% of the expected
illuminated frames. This is a diagnostic threshold, not a user specification.

Each completed trial was checked for the expected final TIFF frame (265),
completed acquisition, and matching generated/expected output sample counts.

## Frozen settings and identity checks

```matlab
frameStartOffsetS       = -8.17187416619955e-6;
framePeriodCorrectionS =  6.330616302672695e-7;
linePeriodCorrectionS  =  1.2130885995648674e-9;
```

All three held-out output buffers were byte-for-byte identical, SHA-256:
4556134ee46370fb6c665053b84c563149db07a5844deffdc186a4b5275b6e05.
Their effective frame period, line period, trigger holdoff, and 1 MHz sample
rate were identical. The frozen MAT-file hash was also checked between Grabs.

## Results

| Group | Grab | Fitted drift (ns/frame) | Unclipped measured bar frames / 150 |
|---|---:|---:|---:|
| Training | 1 | +268.6 | 78 |
| Training | 2 | +233.7 | 66 |
| Training | 3 | +137.2 | 67 |
| Held-out | 1 | -4.9 | 150 |
| Held-out | 2 | -93.0 | 99 |
| Held-out | 3 | -133.8 | 68 |

These are fits to valid visible measurements, not measurements of invisible
bars. In the first two training runs, the bar left the field of view and
returned a resonant sweep later. The analyzer records those gaps and unwraps
phase using the preceding visible slope and the half-scan period. The sweep
count across a gap assumes smoothly changing timing. Plots leave missing
intervals disconnected rather than portraying interpolated measurements.

All held-out runs failed the working ten-pixel criterion. Held-out Grab 1 was
much better than training but still reached approximately 17.9 pixels of
top-strip displacement. Grabs 2 and 3 lost the bar from the field of view.
The reported approximately 195-pixel maximum errors for those runs refer
only to still-visible measurements; they do not bound later off-screen error.

Drift also changed within runs. Training Grab 1's early and late visible
sections measured about +285 and +243 ns/frame. Held-out Grab 1 changed from
about +12 ns/frame early to -22 ns/frame late, despite its small whole-record
average. A straight-line average can therefore conceal a curved phase trace.

The recorded median frame periods of the held-out runs were approximately
33.333500, 33.333565, and 33.333625 ms while the programmed waveform was
unchanged. This is consistent with a changing relationship between raster
timing and playback, rather than a different generated mask.

## Interpretation

Longer recordings improve measurement precision, but a more precise single
constant did not transfer reliably to these new Grabs. The held-out slope
spread is about 129 ns/frame. Under a constant-period-error model, shifting
one fixed period cannot make every run's residual smaller than half that
spread (approximately 64 ns/frame), before accounting for within-run drift.
Across 250 frames this is about 16 microseconds in at least one run.

The experiment supports per-acquisition timing measurement and/or hardware
rephasing as next investigations. It does not identify which scanner or clock
contribution dominates, nor establish that a scalar calibration can never
work under more stable operating conditions.

## Acquisition-control exclusions and tooling

Two incomplete attempts were excluded and preserved:
drift50_20261201_215417_train2 and drift50_20261201_215417_heldout1.
Completed replacements are labeled retry1. The first failure involved a
disabled WSConnector retaining an active flag. The diagnostic now clears
only that disabled component's stale state before a new Grab. A diagnostic
cleanup callback also referenced a destroyed nested workspace; it now
captures the timer handle through a local helper. Repeated helper clearing
between Grabs was removed. These changes did not alter the frozen waveform.

New diagnostics are drift50_analysis.py, run_drift50_experiment.py, and
summarize_drift50.py. The acquisition helper accepts recordVolumes=50 and
asserts that PREP produces exactly that number. The runner supports resuming
completed data and preserves the frozen calibration during held-out retries.

Raw data and detailed results remain in V:\temp\stimtest:

- drift50_20261201_215417_experiment.json: protocol and all trial results.
- drift50_20261201_215417_summary.json: concise results and waveform hashes.
- drift50_20261201_215417_frozen.mat: the unchanged held-out calibration.
- drift50_20261201_215417_comparison.png: training/held-out phase traces.
- drift50_20261201_215417_frames.png: raw frames 6, 126, and 251 from each run.

ScanImage was left idle with stimulation unarmed after the final completed
53-volume Grab. These experimental settings are not promoted as a reliable
production calibration.
