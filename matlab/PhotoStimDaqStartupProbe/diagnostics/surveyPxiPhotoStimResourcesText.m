function report = surveyPxiPhotoStimResourcesText()
%SURVEYPXIPHOTOSTIMRESOURCESTEXT Return readable PXI resource inventory.
devices = {'PXI1Slot3','PXI1Slot4'};
taskMap = dabs.ni.daqmx.Task.getTaskMap();
taskNames = taskMap.keys;
lines = {};
for i = 1:numel(devices)
    dev = dabs.ni.daqmx.Device(devices{i});
    lines{end+1} = sprintf('%s (%s)', devices{i}, dev.productType); %#ok<AGROW>
    lines{end+1} = ['DOLines: ' dev.get('DOLines')]; %#ok<AGROW>
    found = false;
    for k = 1:numel(taskNames)
        t = taskMap(taskNames{k});
        if any(strcmp(t.deviceNames, devices{i}))
            found = true;
            ch = t.channels;
            chNames = arrayfun(@(c)c.chanNamePhysical, ch, 'UniformOutput', false);
            lines{end+1} = sprintf('Task: %s [%s] %s', taskNames{k}, t.taskType, strjoin(chNames, ', ')); %#ok<AGROW>
        end
    end
    if ~found, lines{end+1} = 'Tasks: none'; end %#ok<AGROW>
end
report = strjoin(lines, sprintf('\n'));
end
