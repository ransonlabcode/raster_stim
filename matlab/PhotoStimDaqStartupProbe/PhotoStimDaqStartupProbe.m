classdef PhotoStimDaqStartupProbe < handle
    %PHOTOSTIMDAQSTARTUPPROBE Startup-owned retriggerable photostimulation DO task.
    % The initial waveform is a 1 kHz, 40 ms diagnostic pattern. The task is
    % configured during SI startup but is not armed until arm() is called.

    properties (SetAccess = private)
        hSI
        hTask = []
        hCounterTask = []
        sampleRateHz = []
        waveform = logical.empty(0,1)
        triggerSource = ''
        configured = false
        armed = false
        lastError = ''
        frameAcquiredCount = uint64(0)
        daqDoneCount = uint64(0)
        daqBufferCompleteCount = uint64(0)
        daqErrorCount = uint64(0)
        lastDaqDoneTime = NaN
        hardwareCounterPrepared = false
        hardwareCounterRunning = false
        lastHardwareTriggerCount = NaN
        outputPulseCounter = []
        outputPulseCounterSource = ''
        outputPulseCount = NaN
        volumeFrames = NaN
        framePeriodS = NaN
        volumeDurationS = NaN
        togglePeriodS = 0.010
    end

    properties (Access = private)
        frameListener = []
    end

    properties (Constant)
        deviceName = 'Dev1'
        channelName = 'port0/line1'
        taskName = 'PhotoStim_DO_StartupProbe'
        % PCIe-6321 Port 0 hardware-timed DO limit is 1 MHz.
        defaultSampleRateHz = 1e6
    end

    methods
        function obj = PhotoStimDaqStartupProbe(hSI)
            obj.hSI = hSI;
        end

        function initialize(obj)
            assert(isempty(obj.hTask), 'PhotoStim DO task already created.');
            taskMap = dabs.ni.daqmx.Task.getTaskMap();
            assert(~taskMap.isKey(obj.taskName), ...
                'PhotoStim DO task name already exists; no task was replaced.');

            task = dabs.ni.daqmx.Task(obj.taskName);
            try
                task.createDOChan(obj.deviceName, obj.channelName);
                obj.hTask = task;
                triggerSource = obj.resolveTriggerSource();
                obj.configure(obj.defaultSampleRateHz, ...
                    obj.defaultTestWaveform(), triggerSource);
            catch ME
                try delete(task); catch, end
                obj.hTask = [];
                rethrow(ME);
            end
            fprintf('PhotoStim startup probe: configured %s on %s/%s (not armed).\n', ...
                obj.taskName, obj.deviceName, obj.channelName);
        end

        function reinitialize(obj)
            %REINITIALIZE Recreate this task after SI reloads a configuration.
            % SI 5.7 may replace optional-component instances during cfgLoad;
            % this also handles a stale handle whose DAQ task was cleared.
            if ~isempty(obj.hTask)
                try delete(obj.hTask); catch, end
                obj.hTask = [];
            end
            obj.configured = false;
            obj.armed = false;
            obj.initialize();
        end

        function configure(obj, sampleRateHz, waveform, triggerSource)
            %CONFIGURE Change timing, trigger, and buffered waveform while stopped.
            assert(~isempty(obj.hTask), 'PhotoStim DO task has not been created.');
            validateattributes(sampleRateHz, {'numeric'}, ...
                {'scalar','positive','finite'});
            validateattributes(waveform, {'logical','numeric'}, ...
                {'vector','binary','nonempty'});
            waveform = logical(waveform(:));
            assert(ischar(triggerSource) && ~isempty(triggerSource), ...
                'A trigger terminal is required.');

            obj.hTask.abort();
            obj.hTask.control('DAQmx_Val_Task_Unreserve');
            obj.hTask.cfgDigEdgeStartTrig(triggerSource, 'DAQmx_Val_Rising');
            obj.hTask.cfgSampClkTiming(sampleRateHz, ...
                'DAQmx_Val_FiniteSamps', numel(waveform));
            obj.hTask.cfgOutputBuffer(numel(waveform));
            obj.hTask.set('startTrigRetriggerable', true);
            % Do not register MATLAB DAQ callbacks here. In this SI 5.7 /
            % R2019b acquisition path, callbacks from the added output task
            % can re-enter ResonantAcqMex and cause an access violation.
            % Hardware trigger counting must use a separate counter task or
            % an external scope/photodiode.
            % Buffered line-based DO writes must use packed port values with
            % this DAQmx wrapper. Dev1/port0/line1 is bit 1, hence 0 or 2.
            packedWaveform = uint8(waveform) * uint8(2);
            obj.hTask.writeDigitalData(packedWaveform, inf, false);
            obj.hTask.control('DAQmx_Val_Task_Verify');

            obj.sampleRateHz = sampleRateHz;
            obj.waveform = waveform;
            obj.triggerSource = triggerSource;
            obj.configured = true;
            obj.armed = false;
            obj.lastError = '';
        end

        function configureVolumeTest(obj, sampleRateHz, togglePeriodS)
            %CONFIGUREVOLUMETEST Build a volume-length 10 ms stripe pattern.
            if nargin < 2 || isempty(sampleRateHz)
                sampleRateHz = obj.defaultSampleRateHz;
            end
            if nargin < 3 || isempty(togglePeriodS)
                togglePeriodS = 0.010;
            end
            obj.togglePeriodS = togglePeriodS;
            obj.configure(sampleRateHz, obj.defaultTestWaveform(), ...
                obj.resolveTriggerSource());
        end

        function triggerSource = resolveTriggerSource(obj)
            %RESOLVETRIGGERSOURCE Resolve a route usable by Dev1.
            % The PXI internal route is valid for PXI tasks but is not
            % routable to the PCIe-6321 in this machine. Prefer the physical
            % frame-clock input assigned to the Dev1 FastZ actuator.
            triggerSource = obj.hSI.hFastZ.mdfData.actuators(1).frameClockIn;
            if isempty(triggerSource)
                triggerSource = obj.hSI.hFastZ.extFrameClockTerminal;
            end
            if isempty(triggerSource)
                triggerSource = obj.hSI.hScan2D.trigFrameClkOutInternalTerm;
            end
            assert(ischar(triggerSource) && ~isempty(triggerSource), ...
                'No ScanImage frame-trigger terminal is available.');
        end

        function arm(obj)
            assert(obj.configured, 'PhotoStim DO task is not configured.');
            obj.resetCounters();
            if ~isempty(obj.frameListener)
                delete(obj.frameListener);
            end
            obj.frameListener = addlistener(obj.hSI.hUserFunctions, ...
                'frameAcquired', @obj.onFrameAcquired);
            obj.hTask.start();
            obj.armed = true;
        end

        function prepareHardwareCounter(obj)
            %PREPAREHARDWARECOUNTER Prepare a callback-free PFI0 edge counter.
            taskName = 'PhotoStim_FrameTriggerCounter';
            taskMap = dabs.ni.daqmx.Task.getTaskMap();
            if taskMap.isKey(taskName)
                delete(taskMap(taskName));
            end
            t = dabs.ni.daqmx.Task(taskName);
            try
                t.createCICountEdgesChan(obj.deviceName, 0, [], ...
                    'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                t.channels(1).set('countEdgesTerm', 'PFI0');
                t.control('DAQmx_Val_Task_Verify');
                obj.hCounterTask = t;
                obj.hardwareCounterPrepared = true;
                obj.hardwareCounterRunning = false;
            obj.lastHardwareTriggerCount = NaN;
            catch ME
                try delete(t); catch, end
                obj.hCounterTask = [];
                obj.hardwareCounterPrepared = false;
                rethrow(ME);
            end
        end

        function startHardwareCounter(obj)
            assert(obj.hardwareCounterPrepared, ...
                'Call prepareHardwareCounter first.');
            obj.hCounterTask.start();
            obj.hardwareCounterRunning = true;
        end

        function count = readHardwareTriggerCount(obj)
            assert(obj.hardwareCounterRunning, 'Hardware counter is not running.');
            count = obj.hCounterTask.readCounterDataScalar(0, true);
            if isempty(count)
                count = NaN;
            end
            obj.lastHardwareTriggerCount = count;
        end

        function stopHardwareCounter(obj)
            if ~isempty(obj.hCounterTask)
                try obj.hCounterTask.abort(); catch, end
                try delete(obj.hCounterTask); catch, end
                obj.hCounterTask = [];
            end
            obj.hardwareCounterPrepared = false;
            obj.hardwareCounterRunning = false;
        end

        function prepareOutputPulseCounter(obj, sourceTerminal)
            %PREPAREOUTPUTPULSECOUNTER Count the DO waveform via a PFI loopback.
            if nargin < 2 || isempty(sourceTerminal)
                sourceTerminal = 'PFI1';
            end
            obj.stopOutputPulseCounter();
            c = PhotoStimOutputPulseCounter(sourceTerminal);
            c.prepare();
            obj.outputPulseCounter = c;
            obj.outputPulseCounterSource = char(sourceTerminal);
            obj.outputPulseCount = NaN;
        end

        function startOutputPulseCounter(obj)
            assert(~isempty(obj.outputPulseCounter), ...
                'Call prepareOutputPulseCounter first.');
            obj.outputPulseCounter.start();
        end

        function count = readOutputPulseCount(obj)
            assert(~isempty(obj.outputPulseCounter), ...
                'Output pulse counter is not prepared.');
            count = obj.outputPulseCounter.read();
            obj.outputPulseCount = count;
        end

        function stopOutputPulseCounter(obj)
            if ~isempty(obj.outputPulseCounter)
                try obj.outputPulseCounter.stop(); catch, end
                try delete(obj.outputPulseCounter); catch, end
            end
            obj.outputPulseCounter = [];
            obj.outputPulseCounterSource = '';
        end

        function disarm(obj)
            if ~isempty(obj.hTask)
                obj.hTask.abort();
                obj.hTask.control('DAQmx_Val_Task_Unreserve');
            end
            if ~isempty(obj.frameListener)
                try delete(obj.frameListener); catch, end
                obj.frameListener = [];
            end
            obj.armed = false;
        end

        function resetCounters(obj)
            obj.frameAcquiredCount = uint64(0);
            obj.daqDoneCount = uint64(0);
            obj.daqBufferCompleteCount = uint64(0);
            obj.daqErrorCount = uint64(0);
            obj.lastDaqDoneTime = NaN;
            obj.lastError = '';
        end

        function waveform = defaultTestWaveform(obj)
            obj.framePeriodS = obj.hSI.hRoiManager.scanFramePeriod;
            obj.volumeFrames = obj.hSI.hStackManager.numFramesPerVolumeWithFlyback;
            % Before acquisition, FastZ may still be disabled even though
            % the fast stack configuration is loaded. In that state SI
            % reports one frame per volume; use the configured slice count
            % so the startup waveform still spans the eventual FastZ volume.
            if obj.hSI.hStackManager.enable && ...
                    strcmpi(char(obj.hSI.hStackManager.stackMode),'fast') && ...
                    ~obj.hSI.hFastZ.enable && obj.hSI.hStackManager.numSlices > 1
                obj.volumeFrames = obj.hSI.hStackManager.numSlices;
            end
            assert(isfinite(obj.volumeFrames) && obj.volumeFrames >= 1, ...
                'FastZ volume frame count is not finite.');
            obj.volumeDurationS = obj.volumeFrames * obj.framePeriodS;
            n = max(1,ceil(obj.volumeDurationS * obj.defaultSampleRateHz));
            samplesPerToggle = max(1,round(obj.togglePeriodS * obj.defaultSampleRateHz));
            waveform = mod(floor((0:n-1)' / samplesPerToggle),2) == 0;
        end

        function s = status(obj)
            s = struct('created', ~isempty(obj.hTask), ...
                'taskName', obj.taskName, 'deviceName', obj.deviceName, ...
                'channelName', obj.channelName, 'sampleRateHz', obj.sampleRateHz, ...
                'sampleCount', numel(obj.waveform), ...
                'volumeFrames', obj.volumeFrames, ...
                'framePeriodS', obj.framePeriodS, ...
                'volumeDurationS', obj.volumeDurationS, ...
                'togglePeriodS', obj.togglePeriodS, ...
                'triggerSource', obj.triggerSource, ...
                'configured', obj.configured, 'armed', obj.armed, ...
                'expectedFrameCount', obj.frameAcquiredCount, ...
                'frameAcquiredCount', obj.frameAcquiredCount, ...
                'daqDoneCount', obj.daqDoneCount, ...
                'daqBufferCompleteCount', obj.daqBufferCompleteCount, ...
                'daqErrorCount', obj.daqErrorCount, ...
                'hardwareTriggerCountAvailable', ~isnan(obj.lastHardwareTriggerCount), ...
                'lastHardwareTriggerCount', obj.lastHardwareTriggerCount, ...
                'daqCountSource', 'callback-free Dev1/ctr0 edge counter on PFI0', ...
                'hardwareCounterPrepared', obj.hardwareCounterPrepared, ...
                'hardwareCounterRunning', obj.hardwareCounterRunning, ...
                'outputPulseCounterPrepared', ~isempty(obj.outputPulseCounter) && obj.outputPulseCounter.prepared, ...
                'outputPulseCounterRunning', ~isempty(obj.outputPulseCounter) && obj.outputPulseCounter.running, ...
                'outputPulseCounterSource', obj.outputPulseCounterSource, ...
                'outputPulseCount', obj.outputPulseCount, ...
                'countDifference', double(obj.frameAcquiredCount) - double(obj.daqDoneCount), ...
                'bufferCountDifference', double(obj.frameAcquiredCount) - double(obj.daqBufferCompleteCount), ...
                'lastDaqDoneTime', obj.lastDaqDoneTime, ...
                'retriggerable', true, 'wroteOutput', obj.configured, ...
                'configuredClock', obj.configured, ...
                'configuredTrigger', obj.configured, 'lastError', obj.lastError);
        end

        function delete(obj)
            if ~isempty(obj.frameListener)
                try delete(obj.frameListener); catch, end
                obj.frameListener = [];
            end
            if ~isempty(obj.hTask)
                try
                    obj.disarm();
                    delete(obj.hTask);
                    obj.hTask = [];
                catch ME
                    warning('PhotoStimDaqStartupProbe:Cleanup', ...
                        'Failed to clear PhotoStim DO task: %s', ME.message);
                end
            end
            obj.stopHardwareCounter();
            obj.stopOutputPulseCounter();
        end
    end

    methods (Access = private)
        function onFrameAcquired(obj, varargin) %#ok<INUSD>
            obj.frameAcquiredCount = obj.frameAcquiredCount + 1;
        end

    end
end
