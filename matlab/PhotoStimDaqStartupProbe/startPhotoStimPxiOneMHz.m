function s = startPhotoStimPxiOneMHz()
%STARTPHOTOSTIMPXIONEMHZ Arm the prepared finite PXI waveform.
% No timer, frame counter, or re-arm logic is used. The task is armed once
% and starts on the configured frame-trigger edge.
global photoStimPxiOneMHzProbe
assert(~isempty(photoStimPxiOneMHzProbe), ...
    'Call testPhotoStimPxiOneMHzPrepare(hSI) first.');
photoStimPxiOneMHzProbe.arm();
s = photoStimPxiOneMHzProbe.status();
end
