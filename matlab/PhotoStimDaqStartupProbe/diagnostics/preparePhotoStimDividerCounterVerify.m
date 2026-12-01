function s=preparePhotoStimDividerCounterVerify()
global photoStimDividerCounterVerify
photoStimDividerCounterVerify=PhotoStimDividerCounterVerify();
photoStimDividerCounterVerify.prepare();
s=photoStimDividerCounterVerify.status();
end
