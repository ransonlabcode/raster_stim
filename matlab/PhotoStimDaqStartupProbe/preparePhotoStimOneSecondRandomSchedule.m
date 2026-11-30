function result = preparePhotoStimOneSecondRandomSchedule(hSI)
%PREPAREPHOTOSTIMONESECONDRANDOMSCHEDULE Prepare a long-run test schedule.
% The current volume is approximately 166.9 ms, so six volumes correspond
% to approximately 1.0014 s. The first target is volume 2 so the scheduler
% can be started before acquisition without firing on the initial trigger.
global photoStimFrameScheduledController
result = struct('success',false,'message','','status',[]);
try
    if ~isempty(photoStimFrameScheduledController)
        try delete(photoStimFrameScheduledController); catch, end
    end
    options = struct('everyNthVolume',6, ...
        'firstVolumeIndex',2, ...
        'completionMarginS',0.120, ...
        'scheduledVolumeCount',160);
    photoStimFrameScheduledController = PhotoStimFrameScheduledController(hSI, options);
    photoStimFrameScheduledController.setWaveformGenerator(@randomPhotoStimWaveform);
    photoStimFrameScheduledController.prepare();
    result.success = true;
    result.status = photoStimFrameScheduledController.status();
    result.message = 'Prepared six-volume (~1 s) random waveform schedule; not started.';
catch ME
    result.message = getReport(ME,'extended');
end
end
