function s=preparePhotoStimPxi4CounterTriggeredDO10msTest(divideBy)
global photoStimPxi4CounterTriggeredDO10ms
if nargin<1 || isempty(divideBy), divideBy=10; end
photoStimPxi4CounterTriggeredDO10ms=PhotoStimDev1CounterTriggeredDO10msTest('PXI1Slot4','PXI1Slot4','port0/line7');
photoStimPxi4CounterTriggeredDO10ms.prepare(divideBy); s=photoStimPxi4CounterTriggeredDO10ms.status();
end
