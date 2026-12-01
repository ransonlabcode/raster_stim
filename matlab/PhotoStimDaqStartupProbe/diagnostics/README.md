# Photostimulation diagnostics

These scripts are commissioning and hardware-probe utilities. They are not
added to the normal MATLAB startup path because many create tasks on fixed
DAQ devices and use legacy task names.

Add this directory explicitly for a controlled diagnostic session, verify the
target terminal, and remove it from the path afterward. The supported runtime
API is in the sibling `production` directory.
