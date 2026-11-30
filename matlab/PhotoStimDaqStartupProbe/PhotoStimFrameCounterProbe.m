classdef PhotoStimFrameCounterProbe < handle
    %PHOTOSTIMFRAMECOUNTERPROBE Count ScanImage frame-clock output edges.
    properties (SetAccess = private)
        hTask = []
        deviceName = 'PXI1Slot3'
        counterID = 0
        countEdgesTerm = 'PFI6'
        running = false
    end
    methods
        function obj = PhotoStimFrameCounterProbe(deviceName, counterID, countEdgesTerm)
            if nargin >= 1 && ~isempty(deviceName), obj.deviceName = deviceName; end
            if nargin >= 2 && ~isempty(counterID), obj.counterID = counterID; end
            if nargin >= 3 && ~isempty(countEdgesTerm), obj.countEdgesTerm = countEdgesTerm; end
        end
        function prepare(obj)
            obj.hTask = dabs.ni.daqmx.Task('PhotoStim_FrameCounterProbe');
            try
                obj.hTask.createCICountEdgesChan(obj.deviceName, obj.counterID, ...
                    'PhotoStimFrameCount', 'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                obj.hTask.channels(1).set('countEdgesTerm', obj.countEdgesTerm);
                obj.hTask.control('DAQmx_Val_Task_Verify');
            catch ME
                obj.stop();
                rethrow(ME);
            end
        end
        function start(obj)
            obj.hTask.start();
            obj.running = true;
        end
        function s = status(obj)
            s = struct('running',obj.running,'deviceName',obj.deviceName, ...
                'counterID',obj.counterID,'countEdgesTerm',obj.countEdgesTerm);
            try s.frameCount = obj.hTask.readCounterDataScalar(); catch, s.frameCount = NaN; end
        end
        function stop(obj)
            if ~isempty(obj.hTask)
                try obj.hTask.abort(); catch, end
                try obj.hTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hTask); catch, end
            end
            obj.hTask = [];
            obj.running = false;
        end
        function delete(obj), obj.stop(); end
    end
end
