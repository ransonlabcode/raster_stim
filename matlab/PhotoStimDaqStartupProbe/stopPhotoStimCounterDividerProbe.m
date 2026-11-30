function s = stopPhotoStimCounterDividerProbe()
global photoStimCounterDividerProbe
if isempty(photoStimCounterDividerProbe), s = struct('exists',false); return; end
s = photoStimCounterDividerProbe.status();
try delete(photoStimCounterDividerProbe); catch, end
photoStimCounterDividerProbe = [];
s.cleaned = true;
end
