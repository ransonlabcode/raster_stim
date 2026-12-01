function ok = clearPhotoStimStaticHigh()
%CLEARPHOTOSTIMSTATICHIGH Return the photostimulation TTL line low.
global photoStimStaticHighTask
taskName='PhotoStim_StaticHigh_Test';
try
    if ~isempty(photoStimStaticHighTask)
        photoStimStaticHighTask.writeDigitalData(uint8(0),inf,true);
        delete(photoStimStaticHighTask);
    end
catch
end
taskMap=dabs.ni.daqmx.Task.getTaskMap();
if taskMap.isKey(taskName), delete(taskMap(taskName)); end
photoStimStaticHighTask=[];
ok=true;
end
