function s = preparePhotoStimCounterTriggeredDOTest(divideBy, windowDurationS)
global photoStimCounterTriggeredDO
if nargin < 1 || isempty(divideBy), divideBy = 10; end
if nargin < 2 || isempty(windowDurationS), windowDurationS = 0.010; end
if ~isempty(photoStimCounterTriggeredDO), try delete(photoStimCounterTriggeredDO); catch, end, end
photoStimCounterTriggeredDO = PhotoStimCounterTriggeredDOTest();
photoStimCounterTriggeredDO.prepare(divideBy, windowDurationS);
s = photoStimCounterTriggeredDO.status();
end
