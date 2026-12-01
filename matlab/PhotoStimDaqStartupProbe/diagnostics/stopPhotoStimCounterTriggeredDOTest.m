function s = stopPhotoStimCounterTriggeredDOTest()
global photoStimCounterTriggeredDO
if isempty(photoStimCounterTriggeredDO), s=struct('exists',false); return; end
s=photoStimCounterTriggeredDO.status();
try delete(photoStimCounterTriggeredDO); catch, end
photoStimCounterTriggeredDO=[]; s.cleaned=true;
end
