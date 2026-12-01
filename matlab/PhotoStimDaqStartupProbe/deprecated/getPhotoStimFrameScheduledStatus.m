function s = getPhotoStimFrameScheduledStatus()
global photoStimFrameScheduledController
if isempty(photoStimFrameScheduledController)
    s = struct('exists', false);
else
    s = photoStimFrameScheduledController.status();
    s.exists = true;
end
end
