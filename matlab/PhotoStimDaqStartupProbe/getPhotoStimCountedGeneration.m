function s = getPhotoStimCountedGeneration()
%GETPHOTOSTIMCOUNTEDGENERATION Read NI-DAQ generated-sample telemetry.
global photoStimCountedProbe
assert(~isempty(photoStimCountedProbe), 'Counted test is not prepared.');
warning('off','MATLAB:structOnObject');
raw = struct(photoStimCountedProbe);
warning('on','MATLAB:structOnObject');
t = raw.hTask;
s = struct('expectedSamplesPerTrigger',numel(raw.waveform), ...
    'triggerSource',raw.triggerSource);
try s.writeTotalSampPerChanGenerated = t.get('writeTotalSampPerChanGenerated'); catch ME, s.writeError = ME.message; end
try s.isTaskDone = t.isTaskDone(); catch ME, s.doneError = ME.message; end
end
