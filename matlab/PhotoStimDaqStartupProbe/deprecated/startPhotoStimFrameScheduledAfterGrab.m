function s = startPhotoStimFrameScheduledAfterGrab()
%STARTPHOTOSTIMFRAMESCHEDULEDAFTERGRAB Begin frame-target monitoring.
% ScanImage must already be in grab/focus/loop. The output task is not
% started here; it is armed by the scheduler at targetFrame-1.
global photoStimFrameScheduledController
assert(~isempty(photoStimFrameScheduledController), ...
    'Prepare the scheduled controller first.');
photoStimFrameScheduledController.startAfterAcquisition();
s = photoStimFrameScheduledController.status();
end
