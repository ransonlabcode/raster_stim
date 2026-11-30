function result = preparePhotoStimFrameCounterProbeOnTerm(deviceName, counterID, countEdgesTerm)
global photoStimFrameCounterProbe
result = struct('success',false,'message','','status',[]);
try
    if ~isempty(photoStimFrameCounterProbe), try delete(photoStimFrameCounterProbe); catch, end, end
    photoStimFrameCounterProbe = PhotoStimFrameCounterProbe(deviceName,counterID,countEdgesTerm);
    photoStimFrameCounterProbe.prepare();
    result.success = true;
    result.status = photoStimFrameCounterProbe.status();
catch ME
    result.message = getReport(ME,'extended');
end
end
