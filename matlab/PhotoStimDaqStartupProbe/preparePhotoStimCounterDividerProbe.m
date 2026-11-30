function s = preparePhotoStimCounterDividerProbe(hSI, everyNthVolume)
global photoStimCounterDividerProbe
if nargin < 2 || isempty(everyNthVolume), everyNthVolume = 2; end
if ~isempty(photoStimCounterDividerProbe), try delete(photoStimCounterDividerProbe); catch, end, end
photoStimCounterDividerProbe = PhotoStimCounterDividerProbe(hSI, everyNthVolume);
photoStimCounterDividerProbe.prepare();
s = photoStimCounterDividerProbe.status();
end
