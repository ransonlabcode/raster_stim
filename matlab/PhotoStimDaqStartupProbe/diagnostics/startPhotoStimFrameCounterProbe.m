function s = startPhotoStimFrameCounterProbe()
global photoStimFrameCounterProbe
photoStimFrameCounterProbe.start();
s = photoStimFrameCounterProbe.status();
end
