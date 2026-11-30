function s = getPhotoStimFrameCounterProbeStatus()
global photoStimFrameCounterProbe
if isempty(photoStimFrameCounterProbe), s = struct('exists',false); else
    s = photoStimFrameCounterProbe.status(); s.exists = true;
end
end
