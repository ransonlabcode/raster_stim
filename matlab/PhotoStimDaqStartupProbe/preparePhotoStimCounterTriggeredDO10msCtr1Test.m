function s=preparePhotoStimCounterTriggeredDO10msCtr1Test(divideBy)
global photoStimCounterTriggeredDO10msCtr1
if nargin<1 || isempty(divideBy), divideBy=10; end
photoStimCounterTriggeredDO10msCtr1=PhotoStimCounterTriggeredDO10msCtr1Test();
photoStimCounterTriggeredDO10msCtr1.prepare(divideBy); s=photoStimCounterTriggeredDO10msCtr1.status();
end
