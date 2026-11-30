function s = startPhotoStimCounterDividerProbe()
global photoStimCounterDividerProbe
assert(~isempty(photoStimCounterDividerProbe),'Prepare the counter divider first.');
photoStimCounterDividerProbe.start();
s = photoStimCounterDividerProbe.status();
end
