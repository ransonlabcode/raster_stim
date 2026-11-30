function ok = releasePhotoStimFrameSchedulerTasks()
%RELEASEPHOTOSTIMFRAMESCHEDULERTASKS Release only scheduler-owned tasks.
global photoStimFrameScheduledController
ok = true;
try
    if ~isempty(photoStimFrameScheduledController)
        try photoStimFrameScheduledController.stop(); catch, end
        try delete(photoStimFrameScheduledController); catch, end
    end
catch
    ok = false;
end
photoStimFrameScheduledController = [];

names = {'PhotoStim_FrameCounter','PhotoStim_Scheduled_DO'};
for i = 1:numel(names)
    try
        taskMap = dabs.ni.daqmx.Task.getTaskMap();
        if taskMap.isKey(names{i})
            t = taskMap(names{i});
            try t.abort(); catch, end
            try t.control('DAQmx_Val_Task_Unreserve'); catch, end
            try delete(t); catch, end
        end
    catch
        ok = false;
    end
end
end
