function s=stopPhotoStimDev1CounterTriggeredDO10msTest()
global photoStimDev1CounterTriggeredDO10ms
if ~isempty(photoStimDev1CounterTriggeredDO10ms), photoStimDev1CounterTriggeredDO10ms.stop(); end
s=true;
end
