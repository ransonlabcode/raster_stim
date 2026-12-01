function ok = setPhotoStimStaticHigh()
%SETPHOTOSTIMSTATICHIGH Hold the photostimulation TTL line high.
global photoStimStaticHighTask
taskName='PhotoStim_StaticHigh_Test';
taskMap=dabs.ni.daqmx.Task.getTaskMap();
if taskMap.isKey(taskName), delete(taskMap(taskName)); end
if ~isempty(photoStimStaticHighTask)
    try delete(photoStimStaticHighTask); catch, end
end
photoStimStaticHighTask=dabs.ni.daqmx.Task(taskName);
photoStimStaticHighTask.createDOChan('PXI1Slot4','port0/line7');
photoStimStaticHighTask.writeDigitalData(uint8(128),inf,true);
ok=true;
end
