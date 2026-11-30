function s=stopPhotoStimDividerCounterVerify()
global photoStimDividerCounterVerify
if ~isempty(photoStimDividerCounterVerify), photoStimDividerCounterVerify.stop(); end
s=true;
end
