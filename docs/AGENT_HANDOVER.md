# Agent handover: raster_stim

Current as of 2026-12-02. Read this before modifying timing, DAQ ownership,
startup, or acquisition control. This describes the current implementation,
including limitations; historical checkpoints describe earlier behavior.

## Scope and dependencies

The production repository is `C:\Code\raster_stim`, branch `main`, remote
`https://github.com/ransonlabcode/raster_stim.git`. The user restricted edits
to this repository unless additional authorization is given. Read external
ScanImage and siListen sources as needed; do not modify those repositories.

Startup command:

```text
"C:\Program Files\MATLAB\R2019b\bin\matlab.exe" -r "run('C:\Code\raster_stim\startup\startSIWithUdpEval.m')"
```

Startup starts UDP control first, initializes ScanImage with the repository
MDF, loads `C:\Users\ScanImage\Documents\SI\Ruben\fastz-5-planes_sparse_30.cfg`,
starts required legacy helpers, and opens the stimulation GUI/listener.
Dependencies intentionally retain local absolute paths: MATLAB R2019b,
ScanImage 5.7, NI-DAQmx, `C:\Code\siListen`, and its
`UDPWithEvents\UDPWithEvents.dll`. The active ScanImage source has commonly
been `C:\Program Files\Vidrio\SI57R1_2020-10-14-204934_306db24f7a`;
the agent workspace under ScanImageAggregateCompanion is not necessarily
the source MATLAB loads. Confirm `which ... -all` before diagnosing code.
Never add production, diagnostics and deprecated directories recursively:
historical classes can shadow the supported implementation.

The repository MDF disables the DAQ shutter. Resource conflicts with that
shutter and historical MATLAB crashes were central to commissioning. Do not
silently re-enable it or change other ScanImage outputs. The software does
not set up laser power, PMTs, shutters, or the AOM optical path automatically.

## Signals and counters

| Resource | Purpose | Lifetime |
| --- | --- | --- |
| PXI1Slot3/PXI_Trig1 | ScanImage frame source | Owned by ScanImage |
| PXI1Slot4/ctr0 | Frame-to-volume divider | Reset/start before each Grab; persists through stimulation STOP/PREP/ARM |
| PXI1Slot4/ctr1 | Counts ctr0 volume edges | Started before ctr0; persists with divider |
| PXI1Slot4/ctr2 | Optional TTL-arm / volume-start one-shot | Prepared per stimulation; released on STOP/completion |
| PXI1Slot4/ctr3 | GUI simulated external TTL pulse | Created by PREP only in simulation mode |
| PXI1Slot4/port0/line7 | Digital waveform to AOM gate | Finite DO task owned by controller |
| PXI_Trig6 | ScanImage FPGA resonant timebase | Owned/exported by ScanImage |
| PXI1Slot4/PFI11 | Exported ctr0 volume pulse for scope | Connected while divider is owned |

ctr2 and ctr3 use their default physical pulse terminals (PFI12 and PFI13 on
the tested card) as well as internal outputs. Do not use the output terminal
of a counter as that counter's physical external arm input. Internal-loopback
testing does not establish that a physical PFI input is wired or available.
Check live reservations and physical wiring before selecting an input.

## Why volume alignment survives mid-Grab PREP/ARM

For N >= 4 frames per volume, ctr0 generates pulses using frame-clock ticks:
`lowTicks=N-2`, `highTicks=2`, `initialDelayTicks=N+1`. The tested rising
edges for N=5 are frames 6,11,16,... . No frame edges arrive before Grab.
The first acquisition volume is intentionally skipped. A one-volume Grab
therefore cannot trigger stimulation in this configuration.

Reset/start ctr0 and its monitor while idle before **each new Grab**. Otherwise
its phase relative to the new volume can be wrong. Starting at an arbitrary
time inside Grab cannot recover that phase. Stimulation PREP, ARM and STOP
must never reset or restart this divider. ctr1 is a count of divided volume
edges, not the ScanImage software volume counter; it excludes the skipped
first volume. Software polling of it is not the timing source for playback.

Diagnostic exception: `resetVolumeCounter(true)` or
`photoStimResetVolumeCounter(hSI,true)` explicitly allows reset during Grab.
The GUI exposes it on the RESET COUNTER button's right-click menu. It stops
and invalidates stimulation tasks first, then recreates/restarts the divider
and monitor while acquisition continues. Re-PREP/ARM afterward. Status marks
`counterResetDuringGrab=true` and increments `forcedCounterResetCount`. This
does not preserve or recover plane alignment; the divided edge can now occur
at any plane. A normal idle reset clears the marker. It is intended to isolate
counter-reset effects from acquisition-restart effects. Use a pattern on all
planes or track the changed plane phase when comparing line alignment.

Single-plane mode bypasses ctr0 pulse generation and uses the frame signal
directly. Two- and three-frame volumes are explicitly rejected: the divider
requires at least two low and two high ticks. GUI plane polling occurs while
idle and can recreate the divider when the plane count changes.

## Controller lifecycle

The global `photoStimVolumeController` owns the tasks. GUI and UDP wrappers
call this same instance. Do not create another controller/task on line7.

1. **RESET COUNTER, idle:** releases/recreates the divider and monitor, starts
   the monitor, waits 5 ms, and starts the divider.
2. **PREP:** stops previous stimulation, captures live geometry/timing once,
   builds the full finite record, creates/writes/verifies DO and optional
   arm/simulator tasks. The persistent divider and monitor survive.
3. **ARM:** checks readiness, records the monitor baseline, starts DO listening,
   then starts the optional arm counter. Starts a 10 ms completion timer.
4. **Trigger/start edge:** entirely hardware. CPU polling does not start the
   record. DO advances only on resonant timebase edges.
5. **Completion:** timer observes the full generated-sample total, marks
   completion and stops/releases stimulation tasks. Final totals are retained.
6. **STOP:** aborts/releases stimulation tasks; preserves divider/monitor.
   GUI close/controller deletion calls shutdown, which also releases counters
   and scope routing and explicitly drives the output low.

PREP/ARM are supported during Grab if the existing divider and monitor are
running and match the current plane count. Guards reject missing/mismatched
counter state. PREP interrupts any active stimulation before building its
replacement; a build error can leave stimulation stopped. This is not a
waveform queue or a seamless buffer swap. Volume edges passing during PREP
are ignored; ARM chooses the next eligible edge, not a requested volume index.
Other acquisition modes such as Focus are rejected for mid-acquisition PREP/ARM.
Geometry must remain compatible between PREP and ARM; only plane count is
explicitly checked at ARM, so re-PREP after other scan-setting changes.

Tasks are stopped/aborted and unreserved before deletion. A transient safe-low
DO task still exists for interrupted playback/shutdown; normal finite completion
relies on the low tail. Do not claim all temporary safe-low tasks were removed.
Imaging output mode deliberately drives line7 continuously HIGH (ungated).
Stimulation mode uses the finite waveform. This switch is separate from
ScanImage acquisition/laser settings.

## External TTL arm and GUI Trigger

With `externalArmSource=''`, ARM waits directly for the next ctr0 volume edge.
With a nonempty source, ctr2 has TWO trigger conditions:

```text
external rising TTL -> hardware Arm Start Trigger enables ctr2
next ctr0 rising volume edge -> ctr2 Start Trigger
ctr2 one-shot pulse -> DO Start Trigger
PXI_Trig6 edges -> DO sample progression
```

ctr2 does not divide frames and need not start before Grab. It inherits volume
alignment from ctr0. Volume edges before the TTL are ignored. ctr2 has a
programmed 100 ns initial delay and a 1 us pulse; total start latency also
includes routing and waiting for the next resonant sample edge. A TTL close
to a volume boundary has not been characterized for setup/hold behavior.

The GUI defaults to **Wait for Trigger button**. Select the trigger mode
before PREP. PREP sets `simulateExternalTTL=true`, reserves ctr3, and selects
`/PXI1Slot4/Ctr3InternalOutput` as ctr2's arm source. ARM waits; **Trigger**
starts ctr3's single digital pulse (1 ms initial low/high times, zero requested
initial delay). It is actual hardware pulse generation, internally routed,
not a software call to start the waveform. The button disables after sending
one pulse. STOP/completion releases the simulator. The **Next volume on ARM**
choice clears simulation/source and restores the original behavior.

For a real external input, use MATLAB PREP options with
`simulateExternalTTL=false` and `externalArmSource='/PXI1Slot4/PFIx'`, where
PFIx is verified free. The GUI currently only offers direct and simulated
arming; another GUI PREP overrides this manual physical-input selection.
Options persist on the controller when omitted; explicitly clear the source
and disable simulation to leave external mode.

The entire record is one-shot. Later TTL/volume edges do not replay it. Use
PREP/ARM again for another request. `waitingForExternalSequence` means armed
with zero generated samples; it cannot tell whether the external TTL has
arrived but the next volume is still pending. `simulatedTTLSent` only records
the software simulator request. No separate physical TTL receipt latch is
exposed in status.

## Waveform construction and timing decisions

`buildPhotoStimResonantTTL` is the production default. An explicit `onboard`
clock option retains the older seconds-based builder. Independent nominal
1 MHz output drifted against the scanner, even with fitted period corrections.
The current external sample clock is ScanImage's exported resonant timebase,
usually `/PXI1Slot4/PXI_Trig6` (ScanImage returns the relative terminal too).
Never alter its FPGA route or reconfigure ScanImage timing just to change DO.

At the tested setting: 126 resonant ticks per full scanner period, 63 per
bidirectional line, 33264 per frame, 166320 per five-plane volume. Physical
sample rate is about 997950 Hz, not exactly 1 MHz. Rate metadata is an estimate;
hardware clock edges establish actual playback speed. Changing scanner speed
does not create independent-clock drift.

The builder uses ScanImage's actual acquisition mask at 80 MHz, cumulative
pixel boundaries, and quantizes those boundaries to resonant ticks. It does
not assume uniform time per image pixel. Forward/reverse masks and dwell-edge
ordering use `bidirectional` and `reverseLineRead`. Frame ticks are rounded
from framePeriod*resonantRate; lines are fixed integer half-periods. This
assumes ordinary full-field bidirectional 512x512 acquisition. MROI,
unidirectional scanning, odd ticks per period, and other frame sizes are not
supported by this builder. Generic masks are not yet a public GUI/API feature;
the controller supplies the implemented named patterns.

Requested duration rounds UP to a whole number of volumes. The full record
contains all those volumes; alternating-volume scheduling leaves the skipped
volumes low inside that same record. It does not change the counter divisor,
extend a retriggerable waveform, or reload a waveform each volume. Even a
sub-volume duration requests one whole-volume record. A 10 ms low guard plus
the AOM optical delay limits activity near each stimulated volume's end;
it can truncate the last plane. Patterns blank non-imaging intervals;
`allhigh` still follows the raster. `constant_high_test` fills the volume's
active window, including non-imaging intervals, with the normal ending guard.

Electrical offset is quantized as:

```text
scanOffsetTicks = round((triggerHoldOff/stateMachineLoopRate
                        + frameStartOffsetS - aomOpticalDelayS)*tickRate)
```

Holdoff already includes ScanImage's phase/window delay. Do not add linePhase
a second time. Default AOM delay is 1 us; global calibration is a separate
residual offset. GUI CALIBRATE -> Edit timing exposes the latter in us.
Negative values advance the electrical pattern.

CRITICAL: offsets and pulse boundaries have roughly **1 us tick resolution**.
Changing a field by 75 ns or 115 ns may produce exactly the same waveform.
Earlier conversation suggestions of continuously adjustable sub-tick centering
were too optimistic. The current inclusive pulse-stop indexing also means a
pulse can include its rounded end tick. Review endpoint conventions before
claiming precise mask width or subpixel accuracy.

Frame/line period correction fields remain visible in the older GUI calibration
dialog but are ignored/zeroed by the resonant builder. A true odd/even phase
correction is not implemented. The controller's global offset defaults to zero;
the tested -9.95 us value is a commissioning calibration, not a persisted
factory default. GUI captures calibration from controller timing on opening;
an already-open GUI can retain older values after remote PREP. Reopen or edit
the dialog before the next GUI PREP. Calibration is not persisted across MATLAB
restarts in a dedicated settings file.

## Validation and interpretation

Two 53-volume Grabs at -8.17 us generated identical 8316000-sample records
(50 stimulated volumes), detected all 150 expected illuminated strip frames,
and showed stable timing. The second pooled-centroid slope was about
-0.00012 px/frame. A -9.95 us run completed identically with approximately
-0.00046 px/frame. First stimulated raw frame is 6; frames 6,11,...,251
are first-plane observations across 50 stimulated volumes.

Pooled odd/even centroids can hide a large alternating-line displacement:
at -8.17 us the averaged first raw row centered near 279.7 px, and the next
near 234.0 px. At -9.95 us the first was near 255.0 px and the next near
259.2 px. A residual odd/even difference remains. Assess parity separately,
use actual ScanImage image orientation, and verify any mirroring assumption.
Stable pooled drift proves useful repeatability but not correct spatial
alignment, parity agreement, or 100-pixel mask fidelity.

The generic drift analyzer uses a fixed central ROI and thresholds tuned for
these acquisitions; clipping or displacement outside that ROI can bias it.
It assumes interleaved two-channel TIFFs, channel 1, five planes, frames 6..255.
Use the raw line averages and parity analysis for alignment. Sub-nanosecond
fitted slopes are statistical summaries, not hardware timing resolution.

The hardware arm test observed volume counts 1..5 with zero DO samples, then
sent ctr3 TTL and observed playback at count 6. It generated exactly 332640
samples and remained stopped through count 11. No physical input cable was
tested. GUI PREP/ARM/Trigger callbacks were also exercised: pulse task completed,
button disabled, and stimulation cleaned up. The full Grab test preceded
GUI integration. See `docs/checkpoints/2026-12-02-external-hardware-arm.md`.
Raw data/reports are local under `V:\temp\stimtest`, not tracked in Git.

The effective-mask preview still expects old-builder fields such as
`pixelEdgesS`; the resonant builder publishes `pixelEdgesTicks`. It may show
blank/inaccurate effective content. Ideal previews show the requested mask,
not proof of the emitted waveform. Observed frames are copied from ScanImage
display buffers, not an independent hardware capture; consult
`capturePhotoStimDisplayFrames` for its channel/plane and averaging behavior.

## Remote control and debugging rules

- 5010: authenticated, loopback MATLAB evaluator, timer serviced; read fresh
  token from `C:\temp\mlkey.txt`. Diagnostic reads, PREP/ARM and status use it.
- 5011: authenticated loopback **UDPWithEvents** .NET receive callback. Send
  `TOKEN NOWAIT hSI.startGrab;` or `TOKEN GRAB`. No reply; inspect status later.
  Always start remote Grabs through this endpoint. Never use GOGO (real
  experiment workflow) or the timer/evalc path to start acquisition.
- 5012: loopback restricted-command stimulation listener. Despite an old README
  description, it has no token authentication; it accepts PREP/ARM/STATUS/MODE/
  STOP. It currently has no Trigger or external-mode configuration command.
- Diary/tail: `C:\temp\matlab_command_window.log` and evaluator `TAIL N`.
  Do not commit authentication tokens or publish them in responses.

MATLAB can respond to UDP before ScanImage finishes loading. Wait for the
legacy `Listening` startup message and verify valid finite frame timing,
expected plane count and idle state. Commissioning startup/Grab can take tens
of seconds. Do not classify zero volume triggers during startup as a failure,
or test frame-6 triggering with only one volume. Check configured volume count
before every test and allow startup plus scan/save time.

Do not silently enable TIFF logging or modify experiment settings. Diagnostic
scripts that do change them should restore them and use unique file stems.
Do not resend Grab because the UDP command returns no reply. Check event
listener status, acquisition state, counts and output completion first.

Changes to class files do not update a live MATLAB object. While idle, close
the GUI (its callback shuts tasks down), delete the old controller, clear the
class and GUI function, recreate the controller and reopen the GUI. A stale
openPhotoStimGui closure can otherwise reference missing controls. Avoid
global clearing or `clear classes` during acquisition. Do not reset whole
DAQ devices or delete unrelated ScanImage tasks as a recovery shortcut.

## Useful entry points

- `production/PhotoStimVolumeController.m`: ownership/state, PREP/ARM, optional
  hardware gate, TTL simulator, completion and shutdown.
- `production/openPhotoStimGui.m`: GUI callbacks, timing dialog, previews.
- `production/capturePhotoStimVolumeTiming.m`: plain live timing snapshot.
- `production/buildPhotoStimResonantTTL.m`: production tick-domain builder.
- `production/buildPhotoStimPlaceholderVolumeTTL.m`: onboard-clock fallback.
- `diagnostics/test_external_arm.py`: live hardware arm sequence test.
- `diagnostics/analyze_resonant_clock50.py`: pooled strip stability analysis.
- `docs/checkpoints/`: historical tests and known calibration limitations.

All abbreviated production/diagnostics paths above are under
`matlab/PhotoStimDaqStartupProbe/`. Preserve the working hardware clock and
persistent divider while improving calibration, UI or remote triggering.
