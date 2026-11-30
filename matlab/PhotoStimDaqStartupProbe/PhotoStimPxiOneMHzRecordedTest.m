classdef PhotoStimPxiOneMHzRecordedTest < handle
    %PHOTOSTIMPXIONEMHZRECORDEDTEST PXI DO playback with internal counters.
    % Counter 0 records DO task start events; counter 1 records DO sample
    % clock edges. No physical loopback is required.

    properties (SetAccess = private)
        hSI
        hOutputTask = []
        hStartCounter = []
        hSampleCounter = []
        deviceName = 'PXI1Slot4'
        channelName = 'port0/line7'
        triggerSource = '/PXI1Slot3/PXI_Trig1'
        startMonitorTerm = '/PXI1Slot4/do/StartTrigger'
        sampleMonitorTerm = '/PXI1Slot4/do/SampleClock'
        sampleRateHz = 1e6
        windowDurationS = 0.040
        waveform = logical.empty(0,1)
        armed = false
    end

    methods
        function obj = PhotoStimPxiOneMHzRecordedTest(hSI)
            obj.hSI = hSI;
        end

        function prepare(obj)
            n = round(obj.windowDurationS * obj.sampleRateHz);
            nToggle = round(0.010 * obj.sampleRateHz);
            obj.waveform = mod(floor((0:n-1)' / nToggle), 2) == 0;
            obj.hOutputTask = dabs.ni.daqmx.Task('PhotoStim_PXI1Slot4_Port0Line7_1MHz_Recorded');
            obj.hStartCounter = dabs.ni.daqmx.Task('PhotoStim_PXI1Slot4_DOStartMonitor');
            obj.hSampleCounter = dabs.ni.daqmx.Task('PhotoStim_PXI1Slot4_DOSampleMonitor');
            try
                obj.hStartCounter.createCICountEdgesChan(obj.deviceName, 0, ...
                    'PhotoStimDOStartCount', 'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                obj.hStartCounter.channels(1).set('countEdgesTerm', obj.startMonitorTerm);
                obj.hStartCounter.control('DAQmx_Val_Task_Verify');

                obj.hSampleCounter.createCICountEdgesChan(obj.deviceName, 1, ...
                    'PhotoStimDOSampleCount', 'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
                obj.hSampleCounter.channels(1).set('countEdgesTerm', obj.sampleMonitorTerm);
                obj.hSampleCounter.control('DAQmx_Val_Task_Verify');

                obj.hOutputTask.createDOChan(obj.deviceName, obj.channelName);
                obj.hOutputTask.cfgDigEdgeStartTrig(obj.triggerSource, 'DAQmx_Val_Rising');
                obj.hOutputTask.cfgSampClkTiming(obj.sampleRateHz, ...
                    'DAQmx_Val_FiniteSamps', numel(obj.waveform));
                obj.hOutputTask.cfgOutputBuffer(numel(obj.waveform));
                obj.hOutputTask.writeDigitalData(uint8(obj.waveform) * uint8(128), inf, false);
                obj.hOutputTask.control('DAQmx_Val_Task_Verify');
            catch ME
                obj.stop();
                rethrow(ME);
            end
        end

        function arm(obj)
            % Monitors must run before the output task can receive a frame.
            obj.hStartCounter.start();
            obj.hSampleCounter.start();
            obj.hOutputTask.start();
            obj.armed = true;
        end

        function s = status(obj)
            s = struct('armed', obj.armed, 'sampleRateHz', obj.sampleRateHz, ...
                'windowDurationS', obj.windowDurationS, 'sampleCountExpected', numel(obj.waveform), ...
                'deviceName', obj.deviceName, 'channelName', obj.channelName, ...
                'triggerSource', obj.triggerSource);
            try s.waveformTriggerCount = obj.hStartCounter.readCounterDataScalar(); catch, s.waveformTriggerCount = NaN; end
            try s.sampleClockEdgeCount = obj.hSampleCounter.readCounterDataScalar(); catch, s.sampleClockEdgeCount = NaN; end
            try s.outputGeneratedSamples = obj.hOutputTask.get('writeTotalSampPerChanGenerated'); catch, s.outputGeneratedSamples = NaN; end
            s.completedWaveformCount = floor(s.outputGeneratedSamples / numel(obj.waveform));
            s.completedWaveformCountFromClock = floor(s.sampleClockEdgeCount / numel(obj.waveform));
            try s.outputTaskDone = obj.hOutputTask.isTaskDone(); catch, s.outputTaskDone = false; end
        end

        function stop(obj)
            for h = {obj.hOutputTask, obj.hStartCounter, obj.hSampleCounter}
                if ~isempty(h{1})
                    try h{1}.abort(); catch, end
                    try h{1}.control('DAQmx_Val_Task_Unreserve'); catch, end
                    try delete(h{1}); catch, end
                end
            end
            obj.hOutputTask = [];
            obj.hStartCounter = [];
            obj.hSampleCounter = [];
            obj.armed = false;
        end

        function delete(obj)
            obj.stop();
        end
    end
end
