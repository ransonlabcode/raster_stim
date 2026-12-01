function results = testPhotoStimOutputCounterRoute()
%TESTPHOTOSTIMOUTPUTCOUNTERRoute Probe NI-DAQ routing for counting Dev1/port0/line1.
% This only creates/verifies/stops counter tasks; it does not start output.
deviceName = 'Dev1';
counterID = 1;
taskName = 'PhotoStim_OutputPulseCounter_RouteProbe';
sources = {'/Dev1/port0/line1','Dev1/port0/line1','port0/line1'};
results = repmat(struct('source','','supported',false,'error',''),numel(sources),1);
for k = 1:numel(sources)
    results(k).source = sources{k};
    task = dabs.ni.daqmx.Task(taskName);
    try
        task.createCICountEdgesChan(deviceName,counterID,[], ...
            'DAQmx_Val_CountUp','DAQmx_Val_Rising',0);
        task.channels(1).set('countEdgesTerm',sources{k});
        task.control('DAQmx_Val_Task_Verify');
        results(k).supported = true;
    catch ME
        results(k).error = ME.message;
    end
    try delete(task); catch, end
end
save('C:\temp\PhotoStimOutputCounterRouteTest.mat','results');
end
