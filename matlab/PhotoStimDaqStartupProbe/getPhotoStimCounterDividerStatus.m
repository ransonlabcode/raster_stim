function s = getPhotoStimCounterDividerStatus()
global photoStimCounterDividerProbe
if isempty(photoStimCounterDividerProbe), s = struct('exists',false); return; end
s = photoStimCounterDividerProbe.status();
s.exists = true;
end
