function s = getPhotoStimCountedStatus()
%GETPHOTOSTIMCOUNTEDSTATUS Read the counted direct-command test state.
global hSI photoStimCountedProbe
assert(~isempty(photoStimCountedProbe), 'Counted test is not prepared.');
s = photoStimCountedProbe.status();
s.acqState = char(hSI.acqState);
s.volumesDone = hSI.hStackManager.volumesDone;
s.expectedVolumes = 100;
s.expectedFrames = 100 * s.volumeFrames;
s.expectedGeneratedSamples = 100 * s.sampleCount;
try s.hardwareTriggerCount = photoStimCountedProbe.readHardwareTriggerCount(); catch, end
end
