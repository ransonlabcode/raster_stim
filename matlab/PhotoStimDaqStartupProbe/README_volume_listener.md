# Software-first volume photostimulation listener

This checkpoint contains the first localhost-UDP implementation of the volume
photostimulation path.

## Commands

Start from the running ScanImage MATLAB session:

```matlab
addpath('C:\Code\PhotoStimDaqStartupProbe');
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
- Physical volume-pulse output: `/PXI1Slot4/PFI11`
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

This is intentionally a software-first placeholder pattern. The next stage is
to pass a frame/volume mask into the builder and validate the trigger count and
optical timing during a controlled acquisition with the laser and PMTs off.

Completed runs retain the final diagnostic volume-trigger count in STATUS
after the hardware tasks are released.
