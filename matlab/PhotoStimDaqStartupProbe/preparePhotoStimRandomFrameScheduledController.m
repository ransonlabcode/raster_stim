function result = preparePhotoStimRandomFrameScheduledController(hSI, completionMarginS, scheduledVolumeCount)
%PREPAREPHOTOSTIMRANDOMFRAMESCHEDULEDCONTROLLER Prepare random-pattern test.
global photoStimFrameScheduledController
if nargin < 2 || isempty(completionMarginS), completionMarginS = 1e-3; end
if nargin < 3 || isempty(scheduledVolumeCount), scheduledVolumeCount = 20; end
result = struct('success', false, 'message', '', 'status', []);
try
    if ~isempty(photoStimFrameScheduledController)
        try delete(photoStimFrameScheduledController); catch, end
    end
    options = struct('everyNthVolume',1, ...
        'completionMarginS',completionMarginS, ...
        'scheduledVolumeCount',scheduledVolumeCount);
    photoStimFrameScheduledController = PhotoStimFrameScheduledController(hSI, options);
    photoStimFrameScheduledController.setWaveformGenerator(@randomPhotoStimWaveform);
    photoStimFrameScheduledController.prepare();
    result.success = true;
    result.status = photoStimFrameScheduledController.status();
    result.message = 'Prepared every-volume random-waveform schedule; not started.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
