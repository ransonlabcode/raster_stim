function s = startPhotoStimCounterTriggeredDOTest()
global photoStimCounterTriggeredDO
assert(~isempty(photoStimCounterTriggeredDO),'Prepare the counter-triggered DO test first.');
photoStimCounterTriggeredDO.arm();
s = photoStimCounterTriggeredDO.status();
end
