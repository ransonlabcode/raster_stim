function [waveform, timing] = buildPhotoStimPlaceholderVolumeTTL(hSI, options)
%BUILDPHOTOSTIMPLACEHOLDERVOLUMETTL Build a raster-synchronised volume TTL.
if nargin < 2 || isempty(options), options = struct(); end
if ~isfield(options,'sampleRateHz'), options.sampleRateHz = 1e6; end
if ~isfield(options,'offGuardS'), options.offGuardS = 0.010; end
if ~isfield(options,'lineBlockSize'), options.lineBlockSize = 10; end
if ~isfield(options,'everyNthVolume'), options.everyNthVolume = 1; end
if ~isfield(options,'recordVolumes'), options.recordVolumes = 1; end
if ~isfield(options,'pattern'), options.pattern = 'stripes'; end
if ~isfield(options,'checkerSizePixels'), options.checkerSizePixels = 100; end
if ~isfield(options,'frameStartOffsetS'), options.frameStartOffsetS = 0; end
if ~isfield(options,'aomOpticalDelayS'), options.aomOpticalDelayS = 1e-6; end

timing = capturePhotoStimVolumeTiming(hSI, options.sampleRateHz);
assert(~timing.mroiEnable, 'The first placeholder generator supports full-field imaging only.');
assert(timing.pixelsPerLine == 512 && timing.linesPerFrame == 512, ...
    'The first placeholder generator requires a 512x512 frame.');
assert(timing.framesPerVolume >= 1 && timing.framesPerVolume == round(timing.framesPerVolume), ...
    'Invalid frames-per-volume value.');
assert(options.offGuardS >= 0 && options.offGuardS < timing.volumeDurationS, ...
    'offGuardS must be shorter than one volume.');
pattern = lower(char(options.pattern));
assert(ismember(pattern,{'stripes','checkerboard','center_strip_frames_1_3_5', ...
    'allhigh','constant_high_test'}), ...
    'pattern must be stripes, checkerboard, center_strip_frames_1_3_5, allhigh, or constant_high_test.');
assert(options.checkerSizePixels >= 1 && isfinite(options.checkerSizePixels), ...
    'checkerSizePixels must be positive.');
assert(isfinite(options.sampleRateHz) && options.sampleRateHz > 0, ...
    'sampleRateHz must be positive and finite.');
assert(isfinite(options.lineBlockSize) && options.lineBlockSize >= 1 && ...
    options.lineBlockSize == round(options.lineBlockSize), ...
    'lineBlockSize must be a positive integer.');
assert(isfinite(options.everyNthVolume) && options.everyNthVolume >= 1 && ...
    options.everyNthVolume == round(options.everyNthVolume), ...
    'everyNthVolume must be a positive integer.');
assert(isfinite(options.recordVolumes) && options.recordVolumes >= 1 && ...
    options.recordVolumes == round(options.recordVolumes), ...
    'recordVolumes must be a positive integer.');
assert(isfinite(options.frameStartOffsetS), ...
    'frameStartOffsetS must be finite.');
assert(isfinite(options.aomOpticalDelayS) && options.aomOpticalDelayS >= 0, ...
    'aomOpticalDelayS must be finite and nonnegative.');
assert(options.offGuardS + options.aomOpticalDelayS < timing.volumeDurationS, ...
    'offGuardS plus aomOpticalDelayS must be shorter than one volume.');

% The TTL must lead the optical response, while the electrical low must
% precede the clean-frame boundary by both the configured guard and the AOM
% optical delay.
windowDurationS = timing.volumeDurationS - options.offGuardS - options.aomOpticalDelayS;
windowSamples = max(1, floor(windowDurationS * timing.sampleRateHz));
oneVolumeSamples = max(1,round(timing.volumeDurationS * timing.sampleRateHz));
oneVolumeWaveform = false(windowSamples,1);
binCounts = scanimage.util.computeresscanmask( ...
    timing.scannerFrequencyHz, timing.sampleRateHz, ...
    timing.fillFractionSpatial, timing.pixelsPerLine);

lineSamples = timing.linePeriodS * timing.sampleRateHz;
assert(lineSamples > 0, 'Invalid line period.');
triggerHoldOffS = timing.triggerHoldOff / timing.stateMachineLoopRate;
scanOffsetS = triggerHoldOffS + timing.linePhase + options.frameStartOffsetS - ...
    options.aomOpticalDelayS;
offsetSamples = round(scanOffsetS * timing.sampleRateHz);
frameSamples = round(timing.framePeriodS * timing.sampleRateHz);
for frameIdx = 1:timing.framesPerVolume
    for lineIdx = 1:timing.linesPerFrame
        % Derive each line boundary from absolute time. This avoids applying
        % a rounded line length repeatedly and accumulating phase error.
        lineStart = round(((frameIdx-1) * timing.framePeriodS + ...
            (lineIdx-1) * timing.linePeriodS) * timing.sampleRateHz);
        if lineStart >= windowSamples, continue; end
        x = 0:(timing.pixelsPerLine-1);
        if strcmp(pattern,'allhigh')
            lineMask = true(1,timing.pixelsPerLine);
        elseif strcmp(pattern,'checkerboard')
            lineMask = mod(floor(x/options.checkerSizePixels) + ...
                floor((lineIdx-1)/options.checkerSizePixels),2) == 0;
        elseif strcmp(pattern,'center_strip_frames_1_3_5')
            lineMask = false(1,timing.pixelsPerLine);
            if any(frameIdx == [1 3 5])
                stripStart = floor((timing.pixelsPerLine-100)/2) + 1;
                lineMask(stripStart:stripStart+99) = true;
            end
        else
            lineHigh = mod(floor((lineIdx-1) / options.lineBlockSize),2) == 0;
            lineMask = repmat(lineHigh,1,timing.pixelsPerLine);
        end
        reverseLine = timing.bidirectional && xor(timing.reverseLineRead, ...
            ~mod(lineIdx,2));
        dwell = binCounts(:);
        if reverseLine
            lineMask = fliplr(lineMask);
            dwell = flipud(dwell);
        end
        lineMask = lineMask(:);
        lineTTL = repelem(lineMask, dwell);
        lineTTL = logical(lineTTL(:));
        lineSpan = max(0, round(lineSamples));
        if numel(lineTTL) > lineSpan
            error('Pixel allocation exceeds the physical line period.');
        end
        preBlank = floor((lineSpan - numel(lineTTL))/2);
        first = lineStart + preBlank + offsetSamples + 1;
        last = first + numel(lineTTL) - 1;
        lineEnd = lineStart + lineSpan;
        lo = max([first, lineStart + 1, 1]);
        hi = min([last, lineEnd, windowSamples]);
        if lo <= hi
            sourceLo = lo - first + 1;
            sourceHi = hi - first + 1;
            oneVolumeWaveform(lo:hi) = lineTTL(sourceLo:sourceHi);
        end
    end
end

% Build one continuous finite record for the complete requested duration.
% The first volume starts on the hardware trigger; later volume edges are
% intentionally irrelevant because the output task is non-retriggerable.
scheduleSpacing = max(1,round(options.everyNthVolume));
recordVolumes = max(1,round(options.recordVolumes));
stimVolume = [oneVolumeWaveform; false(oneVolumeSamples-windowSamples,1)];
if strcmp(pattern,'constant_high_test')
    % Bench-only scope test. This intentionally ignores scanner blanking
    % and line timing. Use only with laser/PMTs off. Preserve the complete
    % scheduled volume span and leave the normal off guard at its end.
    stimVolume = [true(windowSamples,1); false(oneVolumeSamples-windowSamples,1)];
end
waveform = false(oneVolumeSamples*recordVolumes,1);
for volumeIdx = 1:recordVolumes
    if mod(volumeIdx-1,scheduleSpacing) == 0
        first = (volumeIdx-1)*oneVolumeSamples + 1;
        waveform(first:first+oneVolumeSamples-1) = stimVolume;
    end
end

timing.offGuardS = options.offGuardS;
timing.aomOpticalDelayS = options.aomOpticalDelayS;
timing.frameStartOffsetS = options.frameStartOffsetS;
timing.triggerHoldOffS = triggerHoldOffS;
timing.scanOffsetS = scanOffsetS;
timing.offsetSamples = offsetSamples;
timing.frameSamples = frameSamples;
timing.singleVolumeWindowDurationS = windowSamples / timing.sampleRateHz;
timing.singleVolumeWindowSamples = windowSamples;
timing.scheduleVolumes = recordVolumes;
timing.recordVolumes = recordVolumes;
timing.windowDurationS = numel(waveform) / timing.sampleRateHz;
timing.windowSamples = numel(waveform);
timing.lineBlockSize = options.lineBlockSize;
timing.pattern = pattern;
timing.checkerSizePixels = options.checkerSizePixels;
timing.centerStripWidthPixels = 100;
timing.everyNthVolume = options.everyNthVolume;
timing.retriggerable = false;
timing.divideBy = timing.framesPerVolume;
timing.binCounts = binCounts;
timing.waveformVersion = ['pattern-' pattern '-v1'];
timing.waveformHighSamples = nnz(waveform);
timing.waveformLowSamples = numel(waveform) - nnz(waveform);
end
