classdef PhotoStimFrameScheduledController < handle
    %PHOTOSTIMFRAMESCHEDULEDCONTROLLER Frame-counted finite waveform player.
    %
    % A continuously running counter counts ScanImage frame triggers. The
    % finite DO task is armed before precomputed target frames. Each record
    % is shorter than the complete volume, including single-plane volumes,
    % so the task can finish before the next volume boundary.

    properties (SetAccess = private)
        hSI
        hFrameCounter = []
        hOutputTask = []
        pollTimer = []

        deviceName = 'PXI1Slot4'
        outputChannel = 'port0/line7'
        % Use the verified exported ScanImage frame-clock terminal for both
        % the DO start trigger and the independent frame counter.
        frameTrigger = '/PXI1Slot3/PXI_Trig1'
        % Current ResScan frame-clock output from the live routing.
        frameCounterDeviceName = 'PXI1Slot4'
        frameCounterTerminal = '/PXI1Slot3/PXI_Trig1'
        frameCounterID = 0
        frameCounterMode = 'scanimage'
        sampleRateHz = 1e6

        framePeriodS
        framesPerVolume
        volumePeriodS
        completionMarginS = 1e-3
        waveformDurationS
        waveformSampleCount

        everyNthVolume = 1
        firstVolumeIndex = 1
        firstTargetFrame = NaN
        frameStride = NaN
        scheduledVolumeCount = 100
        targetFrameNumbers = uint64.empty(1,0)
        targetVolumeIndices = uint64.empty(1,0)

        waveformGenerator = []
        waveformVersion = uint64(0)
        running = false
        armed = false
        nextTargetIndex = 1
        completedWaveforms = 0
        missedTargets = 0
        frameCountAtLastPoll = 0
        frameCountStart = 0
        lastArmLatencyS = NaN
        lastWaveformDurationS = NaN
        armedTargetFrame = NaN
        lastError = ''
    end

    methods
        function obj = PhotoStimFrameScheduledController(hSI, options)
            obj.hSI = hSI;
            if nargin < 2, options = struct(); end
            obj.applyOptions(options);
            obj.refreshTiming();
            obj.waveformGenerator = @(volumeIndex, timing) ...
                PhotoStimFrameScheduledController.defaultWaveform(volumeIndex, timing);
        end

        function applyOptions(obj, options)
            names = {'deviceName','outputChannel','frameTrigger','frameCounterDeviceName', ...
                'frameCounterTerminal','frameCounterID', ...
                'frameCounterMode', ...
                'sampleRateHz','completionMarginS','everyNthVolume','firstVolumeIndex', ...
                'scheduledVolumeCount','firstTargetFrame','frameStride'};
            for i = 1:numel(names)
                if isfield(options, names{i}) && ~isempty(options.(names{i}))
                    obj.(names{i}) = options.(names{i});
                end
            end
            assert(obj.everyNthVolume >= 1 && obj.everyNthVolume == round(obj.everyNthVolume), ...
                'everyNthVolume must be a positive integer.');
            assert(obj.firstVolumeIndex >= 1 && obj.firstVolumeIndex == round(obj.firstVolumeIndex), ...
                'firstVolumeIndex must be a positive integer.');
            assert(obj.scheduledVolumeCount >= 1 && obj.scheduledVolumeCount == round(obj.scheduledVolumeCount), ...
                'scheduledVolumeCount must be a positive integer.');
            if ~isnan(obj.firstTargetFrame)
                assert(obj.firstTargetFrame >= 1 && obj.firstTargetFrame == round(obj.firstTargetFrame), ...
                    'firstTargetFrame must be a positive integer.');
                assert(~isnan(obj.frameStride) && obj.frameStride >= 1 && ...
                    obj.frameStride == round(obj.frameStride), ...
                    'frameStride must be a positive integer when firstTargetFrame is set.');
            end
        end

        function refreshTiming(obj)
            obj.framePeriodS = obj.hSI.hRoiManager.scanFramePeriod;
            obj.framesPerVolume = obj.hSI.hStackManager.numFramesPerVolumeWithFlyback;
            validateattributes(obj.framePeriodS, {'numeric'}, {'scalar','positive'});
            validateattributes(obj.framesPerVolume, {'numeric'}, {'scalar','positive','integer'});
            obj.volumePeriodS = obj.framePeriodS * obj.framesPerVolume;
            obj.waveformDurationS = obj.volumePeriodS - obj.completionMarginS;
            assert(obj.waveformDurationS > 0, ...
                'completionMarginS is longer than the current volume.');
            obj.waveformSampleCount = max(1, round(obj.waveformDurationS * obj.sampleRateHz));
        end

        function computeTargetFrames(obj)
            % Frame numbers are relative to the first edge seen after start().
            if ~isnan(obj.firstTargetFrame)
                firstTarget = obj.firstTargetFrame;
                stride = obj.frameStride;
            else
                firstTarget = 1 + (obj.firstVolumeIndex - 1) * obj.framesPerVolume;
                stride = obj.everyNthVolume * obj.framesPerVolume;
            end
            obj.targetFrameNumbers = uint64(firstTarget + (0:obj.scheduledVolumeCount-1) * stride);
            if ~isnan(obj.firstTargetFrame)
                obj.targetVolumeIndices = uint64(ceil(double(obj.targetFrameNumbers) / obj.framesPerVolume));
            else
                obj.targetVolumeIndices = uint64(obj.firstVolumeIndex + ...
                    (0:obj.scheduledVolumeCount-1) * obj.everyNthVolume);
            end
            obj.nextTargetIndex = 1;
        end

        function setWaveformGenerator(obj, fcn)
            assert(isa(fcn, 'function_handle'), 'waveform generator must be a function handle.');
            obj.waveformGenerator = fcn;
        end

        function prepare(obj)
            obj.assertStopped();
            obj.refreshTiming();
            obj.computeTargetFrames();
            obj.lastError = '';

            obj.hOutputTask = dabs.ni.daqmx.Task('PhotoStim_Scheduled_DO');
            try
                if strcmpi(obj.frameCounterMode, 'daq')
                    obj.hFrameCounter = dabs.ni.daqmx.Task('PhotoStim_FrameCounter');
                    obj.hFrameCounter.createCICountEdgesChan(obj.frameCounterDeviceName, obj.frameCounterID, ...
                        'PhotoStimFrameCount', 'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                    obj.hFrameCounter.channels(1).set('countEdgesTerm', obj.frameCounterTerminal);
                    obj.hFrameCounter.control('DAQmx_Val_Task_Verify');
                end
                obj.configureOutputForTarget(1);
            catch ME
                obj.lastError = getReport(ME, 'extended');
                obj.stop();
                rethrow(ME);
            end
        end

        function start(obj)
            assert(~isempty(obj.hOutputTask), ...
                'Call prepare() before start().');
            % ScanImage's framesAcquired counter is cumulative across grabs.
            % Convert it to a per-grab counter before comparing it with the
            % relative target frame numbers.
            if strcmpi(obj.frameCounterMode, 'scanimage')
                obj.frameCountStart = double(obj.hSI.hScan2D.hAcq.framesAcquired);
            else
                obj.frameCountStart = 0;
            end
            % Arm target frame 1 synchronously before ScanImage is started;
            % relying on the first timer tick can miss the first frame.
            obj.armForTarget(1);
            if ~isempty(obj.hFrameCounter), obj.hFrameCounter.start(); end
            obj.running = true;
            % Route through a validity guard. A queued MATLAB timer callback
            % can run once after stop/delete; calling obj.poll() directly in
            % that case raises "Invalid or deleted OBJECT".
            obj.pollTimer = timer('ExecutionMode','fixedSpacing','BusyMode','drop', ...
                'Period', 0.001, ...
                'TimerFcn', @(src,evt)PhotoStimFrameScheduledController.timerPollCallback(obj,src,evt));
            start(obj.pollTimer);
        end

        function startAfterAcquisition(obj)
            % Start monitoring only after ScanImage is already acquiring.
            % The output task remains configured but unarmed until the
            % frame immediately preceding the selected target frame.
            assert(~isempty(obj.hOutputTask), ...
                'Call prepare() before startAfterAcquisition().');
            assert(strcmpi(obj.hSI.acqState,'grab') || ...
                strcmpi(obj.hSI.acqState,'focus') || ...
                strcmpi(obj.hSI.acqState,'loop'), ...
                'ScanImage must already be acquiring before arming the scheduler.');
            if strcmpi(obj.frameCounterMode, 'scanimage')
                obj.frameCountStart = double(obj.hSI.hScan2D.hAcq.framesAcquired);
            else
                obj.frameCountStart = 0;
            end
            obj.configureOutputForTarget(1);
            obj.running = true;
            obj.pollTimer = timer('ExecutionMode','fixedSpacing','BusyMode','drop', ...
                'Period',0.001, ...
                'TimerFcn',@(src,evt)PhotoStimFrameScheduledController.timerPollCallback(obj,src,evt));
            start(obj.pollTimer);
        end

        function poll(obj)
            if ~obj.running, return; end
            try
                if strcmpi(obj.frameCounterMode, 'scanimage')
                    currentFrame = max(0, double(obj.hSI.hScan2D.hAcq.framesAcquired) - obj.frameCountStart);
                else
                    % Never use the default 10 s counter-read timeout from
                    % a timer callback; it can block ScanImage's thread.
                    frameRead = obj.hFrameCounter.readCounterDataScalar(0, true);
                    if isempty(frameRead), return; end
                    currentFrame = double(frameRead);
                end
                obj.frameCountAtLastPoll = currentFrame;
                if obj.nextTargetIndex > numel(obj.targetFrameNumbers)
                    return
                end

                target = double(obj.targetFrameNumbers(obj.nextTargetIndex));
                % Arm only after the counter has advanced to exactly the
                % frame immediately preceding the selected trigger frame.
                if ~obj.armed && currentFrame < target
                    if currentFrame == target - 1
                        obj.armForTarget(obj.nextTargetIndex);
                    end
                elseif obj.armed
                    if obj.hOutputTask.isTaskDone()
                        obj.completedWaveforms = obj.completedWaveforms + 1;
                        obj.armed = false;
                        obj.advanceTargetAfterCompletion();
                    end
                end

                if ~obj.armed && currentFrame >= target
                    obj.missedTargets = obj.missedTargets + 1;
                    obj.nextTargetIndex = obj.nextTargetIndex + 1;
                end
            catch ME
                obj.lastError = ME.message;
            end
        end

        function armForTarget(obj, targetIndex)
            t0 = tic;
            waveform = obj.waveformGenerator(double(obj.targetVolumeIndices(targetIndex)), obj.timingStruct());
            waveform = logical(waveform(:));
            assert(numel(waveform) == obj.waveformSampleCount, ...
                'Waveform generator returned %d samples; expected %d.', numel(waveform), obj.waveformSampleCount);
            obj.reconfigureOutput(waveform);
            obj.hOutputTask.start();
            obj.armed = true;
            obj.armedTargetFrame = double(obj.targetFrameNumbers(targetIndex));
            obj.waveformVersion = obj.waveformVersion + 1;
            obj.lastArmLatencyS = toc(t0);
            obj.lastWaveformDurationS = numel(waveform) / obj.sampleRateHz;
        end

        function reconfigureOutput(obj, waveform)
            % DAQmx does not support changing a finite DO channel/buffer in
            % place reliably after completion. Recreate only this isolated
            % output task between records; the frame counter remains live.
            if ~isempty(obj.hOutputTask)
                try obj.hOutputTask.abort(); catch, end
                try obj.hOutputTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hOutputTask); catch, end
            end
            obj.hOutputTask = dabs.ni.daqmx.Task('PhotoStim_Scheduled_DO');
            obj.hOutputTask.createDOChan(obj.deviceName, obj.outputChannel);
            obj.hOutputTask.cfgDigEdgeStartTrig(obj.frameTrigger, 'DAQmx_Val_Rising');
            obj.hOutputTask.cfgSampClkTiming(obj.sampleRateHz, ...
                'DAQmx_Val_FiniteSamps', numel(waveform));
            obj.hOutputTask.cfgOutputBuffer(numel(waveform));
            bitMask = uint8(128); % PXI1Slot4/port0/line7
            obj.hOutputTask.writeDigitalData(uint8(waveform) * bitMask, inf, false);
            obj.hOutputTask.control('DAQmx_Val_Task_Verify');
        end

        function configureOutputForTarget(obj, targetIndex)
            waveform = obj.waveformGenerator(double(obj.targetVolumeIndices(targetIndex)), obj.timingStruct());
            waveform = logical(waveform(:));
            assert(numel(waveform) == obj.waveformSampleCount, ...
                'Waveform generator returned %d samples; expected %d.', numel(waveform), obj.waveformSampleCount);
            obj.reconfigureOutput(waveform);
            obj.armed = false;
        end

        function advanceTargetAfterCompletion(obj)
            obj.nextTargetIndex = obj.nextTargetIndex + 1;
            if obj.nextTargetIndex <= numel(obj.targetFrameNumbers)
                % The next target is already precomputed. The next poll will
                % rewrite and arm when it is within one frame edge.
                obj.configureOutputForTarget(obj.nextTargetIndex);
            end
        end

        function s = status(obj)
            s = struct('running',obj.running,'armed',obj.armed, ...
                'frameCount',obj.frameCountAtLastPoll,'framesPerVolume',obj.framesPerVolume, ...
                'framePeriodS',obj.framePeriodS,'volumePeriodS',obj.volumePeriodS, ...
                'completionMarginS',obj.completionMarginS, ...
                'waveformDurationS',obj.waveformDurationS,'waveformSampleCount',obj.waveformSampleCount, ...
                'everyNthVolume',obj.everyNthVolume,'firstVolumeIndex',obj.firstVolumeIndex, ...
                'firstTargetFrame',obj.firstTargetFrame,'frameStride',obj.frameStride, ...
                'targetFrameNumbers',obj.targetFrameNumbers,'nextTargetIndex',obj.nextTargetIndex, ...
                'completedWaveforms',obj.completedWaveforms,'missedTargets',obj.missedTargets, ...
                'waveformVersion',obj.waveformVersion,'lastArmLatencyS',obj.lastArmLatencyS, ...
                'lastWaveformDurationS',obj.lastWaveformDurationS,'armedTargetFrame',obj.armedTargetFrame, ...
                'frameCountStart',obj.frameCountStart, ...
                'lastError',obj.lastError, ...
                'outputChannel',[obj.deviceName '/' obj.outputChannel], ...
                'frameTrigger',obj.frameTrigger,'frameCounterDeviceName',obj.frameCounterDeviceName, ...
                'frameCounterTerminal',obj.frameCounterTerminal,'frameCounterMode',obj.frameCounterMode);
        end

        function timing = timingStruct(obj)
            timing = struct('framePeriodS',obj.framePeriodS,'framesPerVolume',obj.framesPerVolume, ...
                'volumePeriodS',obj.volumePeriodS,'waveformDurationS',obj.waveformDurationS, ...
                'sampleRateHz',obj.sampleRateHz,'waveformSampleCount',obj.waveformSampleCount);
        end

        function stop(obj)
            obj.running = false;
            if ~isempty(obj.pollTimer)
                try stop(obj.pollTimer); catch, end
                try delete(obj.pollTimer); catch, end
            end
            obj.pollTimer = [];
            for h = {obj.hOutputTask,obj.hFrameCounter}
                if ~isempty(h{1})
                    try h{1}.abort(); catch, end
                    try h{1}.control('DAQmx_Val_Task_Unreserve'); catch, end
                    try delete(h{1}); catch, end
                end
            end
            obj.hOutputTask = [];
            obj.hFrameCounter = [];
            obj.armed = false;
        end
    end

    methods (Access = private)
        function assertStopped(obj)
            assert(~obj.running, 'Stop the controller before preparing it again.');
        end
    end

    methods (Static, Access = private)
        function timerPollCallback(obj, src, evt)
            % Timer callbacks may be queued while the owning controller is
            % being deleted. isvalid is safe for a deleted handle and avoids
            % dereferencing it in that race.
            if isempty(obj) || ~isvalid(obj)
                return
            end
            obj.poll();
        end
    end

    methods (Static, Access = private)
        function waveform = defaultWaveform(~, timing)
            % Diagnostic 10 ms high/low pattern, sized to the shortened volume.
            nToggle = max(1, round(0.010 * timing.sampleRateHz));
            waveform = mod(floor((0:timing.waveformSampleCount-1)' / nToggle), 2) == 0;
        end
    end
end
