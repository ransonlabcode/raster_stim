function s=preparePhotoStimDev1CounterTriggeredDO10msTest(divideBy)
global photoStimDev1CounterTriggeredDO10ms
if nargin<1 || isempty(divideBy), divideBy=10; end
photoStimDev1CounterTriggeredDO10ms=PhotoStimDev1CounterTriggeredDO10msTest();
photoStimDev1CounterTriggeredDO10ms.prepare(divideBy); s=photoStimDev1CounterTriggeredDO10ms.status();
end
