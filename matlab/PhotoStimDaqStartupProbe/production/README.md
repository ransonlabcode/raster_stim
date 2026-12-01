# Supported photostimulation runtime

This directory is the only photostimulation directory added by
`startup/startSIWithUdpEval.m`. It owns the production controller, its DAQ
tasks, the waveform builder, GUI, and localhost command listener.

Do not add diagnostic or deprecated directories to the normal MATLAB path;
their fixed task names and hardware probes are intentionally isolated.
