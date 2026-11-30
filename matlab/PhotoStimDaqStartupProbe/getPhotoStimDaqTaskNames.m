function names=getPhotoStimDaqTaskNames()
t=dabs.ni.daqmx.Task.getAllTasks();
names=cell(numel(t),1);
for k=1:numel(t), names{k}=t(k).taskName; end
end
