function s = stopPhotoStimCounterTriggeredDO10msTest()
global photoStimCounterTriggeredDO10ms
if ~isempty(photoStimCounterTriggeredDO10ms), photoStimCounterTriggeredDO10ms.stop(); end
s = true;
end
