function accepted = startPhotoStim100VolumeAsync()
%STARTPHOTOSTIM100VOLUMEASYNC Run the 100-volume probe without blocking UDP.
% The UDP evaluator returns immediately.  A MATLAB timer performs setup and
% acquisition, while a second timer monitors completion and saves results.

global hSI photoStimAsyncState
assert(isa(hSI,'scanimage.SI'), 'Global hSI is not a running ScanImage session.');
if ~isempty(photoStimAsyncState) && isfield(photoStimAsyncState,'active') && ...
        photoStimAsyncState.active
    error('A PhotoStim asynchronous test is already active.');
end

photoStimAsyncState = struct();
photoStimAsyncState.active = true;
photoStimAsyncState.stage = 'queued';
photoStimAsyncState.requestedVolumes = 100;
photoStimAsyncState.probe = [];
photoStimAsyncState.startTimer = [];
photoStimAsyncState.monitorTimer = [];
photoStimAsyncState.results = struct('success',false, ...
    'requestedVolumes',100,'completedVolumes',NaN,'completedFrames',NaN, ...
    'hardwareEdges',NaN,'volumeFrames',NaN,'volumeDurationS',NaN, ...
    'sampleRateHz',NaN,'sampleCount',NaN,'togglePeriodS',0.010, ...
    'errorMessage','','stage','queued');

t = timer('ExecutionMode','singleShot','StartDelay',0.25, ...
    'TimerFcn',@startStep,'ErrorFcn',@timerError);
photoStimAsyncState.startTimer = t;
start(t);
accepted = true;

    function startStep(~,~)
        try
            photoStimAsyncState.stage = 'configuring_task';
            photoStimAsyncState.results.stage = photoStimAsyncState.stage;

            hSI.hStackManager.framesPerSlice = 1;
            hSI.hStackManager.numVolumes = photoStimAsyncState.requestedVolumes;

            probe = PhotoStimDaqStartupProbe(hSI);
            probe.initialize();
            probe.configureVolumeTest();
            probe.arm();
            photoStimAsyncState.probe = probe;
            s = probe.status();
            photoStimAsyncState.results.volumeFrames = s.volumeFrames;
            photoStimAsyncState.results.volumeDurationS = s.volumeDurationS;
            photoStimAsyncState.results.sampleRateHz = s.sampleRateHz;
            photoStimAsyncState.results.sampleCount = s.sampleCount;

            photoStimAsyncState.stage = 'starting_scanimage';
            photoStimAsyncState.results.stage = photoStimAsyncState.stage;
            hSI.startGrab();

            photoStimAsyncState.stage = 'acquiring';
            photoStimAsyncState.results.stage = photoStimAsyncState.stage;
            m = timer('ExecutionMode','fixedSpacing','Period',0.10, ...
                'BusyMode','drop','TimerFcn',@monitorStep,'ErrorFcn',@timerError);
            photoStimAsyncState.monitorTimer = m;
            start(m);
        catch ME
            photoStimAsyncState.results.errorMessage = getReport(ME,'extended','hyperlinks','off');
            photoStimAsyncState.results.stage = photoStimAsyncState.stage;
            finish(false);
        end
    end

    function monitorStep(~,~)
        try
            if strcmpi(hSI.acqState,'idle')
                p = photoStimAsyncState.probe;
                photoStimAsyncState.results.completedVolumes = hSI.hStackManager.volumesDone;
                photoStimAsyncState.results.completedFrames = p.frameAcquiredCount;
                photoStimAsyncState.results.success = ...
                    photoStimAsyncState.results.completedVolumes == photoStimAsyncState.requestedVolumes;
                photoStimAsyncState.results.stage = 'complete';
                finish(photoStimAsyncState.results.success);
            end
        catch ME
            photoStimAsyncState.results.errorMessage = getReport(ME,'extended','hyperlinks','off');
            finish(false);
        end
    end

    function timerError(~,evt)
        photoStimAsyncState.results.errorMessage = evt.Data.Message;
        photoStimAsyncState.results.stage = 'timer_error';
    end

    function finish(ok)
        if ~photoStimAsyncState.active, return; end
        photoStimAsyncState.results.success = logical(ok);
        if isempty(photoStimAsyncState.results.stage) || ...
                strcmp(photoStimAsyncState.results.stage,'acquiring')
            photoStimAsyncState.results.stage = 'finished';
        end
        p = photoStimAsyncState.probe;
        if ~isempty(p)
            try p.disarm(); catch, end
            try p.stopHardwareCounter(); catch, end
            try delete(p); catch, end
        end
        photoStimAsyncState.probe = [];
        stopDelete(photoStimAsyncState.monitorTimer);
        stopDelete(photoStimAsyncState.startTimer);
        photoStimAsyncState.active = false;
        results = photoStimAsyncState.results;
        save('C:\temp\PhotoStim100VolumeTest.mat','results');
    end

    function stopDelete(x)
        if isempty(x), return; end
        try stop(x); catch, end
        try delete(x); catch, end
    end
end
