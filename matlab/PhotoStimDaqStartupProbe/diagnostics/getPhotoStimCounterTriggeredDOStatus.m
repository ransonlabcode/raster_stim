function s = getPhotoStimCounterTriggeredDOStatus()
global photoStimCounterTriggeredDO
if isempty(photoStimCounterTriggeredDO), s=struct('exists',false); return; end
s=photoStimCounterTriggeredDO.status(); s.exists=true;
end
