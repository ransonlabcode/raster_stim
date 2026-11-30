function s = stopPhotoStimPxiOneMHz()
%STOPPHOTOSTIMPXIONEMHZ Stop and release the one-shot PXI waveform task.
global photoStimPxiOneMHzProbe
if isempty(photoStimPxiOneMHzProbe)
    s = struct('exists',false);
    return
end
s = photoStimPxiOneMHzProbe.status();
try delete(photoStimPxiOneMHzProbe); catch, end
photoStimPxiOneMHzProbe = [];
s.cleaned = true;
end
