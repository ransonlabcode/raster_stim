function s = preparePhotoStimSingleShotTest()
%PREPAREPHOTOSTIMSINGLESHOTTEST Arm a finite non-retriggerable test task.
global hSI photoStimSingleShotProbe
assert(isa(hSI,'scanimage.SI') && strcmpi(hSI.acqState,'idle'), ...
    'ScanImage must be idle.');
assert(strcmpi(hSI.hStackManager.stackMode,'fast') && hSI.hStackManager.numSlices > 1, ...
    'FastZ configuration is not loaded.');
if ~isempty(photoStimSingleShotProbe)
    try delete(photoStimSingleShotProbe); catch, end
end
hSI.hStackManager.framesPerSlice = 1;
hSI.hStackManager.numVolumes = 1;
p = PhotoStimSingleShotDOTest(hSI);
p.prepare();
p.arm();
photoStimSingleShotProbe = p;
s = p.status();
end
