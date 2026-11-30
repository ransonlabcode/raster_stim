function s = rearmPhotoStimPxiOneMHz()
%REARMPHOTOSTIMPXIONEMHZ Re-arm the existing task without reconfiguration.
global photoStimPxiOneMHzProbe
assert(~isempty(photoStimPxiOneMHzProbe), 'Prepare the PXI waveform first.');
s = photoStimPxiOneMHzProbe.rearm();
end
