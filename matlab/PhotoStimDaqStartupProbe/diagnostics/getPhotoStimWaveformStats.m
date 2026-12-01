function s = getPhotoStimWaveformStats()
%GETPHOTOSTIMWAVEFORMSTATS Inspect the armed diagnostic waveform.
global photoStimLegacyProbe
assert(~isempty(photoStimLegacyProbe), 'No legacy PhotoStim probe is retained.');
warning('off','MATLAB:structOnObject');
raw = struct(photoStimLegacyProbe);
warning('on','MATLAB:structOnObject');
w = logical(raw.waveform(:));
edges = [1; find(diff(w) ~= 0) + 1; numel(w) + 1];
s = struct('sampleCount',numel(w), ...
    'highSamples',sum(w),'lowSamples',sum(~w), ...
    'transitionCount',numel(edges)-2, ...
    'firstSamples',double(w(1:min(25,end)))', ...
    'edgeSamples',edges(:)');
end
