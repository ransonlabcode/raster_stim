function s=stopPhotoStimCounterTriggeredDO10msCtr1Test()
global photoStimCounterTriggeredDO10msCtr1
if ~isempty(photoStimCounterTriggeredDO10msCtr1), photoStimCounterTriggeredDO10msCtr1.stop(); end
s=true;
end
