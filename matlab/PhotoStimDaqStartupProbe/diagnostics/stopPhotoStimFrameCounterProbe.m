function s = stopPhotoStimFrameCounterProbe()
global photoStimFrameCounterProbe
if isempty(photoStimFrameCounterProbe), s = struct('exists',false); return; end
s = photoStimFrameCounterProbe.status();
try delete(photoStimFrameCounterProbe); catch, end
photoStimFrameCounterProbe = [];
s.cleaned = true;
end
