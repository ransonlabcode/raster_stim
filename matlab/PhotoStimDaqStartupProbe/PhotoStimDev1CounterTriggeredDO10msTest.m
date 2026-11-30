classdef PhotoStimDev1CounterTriggeredDO10msTest < handle
    properties (SetAccess=private)
        hDividerTask=[]; hOutputTask=[]
        % Same-device output avoids the unavailable Dev1-to-PXI1Slot4 route.
        outputDevice='Dev1'; outputChannel='port0/line7'
        counterDevice='Dev1'; counterID=0
        frameClockTerminal='/PXI1Slot3/PXI_Trig1'
        counterOutput='/Dev1/Ctr0InternalOutput'
        sampleRateHz=1e6; windowDurationS=0.010
        waveform=false(10000,1); divideBy=10; armed=false
    end
    methods
        function obj=PhotoStimDev1CounterTriggeredDO10msTest(counterDevice,outputDevice,outputChannel)
            if nargin>=1 && ~isempty(counterDevice), obj.counterDevice=counterDevice; end
            if nargin>=2 && ~isempty(outputDevice), obj.outputDevice=outputDevice; end
            if nargin>=3 && ~isempty(outputChannel), obj.outputChannel=outputChannel; end
            obj.counterOutput=sprintf('/%s/Ctr%dInternalOutput',obj.counterDevice,obj.counterID);
        end
        function prepare(obj,divideBy)
            if nargin>=2 && ~isempty(divideBy), obj.divideBy=divideBy; end
            n=round(obj.windowDurationS*obj.sampleRateHz);
            obj.waveform=mod(floor((0:n-1)'/round(0.005*obj.sampleRateHz)),2)==0;
            lowTicks=obj.divideBy-2; highTicks=2;
            obj.hDividerTask=dabs.ni.daqmx.Task('PhotoStim_Dev1CounterDivider');
            obj.hOutputTask=dabs.ni.daqmx.Task('PhotoStim_Dev1CounterDO10ms');
            try
                obj.hDividerTask.createCOPulseChanTicks(obj.counterDevice,obj.counterID,...
                    'PhotoStimDev1CounterPulse',obj.frameClockTerminal,lowTicks,highTicks,0);
                obj.hDividerTask.cfgImplicitTiming('DAQmx_Val_ContSamps');
                obj.hOutputTask.createDOChan(obj.outputDevice,obj.outputChannel);
                obj.hOutputTask.cfgDigEdgeStartTrig(obj.counterOutput,'DAQmx_Val_Rising');
                obj.hOutputTask.cfgSampClkTiming(obj.sampleRateHz,'DAQmx_Val_FiniteSamps',numel(obj.waveform));
                obj.hOutputTask.cfgOutputBuffer(numel(obj.waveform));
                obj.hOutputTask.writeDigitalData(uint8(obj.waveform)*uint8(128),inf,false);
                obj.hOutputTask.control('DAQmx_Val_Task_Verify');
            catch ME, obj.stop(); rethrow(ME); end
        end
        function arm(obj), obj.hOutputTask.start(); obj.hDividerTask.start(); obj.armed=true; end
        function s=status(obj)
            s=struct('armed',obj.armed,'counterDevice',obj.counterDevice,'counterID',obj.counterID,...
                'divideBy',obj.divideBy,'frameClockTerminal',obj.frameClockTerminal,...
                'counterOutput',obj.counterOutput,'outputChannel',[obj.outputDevice '/' obj.outputChannel],...
                'sampleRateHz',obj.sampleRateHz,'windowDurationS',obj.windowDurationS,'sampleCount',numel(obj.waveform));
            try s.generatedSamples=obj.hOutputTask.get('writeTotalSampPerChanGenerated'); catch, s.generatedSamples=NaN; end
            try s.outputTaskDone=obj.hOutputTask.isTaskDone(); catch, s.outputTaskDone=false; end
        end
        function stop(obj)
            for h={obj.hOutputTask,obj.hDividerTask}
                if ~isempty(h{1}), try h{1}.abort();catch,end; try h{1}.control('DAQmx_Val_Task_Unreserve');catch,end; try delete(h{1});catch,end; end
            end
            obj.hOutputTask=[]; obj.hDividerTask=[]; obj.armed=false;
        end
        function delete(obj), obj.stop(); end
    end
end
