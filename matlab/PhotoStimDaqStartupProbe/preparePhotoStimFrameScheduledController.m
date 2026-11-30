function result = preparePhotoStimFrameScheduledController(hSI, everyNthVolume, completionMarginS, scheduledVolumeCount)
%PREPAREPHOTOSTIMFRAMESCHEDULEDCONTROLLER Prepare-only schedule validation.
global photoStimFrameScheduledController
if nargin < 2 || isempty(everyNthVolume), everyNthVolume = 1; end
if nargin < 3 || isempty(completionMarginS), completionMarginS = 1e-3; end
if nargin < 4 || isempty(scheduledVolumeCount), scheduledVolumeCount = 100; end
result = struct('success', false, 'message', '', 'status', []);
try
    if ~isempty(photoStimFrameScheduledController)
        try delete(photoStimFrameScheduledController); catch, end
    end
    options = struct('everyNthVolume',everyNthVolume, ...
        'completionMarginS',completionMarginS, ...
        'scheduledVolumeCount',scheduledVolumeCount);
    photoStimFrameScheduledController = PhotoStimFrameScheduledController(hSI, options);
    photoStimFrameScheduledController.prepare();
    result.success = true;
    result.status = photoStimFrameScheduledController.status();
    result.message = 'Prepared; frame counter not started and output not armed.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
