classdef PhotoStimSingleShotDOTest < handle
    %PHOTOSTIMSINGLESHOTDOTEST One finite, non-retriggerable DO playback.

    properties (SetAccess = private)
        hSI
        hTask = []
        waveform = logical.empty(0,1)
        % PCIe-6321 Port 0 hardware-timed DO limit is 1 MHz.
        sampleRateHz = 1e6
        triggerSource = 'PFI0'
        armed = false
    end

    methods
        function obj = PhotoStimSingleShotDOTest(hSI)
            obj.hSI = hSI;
        end

        function prepare(obj)
            assert(isempty(obj.hTask),'Single-shot task already exists.');
            obj.waveform = obj.makeWaveform();
            obj.hTask = dabs.ni.daqmx.Task('PhotoStim_SingleShot_DO_Test');
            try
                obj.hTask.createDOChan('Dev1','port0/line1');
                obj.hTask.cfgDigEdgeStartTrig(obj.triggerSource,'DAQmx_Val_Rising');
                obj.hTask.cfgSampClkTiming(obj.sampleRateHz, ...
                    'DAQmx_Val_FiniteSamps',numel(obj.waveform));
                obj.hTask.cfgOutputBuffer(numel(obj.waveform));
                % Deliberately do not set startTrigRetriggerable. The
                % default is a single hardware start per arm.
                obj.hTask.writeDigitalData(uint8(obj.waveform)*uint8(2),inf,false);
                obj.hTask.control('DAQmx_Val_Task_Verify');
            catch ME
                try delete(obj.hTask); catch, end
                obj.hTask = [];
                rethrow(ME);
            end
        end

        function arm(obj)
            assert(~isempty(obj.hTask),'Call prepare first.');
            obj.hTask.start();
            obj.armed = true;
        end

        function s = status(obj)
            s = struct('armed',obj.armed,'sampleRateHz',obj.sampleRateHz, ...
                'sampleCount',numel(obj.waveform),'triggerSource',obj.triggerSource, ...
                'retriggerable',false);
            if ~isempty(obj.hTask)
                try s.generatedSamples = obj.hTask.get('writeTotalSampPerChanGenerated'); catch, s.generatedSamples = NaN; end
                try s.isTaskDone = obj.hTask.isTaskDone(); catch, s.isTaskDone = false; end
            else
                s.generatedSamples = NaN;
                s.isTaskDone = false;
            end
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

    methods (Access = private)
        function w = makeWaveform(obj)
            framePeriod = obj.hSI.hRoiManager.scanFramePeriod;
            nFrames = obj.hSI.hStackManager.numFramesPerVolumeWithFlyback;
            n = max(1,ceil(framePeriod*nFrames*obj.sampleRateHz));
            nToggle = round(0.010*obj.sampleRateHz);
            w = mod(floor((0:n-1)'/nToggle),2) == 0;
        end
    end
end
