classdef PhotoStimEveryOtherVolumeTest < handle
    %PHOTOSTIMEVERYOTHERVOLUMETEST Hardware frame-divider photostimulation test.
    %
    % Frame edges on Dev1/PFI0 clock counter 1.  The counter emits one
    % internal pulse every 2*framesPerVolume edges.  The finite digital
    % waveform is started by that internal counter output, so stimulation
    % occurs on every other volume without MATLAB re-arm latency.

    properties (SetAccess = private)
        hSI
        sampleRateHz = 1e6
        windowDurationS = 0.040
        deviceName = 'Dev1'
        counterID = 1
        frameTrigger = '/Dev1/PFI0'
        dividerOutput
        divideBy
        framesPerVolume
        waveform = logical.empty(0,1)
        hDividerTask = []
        hOutputTask = []
        armed = false
    end

    methods
        function obj = PhotoStimEveryOtherVolumeTest(hSI, sampleRateHz, counterID)
            obj.hSI = hSI;
            if nargin >= 2 && ~isempty(sampleRateHz), obj.sampleRateHz = sampleRateHz; end
            if nargin >= 3 && ~isempty(counterID), obj.counterID = counterID; end
            obj.dividerOutput = sprintf('/%s/Ctr%dInternalOutput', obj.deviceName, obj.counterID);
        end

        function prepare(obj)
            obj.framesPerVolume = obj.hSI.hStackManager.numFramesPerVolumeWithFlyback;
            assert(isscalar(obj.framesPerVolume) && obj.framesPerVolume >= 1 && ...
                obj.framesPerVolume == round(obj.framesPerVolume), ...
                'Invalid frames-per-volume value.');
            obj.divideBy = 2 * obj.framesPerVolume;

            n = round(obj.windowDurationS * obj.sampleRateHz);
            nToggle = round(0.010 * obj.sampleRateHz);
            obj.waveform = mod(floor((0:n-1)' / nToggle), 2) == 0;

            obj.hDividerTask = dabs.ni.daqmx.Task('PhotoStim_EveryOtherVolume_Divider');
            obj.hOutputTask = dabs.ni.daqmx.Task('PhotoStim_EveryOtherVolume_DO');
            try
                % One high input-clock tick once per two volumes.
                % NI-DAQ requires at least two source-clock ticks for both
                % phases of a ticks-defined counter pulse.
                lowTicks = obj.divideBy - 2;
                highTicks = 2;
                obj.hDividerTask.createCOPulseChanTicks(obj.deviceName, obj.counterID, ...
                    'PhotoStimVolumeDivider', obj.frameTrigger, lowTicks, highTicks, 0);
                obj.hDividerTask.cfgImplicitTiming('DAQmx_Val_ContSamps');

                obj.hOutputTask.createDOChan(obj.deviceName, 'port0/line1');
                obj.hOutputTask.cfgDigEdgeStartTrig(obj.dividerOutput, 'DAQmx_Val_Rising');
                obj.hOutputTask.cfgSampClkTiming(obj.sampleRateHz, ...
                    'DAQmx_Val_FiniteSamps', numel(obj.waveform));
                obj.hOutputTask.cfgOutputBuffer(numel(obj.waveform));
                obj.hOutputTask.writeDigitalData(uint8(obj.waveform) * uint8(2), inf, false);
                obj.hOutputTask.control('DAQmx_Val_Task_Verify');
            catch ME
                obj.stop();
                rethrow(ME);
            end
        end

        function arm(obj)
            % Arm the finite output before enabling the divider.
            obj.hOutputTask.start();
            obj.hDividerTask.start();
            obj.armed = true;
        end

        function s = status(obj)
            s = struct('armed', obj.armed, 'sampleRateHz', obj.sampleRateHz, ...
                'windowDurationS', obj.windowDurationS, 'sampleCount', numel(obj.waveform), ...
                'framesPerVolume', obj.framesPerVolume, 'divideBy', obj.divideBy, ...
                'frameTrigger', obj.frameTrigger, 'dividerOutput', obj.dividerOutput, ...
                'outputChannel', [obj.deviceName '/port0/line1']);
            try s.outputGeneratedSamples = obj.hOutputTask.get('writeTotalSampPerChanGenerated'); catch, s.outputGeneratedSamples = NaN; end
            try s.outputTaskDone = obj.hOutputTask.isTaskDone(); catch, s.outputTaskDone = false; end
            try s.dividerTaskDone = obj.hDividerTask.isTaskDone(); catch, s.dividerTaskDone = false; end
        end

        function stop(obj)
            for h = {obj.hOutputTask, obj.hDividerTask}
                if ~isempty(h{1})
                    try h{1}.abort(); catch, end
                    try h{1}.control('DAQmx_Val_Task_Unreserve'); catch, end
                    try delete(h{1}); catch, end
                end
            end
            obj.hOutputTask = [];
            obj.hDividerTask = [];
            obj.armed = false;
        end

        function delete(obj)
            obj.stop();
        end
    end
end
