function results = savePhotoStimCountedResult()
%SAVEPHOTOSTIMCOUNTEDRESULT Save the verified 100-volume hardware result.
global hSI photoStimCountedProbe
assert(~isempty(photoStimCountedProbe), 'Counted test is not prepared.');
s = photoStimCountedProbe.status();
results = struct();
results.success = strcmpi(hSI.acqState,'idle') && hSI.hStackManager.volumesDone == 100 && ...
    s.daqErrorCount == 0;
results.requestedVolumes = 100;
results.completedVolumes = hSI.hStackManager.volumesDone;
results.completedFrames = s.frameAcquiredCount;
results.frameEdges = photoStimCountedProbe.readHardwareTriggerCount();
results.volumeFrames = s.volumeFrames;
results.volumeDurationS = s.volumeDurationS;
results.sampleRateHz = s.sampleRateHz;
results.sampleCount = s.sampleCount;
results.togglePeriodS = s.togglePeriodS;
results.expectedGeneratedSamples = 100 * s.sampleCount;
warning('off','MATLAB:structOnObject');
raw = struct(photoStimCountedProbe);
warning('on','MATLAB:structOnObject');
results.generatedSamples = raw.hTask.get('writeTotalSampPerChanGenerated');
results.daqErrorCount = s.daqErrorCount;
results.triggerSource = s.triggerSource;
results.channel = [photoStimCountedProbe.deviceName '/' photoStimCountedProbe.channelName];
save('C:\temp\PhotoStimCounted100VolumeTest.mat','results');
end
