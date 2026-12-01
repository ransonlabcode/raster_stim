function frames = capturePhotoStimDisplayFrames(hSI)
%CAPTUREPHOTOSTIMDISPLAYFRAMES Copy ScanImage's displayed rolling averages.
frames = struct('zIndex',{},'zValue',{},'frameNumber',{},'imageData',{});
buffer = hSI.hDisplay.rollingStripeDataBuffer;
if isempty(buffer), return; end
factor = hSI.hDisplay.displayRollingAverageFactor;
if ~isnumeric(factor) || ~isscalar(factor) || ~isfinite(factor) || factor <= 0
    factor = 1;
end
zValues = hSI.hDisplay.displayZs;
for z = 1:numel(buffer)
    if isempty(buffer{z}) || numel(buffer{z}) < 1, continue; end
    stripe = buffer{z}{1};
    if isempty(stripe) || isempty(stripe.roiData), continue; end
    roi = stripe.roiData{1};
    if isempty(roi) || isempty(roi.imageData), continue; end
    frames(end+1).zIndex = z; %#ok<AGROW>
    if numel(zValues) >= z, frames(end).zValue = zValues(z); else, frames(end).zValue = NaN; end
    frames(end).frameNumber = roi.frameNumberAcq;
    frames(end).imageData = cell(size(roi.imageData));
    for ch = 1:numel(roi.imageData)
        if isempty(roi.imageData{ch}) || isempty(roi.imageData{ch}{1}), continue; end
        frames(end).imageData{ch} = single(roi.imageData{ch}{1}) ./ factor;
    end
end
end
