function s = getPhotoStimDaqGeneration()
%GETPHOTOSTIMDAQGENERATION Read DAQmx generated-sample telemetry.
global photoStimLegacyProbe
assert(~isempty(photoStimLegacyProbe), 'No legacy PhotoStim probe is retained.');
warning('off','MATLAB:structOnObject');
raw = struct(photoStimLegacyProbe);
warning('on','MATLAB:structOnObject');
t = raw.hTask;
s = struct();
try s.writeTotalSampPerChanGenerated = t.get('writeTotalSampPerChanGenerated'); catch ME, s.writeError = ME.message; end
try s.isTaskDone = t.isTaskDone(); catch ME, s.doneError = ME.message; end
try s.triggerSource = raw.triggerSource; catch, end
s.expectedSamplesPerTrigger = numel(raw.waveform);
end
