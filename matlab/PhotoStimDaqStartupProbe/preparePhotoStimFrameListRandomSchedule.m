function result = preparePhotoStimFrameListRandomSchedule(hSI, firstFrame, frameStride, scheduledFrameCount, completionMarginS)
%PREPAREPHOTOSTIMFRAMELISTRANDOMSCHEDULE Prepare frame-based random output.
% Example: firstFrame=6, frameStride=6 produces target frames 6,12,18,...
global photoStimFrameScheduledController
if nargin < 2 || isempty(firstFrame), firstFrame = 6; end
if nargin < 3 || isempty(frameStride), frameStride = 6; end
if nargin < 4 || isempty(scheduledFrameCount), scheduledFrameCount = 100; end
if nargin < 5 || isempty(completionMarginS), completionMarginS = 0.120; end
result = struct('success',false,'message','','status',[]);
try
    if ~isempty(photoStimFrameScheduledController)
        try delete(photoStimFrameScheduledController); catch, end
    end
    options = struct('firstTargetFrame',firstFrame, ...
        'frameStride',frameStride, ...
        'scheduledVolumeCount',scheduledFrameCount, ...
        'completionMarginS',completionMarginS);
    photoStimFrameScheduledController = PhotoStimFrameScheduledController(hSI, options);
    photoStimFrameScheduledController.setWaveformGenerator(@randomPhotoStimWaveform);
    photoStimFrameScheduledController.prepare();
    result.success = true;
    result.status = photoStimFrameScheduledController.status();
    result.message = sprintf('Prepared frame schedule: %d, %d, %d, ...', ...
        firstFrame, firstFrame + frameStride, firstFrame + 2*frameStride);
catch ME
    result.message = getReport(ME,'extended');
end
end
