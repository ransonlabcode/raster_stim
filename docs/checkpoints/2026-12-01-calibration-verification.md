# Frame-trigger and raster calibration checkpoint — 2026-12-01

This is an experimental verification checkpoint. Volume selection works in
the tested five-plane setup. A fixed pixel-timing calibration is **not yet
reliable across acquisitions**, as the later checkerboard and strip tests
demonstrated.

## Changes included

- The volume counter uses an initial delay of N+1 frame ticks and an N-tick
  repeating period. For five planes, intended rising-edge triggers are
  frames 6, 11, 16, etc. Logged images confirm first stimulation on frame 6.
- Single-plane operation uses the frame clock directly. Two- and three-frame
  volumes are explicitly rejected: this counter requires at least two low
  and two high ticks. N >= 4 adapts the divider to the detected volume size.
- The 10 ms output-low guard remains at the end of each stimulated volume.
- Port 5011 provides authenticated, loopback-only, one-way acquisition
  commands through siListen's UDPWithEvents .NET OnReceive mechanism.
  BeginReceive is rearmed after each command, including failed commands.
  Grab uses no polling timer, evalc, response wait, or GOGO command.
- Port 5010 retains diagnostic queries and a separate desktop-queued NOWAIT
  path. Startup starts both endpoints.
- GUI preview updates reuse an image object, disable default interactions,
  and defer live image reads until a volume trigger has occurred. Output
  status queries are guarded during task replacement. These changes address
  observed graphics/reentrant-callback failures; they do not prove every
  historical Grab startup delay is resolved.
- Reopening the GUI retains the controller's last prepared timing values.
  Calibration is session-local and is not automatically restored after a
  MATLAB restart.
- Diagnostics acquire logged strip/checkerboard records, preserve the timing
  snapshot and waveform, fit offset/frame/line error, and generate comparison
  images and JSON reports.

## Verification and limitations

The one-tick counter initial delay was rejected by DAQmx (-200077). A
six-tick delay was accepted. An eight-volume, forty-frame Grab produced seven
counter pulses, matching frames 6 through 36 at five-frame spacing. Later
logged stimulation directly confirmed the frame-six onset.

Strip acquisitions selected planes 1, 3, and 5, with the first volume blank.
Sustained signal ended near row 370 on plane 5, corresponding to an estimated
9.975 ms blank tail using the captured timing. Isolated hot rows are excluded
from this guard estimate. Sample-generation totals matched the finite record.

The fit models signed resonant strip phase as:

```text
phase = starting error + frame index * frame error + line index * line error
next correction = current correction - fitted error
```

One successful long confirmation used:

```matlab
frameStartOffsetS       = -8.246771405519557e-6;
framePeriodCorrectionS =  8.667837570304481e-7;
linePeriodCorrectionS  =  1.6481198294279274e-9;
```

Its top-of-frame-six odd/even strip centers were approximately 254.5/257.0
pixels (target 256). Fitted residual frame drift was about 7 ns/frame over
80 stimulated frames, versus approximately 870 ns/frame before calibration.
This was a successful individual acquisition, not a stability guarantee.

The subsequent 100-pixel checkerboard test started correctly: frame-six
odd/even horizontal offsets were approximately 0/1 pixels and profile
correlation was 0.976. Later checkerboard frames drifted strongly; the
horizontal-offset search reached its +/-40-pixel bound around frame 28.
Those bound values are clipped estimates, not the full displacement. The
repeated strip reference also drifted, about 47 ns/frame, with unchanged
correction settings.

Recorded frame periods changed from about 33.333690 ms to 33.333560 ms between
the successful long strip and checkerboard acquisitions. The inspected
ScanImage Resscan.arm implementation only changes scannerFrequency when the
relative estimate change exceeds 1e-5 (10 ppm). A smaller unrepresented
timing change is consistent with the observed failure, but the exact clock
and scanner contributions have not been independently measured.

Next work is to measure current timing before waveform preparation and
validate calibration transfer between acquisitions. Sustained precision may
require a shared hardware clock or hardware line/volume rephasing. Do not
treat these fixed corrections as universally valid.

## Reproducing the diagnostics

Use the consolidated startup script and the existing five-plane, 512x512
configuration. Acquisition logging must already be enabled. Diagnostics
currently write to V:\temp\stimtest, use a unique log stem, and preserve the
configured saved channels. They reset the volume counter before Grab.

From the diagnostic MATLAB path, invoke runPhotoStimFrameVerification through
the event endpoint. It accepts hSI, a unique run name, an optional calibration
struct, and an optional pattern ('checkerboard' or the default strip). The
optional calibration.stimDurationS controls the record duration; it is rounded
up to complete volumes.

Python diagnostics require NumPy, SciPy, tifffile, and Matplotlib:

- fit_frame6_timing.py RUN_NAME fits the strip and writes a proposed calibration.
- inspect_frame6_verification.py RUN_NAME --no-plot checks frame selection and
  guard timing without generating a large montage.
- inspect_checker_verification.py RUN_NAME compares 100-pixel checks and plots
  odd/even horizontal displacement. Its reference montage expects a long run.
- plot_frame6_calibration.py RUN_NAME compares frames 6, 16, and 26 with the
  original strip reference.

Raw TIFFs, MAT snapshots, reports, and plots remain on the acquisition machine
under V:\temp\stimtest; they are not included in this Git commit. Relevant runs:
verify_frame6_run1/run2, verify_frame6_cal1/cal2/cal3, verify_frame6_long,
verify_frame6_long_confirm, verify_checker_calibrated, and
verify_strip_after_checker.

The event endpoint requires the external assembly
C:\Code\siListen\UDPWithEvents\UDPWithEvents.dll. See matlab_udp/README.md for
protocol details and the one-way PowerShell sender.
