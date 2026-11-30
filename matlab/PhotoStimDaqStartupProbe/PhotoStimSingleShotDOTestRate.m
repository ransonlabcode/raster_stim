classdef PhotoStimSingleShotDOTestRate < handle
    %PHOTOSTIMSINGLESHOTDOTESTRATE Finite non-retriggerable DO test at a selected rate.
    properties (SetAccess = private)
        hSI
        hTask = []
        waveform = logical.empty(0,1)
        sampleRateHz
        triggerSource = 'PFI0'
        armed = false
    end
    methods
        function obj = PhotoStimSingleShotDOTestRate(hSI,sampleRateHz)
            obj.hSI = hSI;
            obj.sampleRateHz = sampleRateHz;
        end
        function prepare(obj)
            framePeriod = obj.hSI.hRoiManager.scanFramePeriod;
            nFrames = obj.hSI.hStackManager.numFramesPerVolumeWithFlyback;
            n = ceil(framePeriod*nFrames*obj.sampleRateHz);
            nToggle = round(0.010*obj.sampleRateHz);
            obj.waveform = mod(floor((0:n-1)'/nToggle),2) == 0;
            obj.hTask = dabs.ni.daqmx.Task('PhotoStim_SingleShot_DO_1MHz_Test');
            try
                obj.hTask.createDOChan('Dev1','port0/line1');
                obj.hTask.cfgDigEdgeStartTrig(obj.triggerSource,'DAQmx_Val_Rising');
                obj.hTask.cfgSampClkTiming(obj.sampleRateHz,'DAQmx_Val_FiniteSamps',numel(obj.waveform));
                obj.hTask.cfgOutputBuffer(numel(obj.waveform));
                obj.hTask.writeDigitalData(uint8(obj.waveform)*uint8(2),inf,false);
                obj.hTask.control('DAQmx_Val_Task_Verify');
            catch ME
                try delete(obj.hTask); catch, end
                obj.hTask = [];
                rethrow(ME);
            end
        end
        function arm(obj)
            obj.hTask.start();
            obj.armed = true;
        end
        function s = status(obj)
            s = struct('armed',obj.armed,'sampleRateHz',obj.sampleRateHz, ...
                'sampleCount',numel(obj.waveform),'triggerSource',obj.triggerSource, ...
                'retriggerable',false);
            try s.generatedSamples=obj.hTask.get('writeTotalSampPerChanGenerated'); catch, s.generatedSamples=NaN; end
            try s.isTaskDone=obj.hTask.isTaskDone(); catch, s.isTaskDone=false; end
        end
        function stop(obj)
            if ~isempty(obj.hTask)
                try obj.hTask.abort(); catch, end
                try obj.hTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hTask); catch, end
            end
            obj.hTask=[];
            obj.armed=false;
        end
        function delete(obj), obj.stop(); end
    end
end
