function names=cleanupPhotoStimSameLineQueueTasks()
map=dabs.ni.daqmx.Task.getTaskMap();
names={'PhotoStim_SameLineQueue_01','PhotoStim_SameLineQueue_02'};
for k=1:numel(names)
    if map.isKey(names{k}), delete(map(names{k})); end
end
end
