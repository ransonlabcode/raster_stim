function waveform = randomPhotoStimWaveform(~, timing)
%RANDOMPHOTOSTIMWAVEFORM Generate a fresh random block waveform per volume.
% Randomness is block-based to keep the diagnostic signal readable on a scope.
rng('shuffle');
blockSamples = max(1, round(1e-3 * timing.sampleRateHz));
blockCount = ceil(timing.waveformSampleCount / blockSamples);
blockValues = rand(blockCount,1) >= 0.5;
waveform = repelem(blockValues, blockSamples);
waveform = waveform(1:timing.waveformSampleCount);
end
