function result=testPhotoStimSameLineTaskQueue(numTasks)
% Test whether multiple DAQmx tasks can concurrently own one DO line.
% This intentionally does not involve ScanImage acquisition.
if nargin<1 || isempty(numTasks), numTasks=20; end
deviceName='PXI1Slot4'; channel='port0/line7'; sampleRate=1e6; n=10000;
tasks=cell(1,numTasks); result=struct('requestedTasks',numTasks,'preparedTasks',0,...
    'firstStartSucceeded',false,'secondStartSucceeded',false,'errorMessage','',...
    'sameLine',[deviceName '/' channel]);
try
    for k=1:numTasks
        tasks{k}=dabs.ni.daqmx.Task(sprintf('PhotoStim_SameLineQueue_%02d',k));
        tasks{k}.createDOChan(deviceName,channel);
        tasks{k}.cfgSampClkTiming(sampleRate,'DAQmx_Val_FiniteSamps',n);
        tasks{k}.cfgOutputBuffer(n);
        wf=mod(floor((0:n-1)'/(1000+k*100)),2)==0;
        tasks{k}.writeDigitalData(uint8(wf)*uint8(128),inf,false);
        tasks{k}.control('DAQmx_Val_Task_Verify');
        result.preparedTasks=k;
    end
    tasks{1}.start(); result.firstStartSucceeded=true;
    try
        tasks{2}.start(); result.secondStartSucceeded=true;
    catch ME
        result.errorMessage=getReport(ME,'basic','hyperlinks','off');
    end
catch ME
    result.errorMessage=getReport(ME,'basic','hyperlinks','off');
end
for j=1:numel(tasks)
    if ~isempty(tasks{j})
        try tasks{j}.abort(); catch, end
        try tasks{j}.control('DAQmx_Val_Task_Unreserve'); catch, end
        try delete(tasks{j}); catch, end
    end
end
end
