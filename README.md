# raster_stim

MATLAB/ScanImage software for preparing and testing raster-synchronised digital photostimulation waveforms.

For the current architecture, design decisions, operating sequence and known
limitations, read the [agent handover](docs/AGENT_HANDOVER.md). It supersedes
historical workflow descriptions below where they differ.

The current implementation includes:

- 1 MHz hardware-timed digital TTL output on a selected DAQ line.
- Frame-clock division to produce one trigger per volume.
- A persistent volume counter that is reset before acquisition.
- A per-ARM counter baseline so previous acquisitions do not terminate a new run.
- Every-volume and every-other-volume schedules.
- Stripes, 100-pixel checkerboard, all-high pixel patterns, and a laser/PMT-off constant-high scope test mode.
- Ideal and effective sampled-mask previews.
- A software GUI and authenticated MATLAB UDP listener.

This code is intended for commissioning with the laser and PMTs disabled. It does not configure the AOM optical path automatically.

## Repository layout

```text
matlab/PhotoStimDaqStartupProbe/production/
                                   Supported controller, GUI, waveform, and listener API
matlab/PhotoStimDaqStartupProbe/diagnostics/
                                   Hardware probes and commissioning scripts; not on startup path
matlab/PhotoStimDaqStartupProbe/deprecated/
                                   Retained historical implementations; not on startup path
matlab_udp/                        Authenticated MATLAB UDP evaluator
startup/startSIWithUdpEval.m       ScanImage startup entry point
config/Machine_Data_File_PhotoStimulation.m
                                   Photostimulation machine data file
examples/                          Example MDF with the DAQ shutter disabled
```

## Requirements

- MATLAB R2019b.
- ScanImage 5.7-compatible source tree and `dabs.ni.daqmx` support.
- NI-DAQmx installed and visible to MATLAB.
- A configured ScanImage resonant acquisition.
- The current tested hardware route:
  - frame source: `/PXI1Slot3/PXI_Trig1`
  - divider: `PXI1Slot4/ctr0`
  - exported volume pulse: `/PXI1Slot4/Ctr0InternalOutput` routed to `/PXI1Slot4/PFI11`
  - counter monitor: `PXI1Slot4/ctr1`
  - photostimulation output: `PXI1Slot4/port0/line7`

Verify these terminals and the physical PFI11 wiring against the local hardware before enabling output.

## Installation

1. Use the repository startup script to add the required paths, load the
   repository MDF, and start the GUI/listeners:

   ```text
   "C:\Program Files\MATLAB\R2019b\bin\matlab.exe" -r "run('C:\Code\raster_stim\startup\startSIWithUdpEval.m')"
   ```

   The script adds the repository's `matlab_udp` and production photostimulation
   directory. It intentionally retains the separate `C:\Code\siListen` path
   as a required external dependency for the legacy ScanImage helper functions
   (`siListener`, `zfocus`, and `setBeamCalibration`). Startup checks that this
   dependency and each helper are present before continuing.

2. Ensure the ScanImage source tree is already on the MATLAB path. The code calls:

   ```matlab
   scanimage.util.computeresscanmask
   dabs.ni.daqmx.Task
   ```

3. Review the example MDF before using it. The included example disables the ScanImage DAQ shutter to avoid the known shared-resource conflict between the shutter task on `PXI1Slot4/PFI12` and the hardware-timed digital output task on `PXI1Slot4/port0/line7`.

4. The repository startup script opens the GUI and starts the authenticated
   photostimulation listener on port 5012. The main evaluator runs on port
   5010; both listeners are loopback-only, and the main evaluator token must
   remain private.

## Basic workflow

With laser and PMTs off:

```matlab
% The startup command above performs this setup automatically.
```

In the GUI:

1. Select a pattern, stimulation schedule, and trigger mode before PREP.
2. Press **RESET COUNTER** while ScanImage is idle. This starts the monitor first, waits the configured lead time, then starts the frame divider.
3. Press **PREP** to build and load the waveform.
4. Press **ARM**. **Wait for Trigger button** is the default trigger mode.
5. Start a ScanImage grab, then press **Trigger** to send the simulated hardware
   TTL. Playback starts at the next aligned volume edge. **Next volume on ARM**
   is available for automatic operation. PREP/ARM can also run during Grab when
   the previously started volume counter remains aligned.
6. Use **STOP** to stop stimulation output. The persistent volume counter is deliberately left running.

The GUI displays the absolute hardware volume count separately from the stimulation-relative count. `generatedSamples` is only meaningful while the output task is armed; after completion the final value is retained.

## Safety and hardware notes

- Begin with the laser and PMTs disabled and verify the TTL on an oscilloscope or isolated input.
- Do not assume a DAQ terminal is free from the ScanImage task list alone; verify wiring and DAQmx reservations.
- The shutter-disabled MDF is suitable only when the experiment’s beam-safety procedure is handled externally.
- Reset the volume counter after changing the number of planes or other acquisition geometry.
- Do not change the divider configuration during acquisition.

## Validation

The effective preview accounts for the resonant dwell allocation and the selected output sample rate. At 1 MHz, coarse patterns such as 100-pixel checks are representable with quantized edges, but individual-pixel stimulation is not.

The package contains diagnostic scripts, but hardware tests should be run only with the relevant output disconnected or safely monitored until timing and electrical levels have been verified.

Diagnostic scripts are not added to the normal startup path. To run one
deliberately, add `matlab/PhotoStimDaqStartupProbe/diagnostics` to the MATLAB
path for that session and remove it afterward. The deprecated directory is
retained for reference only.
