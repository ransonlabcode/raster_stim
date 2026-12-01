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

## Independent repeat

A second 53-volume acquisition was run with the identical waveform buffer.
The buffers were byte-for-byte identical and all 150 expected stimulated
frames were again detected. The fitted displacement was `-0.00012
pixels/frame`; the median strip center was `256.81` pixels at both the start
and end of the stimulated record.

Together, the two runs indicate that the resonant-clock implementation has
stable stimulation timing over time. The remaining visible error is therefore
primarily an alignment problem rather than cumulative clock drift.

## Remaining alignment work

The line-to-line phase is not yet fully corrected. The next calibration should
separate:

1. a single global frame-start delay, covering the frame trigger, FPGA
   holdoff, cable delay, and AOM optical delay; and
2. a line-phase correction, covering the relationship between the resonant
   half-cycle and ScanImage's image-line origin.

If the residual error is constant across all lines and frames, adjusting the
global start delay is sufficient. If the error changes systematically within
each frame or alternates between forward and reverse lines, a separate
line-phase/reversal correction is required. The resonant clock should remain
unchanged while making that calibration so spatial alignment is not confused
with long-term synchronization.

## Offset validation run

The recommended global offset was tested at `frameStartOffsetS = -9.95e-6`.
The 50-volume run again acquired 265 frames, detected all 150 expected
stimulated frames, generated `8,316,000` samples, and completed normally.
Overall drift remained negligible at approximately `-0.00046 pixels/frame`.

After mirroring the reverse-going lines, the first-line center was near
`255.0 pixels`, while the desired center is `256.0 pixels`. This places the
global offset within about one pixel; the remaining approximately `1.5 pixel`
odd/even difference is the separate line-phase correction noted above.
