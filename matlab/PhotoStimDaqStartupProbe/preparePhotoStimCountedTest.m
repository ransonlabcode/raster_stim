function s = preparePhotoStimCountedTest()
%PREPAREPHOTOSTIMCOUNTEDTEST Prepare a direct-command counted test.
% This function does not start ScanImage. After it returns, run
% hSI.startGrab from the normal MATLAB command window. No GOGO path is used.

global hSI photoStimCountedProbe
assert(isa(hSI,'scanimage.SI'), 'Global hSI is not a running ScanImage session.');
assert(strcmpi(hSI.acqState,'idle'), 'ScanImage must be idle before preparation.');
assert(strcmpi(hSI.hStackManager.stackMode,'fast') && hSI.hStackManager.numSlices > 1, ...
    'FastZ configuration is not loaded.');

if ~isempty(photoStimCountedProbe)
    try delete(photoStimCountedProbe); catch, end
end
hSI.hStackManager.framesPerSlice = 1;
hSI.hStackManager.numVolumes = 100;

probe = PhotoStimDaqStartupProbe(hSI);
probe.initialize();
probe.configureVolumeTest();
probe.prepareHardwareCounter();
probe.startHardwareCounter();
probe.arm();
photoStimCountedProbe = probe;
s = probe.status();
s.expectedVolumes = 100;
s.expectedFrames = 100 * s.volumeFrames;
s.expectedGeneratedSamples = 100 * s.sampleCount;
s.readyForDirectStartGrab = true;
end
