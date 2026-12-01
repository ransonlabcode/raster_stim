function result = surveyPxiPhotoStimResources()
%SURVEYPXIPHOTOSTIMRESOURCES Read-only inventory of PXI DO lines and tasks.
devices = {'PXI1Slot3','PXI1Slot4'};
result = struct('device', {}, 'productType', {}, 'doLines', {}, 'taskNames', {}, 'taskChannels', {});
taskMap = dabs.ni.daqmx.Task.getTaskMap();
taskNames = taskMap.keys;

for i = 1:numel(devices)
    dev = dabs.ni.daqmx.Device(devices{i});
    item = struct();
    item.device = devices{i};
    item.productType = dev.productType;
    item.doLines = dev.get('DOLines');
    item.taskNames = {};
    item.taskChannels = {};
    for k = 1:numel(taskNames)
        t = taskMap(taskNames{k});
        if any(strcmp(t.deviceNames, devices{i}))
            item.taskNames{end+1} = taskNames{k}; %#ok<AGROW>
            ch = t.channels;
            item.taskChannels{end+1} = arrayfun(@(c)c.chanNamePhysical, ch, 'UniformOutput', false); %#ok<AGROW>
        end
    end
    result(end+1) = item; %#ok<AGROW>
end
end
