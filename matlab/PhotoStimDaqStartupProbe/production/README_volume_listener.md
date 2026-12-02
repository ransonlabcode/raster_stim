# Software-first volume photostimulation listener

This checkpoint contains the first localhost-UDP implementation of the volume
photostimulation path.

## Commands

Start from the running ScanImage MATLAB session:

```matlab
addpath('C:\Code\raster_stim\matlab\PhotoStimDaqStartupProbe\production');
startPhotoStimListener(5012);
```

Send `PREP <durationSeconds>`, `ARM`, `STATUS`, and `STOP` to
`127.0.0.1:5012`. For example, `PREP 0.5` requests 500 ms and is converted to
the next whole number of volumes. The listener is
localhost-only and does not evaluate arbitrary MATLAB code.

The optional GUI can be opened with `startPhotoStimGui(hSI)`. The standard
startup script opens it automatically. PREP creates the DAQ tasks; the GUI
shows a visible action log and status error if task creation fails.

## Current test configuration

- Output: `PXI1Slot4/port0/line7`
- Frame source: `/PXI1Slot3/PXI_Trig1`
- Volume divider: `PXI1Slot4/ctr0`
- Divider output: `/PXI1Slot4/Ctr0InternalOutput`
- Diagnostic counter: `PXI1Slot4/ctr1`
- Sample rate: 1 MHz
- Default output window: volume duration minus 10 ms guard
- Default pattern: alternating high/low blocks of 10 image lines

The current live session was 512 x 512, 5 frames per volume, and approximately
166.8 ms per volume. PREP generated 156,798 samples, leaving the final 10 ms
low. PREP/ARM/STATUS/STOP were verified without starting a ScanImage grab.

Use the GUI's RESET COUNTER button before starting a grab. This starts the
continuous frame-to-volume divider while ScanImage is idle. PREP, ARM, and
stimulation STOP leave that divider running; resetting or changing its plane
count while acquisition is active is refused.

PREP and ARM are supported during an ongoing Grab once that divider and its
monitor are running and their plane count matches acquisition. PREP replaces
the stimulation output task and buffer, leaving the volume counter's phase
intact. If stimulation is playing, PREP stops it before building its replacement.
ARM starts the prepared finite task, which waits for the next hardware volume
edge. A volume edge that occurs during PREP is simply passed over; ARM does not
select a particular numbered volume. PREP/ARM do not reset the counter.

The default output sample clock is ScanImage's resonant timebase on PXI_Trig6
(approximately 1 MHz), with waveform lengths expressed in integer scanner
ticks. Each PREP uses one timing snapshot for both duration and raster building.
Counter creation/reset and changes to the divider plane count remain idle-only.

For N >= 4 frames per volume, the divider uses an initial delay of N+1
frame-clock ticks, followed by a repeating N-tick pulse period. Output uses
the rising edge: with five planes the intended trigger frames are 6, 11, 16,
and so on. The first volume is skipped. No leading blank frame is needed
(leave the calibration trigger slot at 1). The final 10 ms guard remains at
the end of each stimulated volume, in its last frame. Reset before each new
Grab to establish this startup phase. Single-plane mode continues to use
the frame clock directly.
Two- and three-frame volumes are rejected explicitly: the hardware requires
at least two low ticks and two high ticks, so this divider cannot provide
those periods. They require a different divider implementation.

## Center strip calibration

Select **Center strip 100 px (frames 1,3,5)**. With ScanImage idle, reset the
counter, PREP a record spanning several volumes, and ARM it. Configure a
logged, single-channel Grab long enough to contain the record. Use
**CALIBRATE → Start Grab** to call the normal ScanImage Grab control.

After Grab finishes, use **CALIBRATE → Analyze TIFF** with the original
ScanImage TIFF, consecutive pages from the stimulation interval, and the
acquired frame number corresponding to the DO start edge. A scope capture
of the divider and frame signals provides that frame number. The analyzer
checks acquired slots and fits pixel phase separately for both scan
directions. Accepted corrections take effect on the next PREP.

Use **CALIBRATE → Edit timing** to enter a measured trigger slot. If the
divider fires later than slot 1, playback waits at low until the next slot 1
before applying the pattern. Repeat the logged check after changing this
setting. Calibration values entered in the GUI are held for that GUI session.
Reopening the GUI retains the timing values from the controller's last
prepared record; restarting MATLAB does not restore a saved calibration.

For automated acquisition checks, the diagnostics directory contains
`runPhotoStimFrameVerification`, `fit_frame6_timing.py`, and
`inspect_frame6_verification.py`. The MATLAB diagnostic resets the divider,
prepares and arms the 1/3/5 center-strip pattern, and starts a finite logged
Grab from the UDP event callback. The Python fit averages each scan direction
separately, converts observed strip centers through the acquisition-mask
pixel edges, and fits:

```text
observed phase = offset + frameIndex * frameError + lineIndex * lineError
new correction = previous correction - fitted error
```

All three corrections must be applied: an offset alone cannot compensate
accumulated line/frame period error. These are empirical corrections for
the measured configuration and clock relationship. Repeat the acquisition
check after changing scanner timing or hardware; a short successful fit is
not proof of unlimited stability between independent clocks. Fits and
original logged images are retained with each run in V:\temp\stimtest.

Completed runs retain the final diagnostic volume-trigger count in STATUS
after the hardware tasks are released.
