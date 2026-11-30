classdef PhotoStimDividerCounterVerify < handle
    properties (SetAccess=private)
        hTask=[]
        deviceName='PXI1Slot3'
        counterID=1
        countEdgesTerm='/PXI1Slot3/Ctr0InternalOutput'
        running=false
    end
    methods
        function prepare(obj)
            obj.hTask=dabs.ni.daqmx.Task('PhotoStim_DividerEdgeVerify');
            try
                obj.hTask.createCICountEdgesChan(obj.deviceName,obj.counterID,...
                    'PhotoStimDividerEdges','DAQmx_Val_CountUp','DAQmx_Val_Rising',0);
                obj.hTask.channels(1).set('countEdgesTerm',obj.countEdgesTerm);
                obj.hTask.control('DAQmx_Val_Task_Verify');
            catch ME, obj.stop(); rethrow(ME); end
        end
        function start(obj), obj.hTask.start(); obj.running=true; end
        function n=read(obj), n=obj.hTask.readCounterDataScalar(); end
        function s=status(obj)
            s=struct('running',obj.running,'deviceName',obj.deviceName,...
                'counterID',obj.counterID,'countEdgesTerm',obj.countEdgesTerm);
            try s.dividerEdges=obj.read(); catch, s.dividerEdges=NaN; end
        end
        function stop(obj)
            if ~isempty(obj.hTask)
                try obj.hTask.abort(); catch, end
                try obj.hTask.control('DAQmx_Val_Task_Unreserve'); catch, end
                try delete(obj.hTask); catch, end
            end
            obj.hTask=[]; obj.running=false;
        end
        function delete(obj), obj.stop(); end
    end
end
