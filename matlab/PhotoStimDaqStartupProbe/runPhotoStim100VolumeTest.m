function results = runPhotoStim100VolumeTest(useHardwareCounter)
%RUNPHOTOSTIM100VOLUMETEST Run one clean 100-volume waveform test.
% The task is created after the final ScanImage configuration is loaded,
% armed once, and cleaned up in all exit paths. No DAQ callbacks are used.

if nargin < 1
    useHardwareCounter = false;
end

global hSI
assert(isa(hSI,'scanimage.SI'), 'Global hSI is not a running ScanImage session.');

% startSIWithUdpEval exposes hSI before its post-startup cfgLoadConfig call
% has fully propagated into the stack manager. Do not build a waveform from
% that transient one-frame state.
tConfig = tic;
while ~(strcmpi(char(hSI.hStackManager.stackMode),'fast') && ...
        hSI.hStackManager.numSlices > 1)
    drawnow;
    pause(0.05);
    if toc(tConfig) > 30
        error('Timed out waiting for the final FastZ stack configuration.');
    end
end

probe = PhotoStimDaqStartupProbe(hSI);
results = struct('success',false,'requestedVolumes',100, ...
    'completedVolumes',NaN,'completedFrames',NaN,'hardwareEdges',NaN, ...
    'volumeFrames',NaN,'volumeDurationS',NaN,'sampleRateHz',NaN, ...
    'sampleCount',NaN,'togglePeriodS',0.010,'errorMessage','');

try
    hSI.hStackManager.framesPerSlice = 1;
    hSI.hStackManager.numVolumes = results.requestedVolumes;
    hSI.startGrab();

    % Let ScanImage complete acquisition startup before reserving the
    % additional DO/counter routes. The output remains frame-triggered; this
    % only avoids competing with ScanImage's own start-time resource setup.
    tArm = tic;
    while strcmpi(hSI.acqState,'idle')
        drawnow;
        pause(0.02);
        if toc(tArm) > 10
            error('ScanImage did not enter acquisition after startGrab.');
        end
    end

    % Allocate the extra DAQ task only after ScanImage has reserved and
    % started its own acquisition resources.
    probe.initialize();
    probe.configureVolumeTest();
    s = probe.status();
    results.volumeFrames = s.volumeFrames;
    results.volumeDurationS = s.volumeDurationS;
    results.sampleRateHz = s.sampleRateHz;
    results.sampleCount = s.sampleCount;

    if useHardwareCounter
        probe.prepareHardwareCounter();
        probe.startHardwareCounter();
    end
    probe.arm();

    % SI 5.7 returns from startGrab after arming the acquisition. Wait for
    % the asynchronous Grab to finish before reading counters or cleanup.
    tStart = tic;
    timeoutS = max(60, results.requestedVolumes * ...
        results.volumeDurationS * 3);
    while ~strcmpi(hSI.acqState,'idle')
        drawnow;
        pause(0.05);
        if toc(tStart) > timeoutS
            error('Timed out waiting for the 100-volume Grab to complete.');
        end
    end

    results.completedVolumes = hSI.hStackManager.volumesDone;
    results.completedFrames = probe.frameAcquiredCount;
    if useHardwareCounter
        results.hardwareEdges = probe.readHardwareTriggerCount();
    end
    results.success = results.completedVolumes == results.requestedVolumes;
catch ME
    results.errorMessage = getReport(ME,'extended','hyperlinks','off');
end

try probe.disarm(); catch, end
try probe.stopHardwareCounter(); catch, end
try delete(probe); catch, end

save('C:\temp\PhotoStim100VolumeTest.mat','results');
end
