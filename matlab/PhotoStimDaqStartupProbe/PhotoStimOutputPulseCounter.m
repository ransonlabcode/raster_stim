classdef PhotoStimOutputPulseCounter < handle
    %PHOTOSTIMOUTPUTPULSECOUNTER Count pulses observed on a DO loopback.
    % The PCIe-6321 does not expose Dev1/port0/line1 as an internal
    % counter source. Connect the DO line to a free PFI terminal, normally
    % PFI1, and use that terminal as sourceTerminal.

    properties (SetAccess = private)
        deviceName = 'Dev1'
        counterID = 1
        sourceTerminal = 'PFI1'
        taskName = 'PhotoStim_OutputPulseCounter'
        hTask = []
        prepared = false
        running = false
        lastCount = NaN
    end

    methods
        function obj = PhotoStimOutputPulseCounter(sourceTerminal)
            if nargin >= 1 && ~isempty(sourceTerminal)
                obj.sourceTerminal = char(sourceTerminal);
            end
        end

        function prepare(obj)
            assert(isempty(obj.hTask), 'Output pulse counter is already created.');
            taskMap = dabs.ni.daqmx.Task.getTaskMap();
            assert(~taskMap.isKey(obj.taskName), ...
                'Output pulse counter task name already exists.');
            task = dabs.ni.daqmx.Task(obj.taskName);
            try
                task.createCICountEdgesChan(obj.deviceName,obj.counterID,[], ...
                    'DAQmx_Val_CountUp','DAQmx_Val_Rising',0);
                task.channels(1).set('countEdgesTerm',obj.sourceTerminal);
                task.control('DAQmx_Val_Task_Verify');
                obj.hTask = task;
                obj.prepared = true;
                obj.lastCount = NaN;
            catch ME
                try delete(task); catch, end
                rethrow(ME);
            end
        end

        function start(obj)
            assert(obj.prepared, 'Call prepare() before start().');
            obj.hTask.start();
            obj.running = true;
        end

        function count = read(obj)
            assert(obj.running, 'Output pulse counter is not running.');
            count = obj.hTask.readCounterDataScalar(0,true);
            obj.lastCount = count;
        end

        function stop(obj)
            if ~isempty(obj.hTask)
                try obj.hTask.abort(); catch, end
                try obj.hTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hTask); catch, end
            end
            obj.hTask = [];
            obj.prepared = false;
            obj.running = false;
        end

        function s = status(obj)
            s = struct('deviceName',obj.deviceName, ...
                'counterID',obj.counterID, ...
                'sourceTerminal',obj.sourceTerminal, ...
                'taskName',obj.taskName, ...
                'prepared',obj.prepared, ...
                'running',obj.running, ...
                'lastCount',obj.lastCount, ...
                'requiresPhysicalLoopback',true, ...
                'outputTerminal','Dev1/port0/line1');
        end

        function delete(obj)
            obj.stop();
        end
    end
end
