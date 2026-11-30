function s = getPhotoStimPxiOneMHzStatus()
global photoStimPxiOneMHzProbe
if isempty(photoStimPxiOneMHzProbe)
    s = struct('exists', false);
else
    s = photoStimPxiOneMHzProbe.status();
    s.exists = true;
end
end
