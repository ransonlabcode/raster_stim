function s = preparePhotoStimCounterTriggeredDO10msTest(divideBy)
global photoStimCounterTriggeredDO10ms
if nargin < 1 || isempty(divideBy), divideBy = 10; end
photoStimCounterTriggeredDO10ms = PhotoStimCounterTriggeredDO10msTest();
photoStimCounterTriggeredDO10ms.prepare(divideBy);
s = photoStimCounterTriggeredDO10ms.status();
end
