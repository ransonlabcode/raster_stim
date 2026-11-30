function s = startPhotoStimFrameScheduledController()
global photoStimFrameScheduledController
% The scheduler must be started after ScanImage enters acquisition. It then
% waits for targetFrame-1 before arming the finite output task.
photoStimFrameScheduledController.startAfterAcquisition();
s = photoStimFrameScheduledController.status();
end
