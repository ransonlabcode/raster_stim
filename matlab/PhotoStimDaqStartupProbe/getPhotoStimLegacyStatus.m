function s = getPhotoStimLegacyStatus()
%GETPHOTOSTIMLEGACYSTATUS Return status after a legacy-listener grab.
global hSI photoStimLegacyProbe
s = struct('acqState',char(hSI.acqState), ...
    'volumesDone',hSI.hStackManager.volumesDone, ...
    'probeExists',~isempty(photoStimLegacyProbe));
if ~isempty(photoStimLegacyProbe)
    p = photoStimLegacyProbe.status();
    f = {'frameAcquiredCount','daqErrorCount','armed','configured', ...
        'triggerSource','sampleCount','volumeFrames','volumeDurationS'};
    for k=1:numel(f)
        if isfield(p,f{k}), s.(f{k}) = p.(f{k}); end
    end
end
end
