# MATLAB UDP control

## One-way acquisition endpoint (5011)

Startup also runs `grabListener = startUdpGrabListener(5011)`. It uses the
same .NET OnReceive event mechanism as siListen and calls `hSI.startGrab`
directly from that event. It creates no polling timer, captures no output,
and sends no replies. It supports `TOKEN GRAB` and `TOKEN NOWAIT <code>`.
It reads the current key from `C:\temp\mlkey.txt` for each packet and binds
to `127.0.0.1`. Required external dependency:
`C:\Code\siListen\UDPWithEvents\UDPWithEvents.dll`.

`sendMatlabNowait.ps1` defaults to this endpoint. Stop it with
`grabListener.stop()`, then recreate it to load changed code. Diagnostic
queries remain on port 5010. This does not use the experiment GOGO command.

## Diagnostic evaluator endpoint (5010)

The authenticated listener binds to loopback. Its current key is stored in
`C:\temp\mlkey.txt` and changes whenever the listener restarts.

- `TOKEN GRAB`: queue `hSI.startGrab` after checking ScanImage is idle.
- `TOKEN NOWAIT <code>`: queue code in the MATLAB desktop command queue.
- `TOKEN <code>`: synchronous diagnostic query with a captured reply.
- `TOKEN TAIL <lines>`: read recent command-window output.

GRAB and NOWAIT send no reply and do not capture output. They execute after
the UDP timer callback returns, using R2019b's undocumented Java
`MLExecuteServices.consoleEval` desktop service. No extra execution timer is
created. Desktop MATLAB is required. Errors from queued code appear in the
Command Window/diary; a successful send does not establish successful Grab.
Do not retry acquisition automatically: UDP requests have no deduplication.

Send a one-way Grab from PowerShell:

```powershell
& 'C:\Code\raster_stim\matlab_udp\sendMatlabNowait.ps1' -Code "assert(strcmpi(hSI.acqState,'idle')); hSI.startGrab;"
```

The sender reads the current key and never calls Receive. Check acquisition
state, errors, and frame/volume counts separately. Avoid the synchronous
diagnostic path for acquisition commands.
