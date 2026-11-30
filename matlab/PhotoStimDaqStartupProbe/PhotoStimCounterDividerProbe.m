classdef PhotoStimCounterDividerProbe < handle
    %PHOTOSTIMCOUNTERDIVIDERPROBE Counter-only frame divider validation.
    properties (SetAccess = private)
        deviceName = 'PXI1Slot3'
        dividerCounterID = 0
        monitorCounterID = 1
        frameClockTerminal = '/PXI1Slot3/PFI6'
        dividerOutput = '/PXI1Slot3/Ctr0InternalOutput'
        framesPerVolume
        everyNthVolume = 2
        divideBy
        hDividerTask = []
        hMonitorTask = []
        started = false
    end
    methods
        function obj = PhotoStimCounterDividerProbe(hSI, everyNthVolume)
            obj.framesPerVolume = hSI.hStackManager.numFramesPerVolumeWithFlyback;
            if nargin >= 2 && ~isempty(everyNthVolume), obj.everyNthVolume = everyNthVolume; end
            obj.divideBy = obj.everyNthVolume * obj.framesPerVolume;
        end
        function prepare(obj)
            assert(obj.divideBy >= 2 && obj.divideBy == round(obj.divideBy), ...
                'Counter division must be an integer of at least two frame edges.');
            lowTicks = obj.divideBy - 2;
            highTicks = 2;
            obj.hDividerTask = dabs.ni.daqmx.Task('PhotoStim_CounterDivider');
            obj.hMonitorTask = dabs.ni.daqmx.Task('PhotoStim_CounterDividerMonitor');
            try
                obj.hDividerTask.createCOPulseChanTicks(obj.deviceName, obj.dividerCounterID, ...
                    'PhotoStimVolumeDivider', obj.frameClockTerminal, lowTicks, highTicks, 0);
                obj.hDividerTask.cfgImplicitTiming('DAQmx_Val_ContSamps');
                obj.hMonitorTask.createCICountEdgesChan(obj.deviceName, obj.monitorCounterID, ...
                    'PhotoStimDividerMonitor', 'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                obj.hMonitorTask.channels(1).set('countEdgesTerm', obj.dividerOutput);
                obj.hMonitorTask.control('DAQmx_Val_Task_Verify');
            catch ME
                obj.stop();
                rethrow(ME);
            end
        end
        function start(obj)
            obj.hMonitorTask.start();
            obj.hDividerTask.start();
            obj.started = true;
        end
        function s = status(obj)
            s = struct('started',obj.started,'frameClockTerminal',obj.frameClockTerminal, ...
                'dividerOutput',obj.dividerOutput,'framesPerVolume',obj.framesPerVolume, ...
                'everyNthVolume',obj.everyNthVolume,'divideBy',obj.divideBy);
            try
                v = obj.hMonitorTask.readCounterDataScalar(0,true);
                if isempty(v), s.dividerPulseCount = NaN; else, s.dividerPulseCount = double(v); end
            catch
                s.dividerPulseCount = NaN;
            end
        end
        function stop(obj)
            for h = {obj.hMonitorTask,obj.hDividerTask}
                if ~isempty(h{1})
                    try h{1}.abort(); catch, end
                    try h{1}.control('DAQmx_Val_Task_Unreserve'); catch, end
                    try delete(h{1}); catch, end
                end
            end
            obj.hMonitorTask = [];
            obj.hDividerTask = [];
            obj.started = false;
        end
        function delete(obj), obj.stop(); end
    end
end
