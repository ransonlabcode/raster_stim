function s = getPhotoStimSingleShot1MHzStatus()
global hSI photoStim1MHzProbe
assert(~isempty(photoStim1MHzProbe),'1 MHz test is not prepared.');
s=photoStim1MHzProbe.status();
s.acqState=char(hSI.acqState);
s.volumesDone=hSI.hStackManager.volumesDone;
end
