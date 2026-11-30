function s = preparePhotoStimSingleShot1MHz()
global hSI photoStim1MHzProbe
assert(isa(hSI,'scanimage.SI') && strcmpi(hSI.acqState,'idle'),'ScanImage must be idle.');
assert(strcmpi(hSI.hStackManager.stackMode,'fast') && hSI.hStackManager.numSlices > 1,'FastZ configuration is not loaded.');
if ~isempty(photoStim1MHzProbe), try delete(photoStim1MHzProbe); catch, end, end
hSI.hStackManager.framesPerSlice=1;
hSI.hStackManager.numVolumes=1;
p=PhotoStimSingleShotDOTestRate(hSI,1e6);
p.prepare();
p.arm();
photoStim1MHzProbe=p;
s=p.status();
end
