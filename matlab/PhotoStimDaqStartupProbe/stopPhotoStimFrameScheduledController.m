function s = stopPhotoStimFrameScheduledController()
global photoStimFrameScheduledController
if isempty(photoStimFrameScheduledController)
    s = struct('exists', false);
    return
end
s = photoStimFrameScheduledController.status();
try delete(photoStimFrameScheduledController); catch, end
photoStimFrameScheduledController = [];
s.cleaned = true;
end
