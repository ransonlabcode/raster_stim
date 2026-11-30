function s = stopPhotoStimPxiRecordedTest()
global photoStimPxiRecordedProbe
if isempty(photoStimPxiRecordedProbe)
    s = struct('exists', false);
    return
end
s = photoStimPxiRecordedProbe.status();
try delete(photoStimPxiRecordedProbe); catch, end
photoStimPxiRecordedProbe = [];
s.cleaned = true;
end
