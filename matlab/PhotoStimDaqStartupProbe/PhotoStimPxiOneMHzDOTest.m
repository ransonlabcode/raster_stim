classdef PhotoStimPxiOneMHzDOTest < handle
    %PHOTOSTIMPXIONEMHZDOTEST Isolated 1 MHz PXI digital-output test.
    % Uses the highest free hardware-timed Port 0 line found in the survey:
    % PXI1Slot4/port0/line7. The frame trigger is routed over the PXI
    % backplane from PXI1Slot3/PXI_Trig1.

    properties (SetAccess = private)
        hSI
        hTask = []
        deviceName = 'PXI1Slot4'
        channelName = 'port0/line7'
        triggerSource = '/PXI1Slot3/PXI_Trig1'
        sampleRateHz = 1e6
        windowDurationS = 0.040
        waveform = logical.empty(0,1)
        armed = false
        softwareRearmCount = uint64(0)
        lastSoftwareRearmLatencyS = NaN
    end

    methods
        function obj = PhotoStimPxiOneMHzDOTest(hSI)
            obj.hSI = hSI;
        end

        function prepare(obj)
            n = round(obj.windowDurationS * obj.sampleRateHz);
            nToggle = round(0.010 * obj.sampleRateHz);
            obj.waveform = mod(floor((0:n-1)' / nToggle), 2) == 0;
            obj.hTask = dabs.ni.daqmx.Task('PhotoStim_PXI1Slot4_Port0Line7_1MHz');
            try
                obj.hTask.createDOChan(obj.deviceName, obj.channelName);
                obj.hTask.cfgDigEdgeStartTrig(obj.triggerSource, 'DAQmx_Val_Rising');
                obj.hTask.cfgSampClkTiming(obj.sampleRateHz, ...
                    'DAQmx_Val_FiniteSamps', numel(obj.waveform));
                obj.hTask.cfgOutputBuffer(numel(obj.waveform));
                % Port 0 line 7 is represented by bit 7 in the byte.
                obj.hTask.writeDigitalData(uint8(obj.waveform) * uint8(128), inf, false);
                obj.hTask.control('DAQmx_Val_Task_Verify');
            catch ME
                obj.stop();
                rethrow(ME);
            end
        end

        function arm(obj)
            t0 = tic;
            obj.hTask.start();
            obj.armed = true;
            obj.lastSoftwareRearmLatencyS = toc(t0);
        end

        function s = rearm(obj)
            %REARM Re-arm the existing completed task without recreating it.
            assert(~isempty(obj.hTask), 'The output task is not prepared.');
            assert(obj.hTask.isTaskDone(), ...
                'The waveform is still running; wait for isTaskDone().');
            t0 = tic;
            % DAQmx may report the finite task done while it remains in the
            % running state. Stop it to return to a restartable state, then
            % start the same configured task again. No task recreation or
            % buffer/configuration work is performed here.
            obj.hTask.stop();
            obj.hTask.writeDigitalData(uint8(obj.waveform) * uint8(128), inf, false);
            obj.hTask.start();
            obj.armed = true;
            obj.softwareRearmCount = obj.softwareRearmCount + 1;
            obj.lastSoftwareRearmLatencyS = toc(t0);
            s = obj.status();
        end

        function s = status(obj)
            s = struct('armed', obj.armed, 'sampleRateHz', obj.sampleRateHz, ...
                'windowDurationS', obj.windowDurationS, 'sampleCount', numel(obj.waveform), ...
                'deviceName', obj.deviceName, 'channelName', obj.channelName, ...
                'triggerSource', obj.triggerSource, 'retriggerable', false, ...
                'softwareRearmCount', obj.softwareRearmCount, ...
                'lastSoftwareRearmLatencyS', obj.lastSoftwareRearmLatencyS);
            try s.generatedSamples = obj.hTask.get('writeTotalSampPerChanGenerated'); catch, s.generatedSamples = NaN; end
            try s.isTaskDone = obj.hTask.isTaskDone(); catch, s.isTaskDone = false; end
        end

        function stop(obj)
            if ~isempty(obj.hTask)
                try obj.hTask.abort(); catch, end
                try obj.hTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hTask); catch, end
            end
            obj.hTask = [];
            obj.armed = false;
        end

        function delete(obj)
            obj.stop();
        end
    end
end
