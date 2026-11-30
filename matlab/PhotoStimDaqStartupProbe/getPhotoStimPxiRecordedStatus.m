function s = getPhotoStimPxiRecordedStatus()
global photoStimPxiRecordedProbe
if isempty(photoStimPxiRecordedProbe)
    s = struct('exists', false);
else
    s = photoStimPxiRecordedProbe.status();
    s.exists = true;
end
end
