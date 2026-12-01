# Resonant-clock waveform validation — 2026-12-01

The production controller was tested with its digital-output sample clock set
to ScanImage's resonant timebase route, `/PXI1Slot4/PXI_Trig6`, rather than the
PXI4 onboard nominal 1 MHz clock.

## Hardware result

- Resonant-derived sample rate: `997949.9384981551 Hz`
- Resonant ticks per period: `126`
- Bidirectional image-line ticks: `63`
- Frame ticks: `33264`
- Five-plane volume ticks: `166320`
- Output record: `8,316,000` samples, exactly 50 volumes
- Acquired volumes: 53
- Divider triggers: 52, beginning on volume 2 as designed
- Generated samples: `8,316,000`
- Controller completed and disarmed normally

The acquisition was started through the UDPWithEvents listener using the direct
`hSI.startGrab` call. The laser and PMTs were off.

## Drift result

The saved TIFF contained 265 frames and 150 expected illuminated strip frames.
The center-strip analysis detected all 150. The fitted center displacement was
approximately `0.0058 pixels/frame`, or about `2.7 pixels` over the 250-frame
stimulated record. Using the measured central pixel dwell of approximately
75 ns, this corresponds to roughly `0.43 ns/frame` of residual timing drift.

This is substantially smaller than the earlier independent-clock trials,
which showed tens to hundreds of nanoseconds per frame. It is not a claim of
zero jitter: the result includes optical/line detection noise and should be
repeated with an independent held-out grab before treating the calibration as
final.

The reproducible analysis is
`matlab/PhotoStimDaqStartupProbe/diagnostics/analyze_resonant_clock50.py`.
