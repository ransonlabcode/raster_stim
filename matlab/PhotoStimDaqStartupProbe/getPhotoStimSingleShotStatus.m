function s = getPhotoStimSingleShotStatus()
global hSI photoStimSingleShotProbe
assert(~isempty(photoStimSingleShotProbe),'Single-shot test is not prepared.');
s = photoStimSingleShotProbe.status();
s.acqState = char(hSI.acqState);
s.volumesDone = hSI.hStackManager.volumesDone;
end
