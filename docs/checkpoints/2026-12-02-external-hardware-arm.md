# External hardware arm verification

Counter 2 was configured with counter 3's digital pulse as its Arm Start
Trigger and the persistent counter 0 volume signal as its Start Trigger.
Its single output pulse starts the finite resonant-clock DO record on line 7.
The test ran a 100-volume Grab through UDPWithEvents port 5011, with logging
temporarily disabled and acquisition settings restored afterward.

Observed hardware sequence:

| State | Volume counter | Generated DO samples |
| --- | ---: | ---: |
| Before test TTL | 5 | 0 |
| First playback observed after TTL | 6 | 133637 |
| Record complete | 8 | 332640 |
| Later volume edges | 11 | 332640 |

Thus volume edges alone did not start playback; the controlled digital TTL
enabled playback on the next observed volume count. The complete finite
record played once and did not replay on later volume edges. This verifies
the internal routing and hardware trigger sequence. It does not measure
sub-microsecond latency or validate an externally wired PFI input.

The test pulse task was stopped, unreserved and deleted. ScanImage was left
idle, stimulation unarmed, and normal next-volume arming selected again.
Raw test report: `V:\temp\stimtest\external_arm_test.json`.

Future external wiring uses a verified free PFI input in `externalArmSource`
instead of `/PXI1Slot4/Ctr3InternalOutput`. The GUI retains its existing ARM
button; external mode is currently selected through PREP options in MATLAB.
