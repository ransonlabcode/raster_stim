function s = getPhotoStimAsyncStatus()
%GETPHOTOSTIMASYNCSTATUS Return the asynchronous test state.
global photoStimAsyncState
if isempty(photoStimAsyncState)
    s = struct('active',false,'stage','not_started');
else
    s = photoStimAsyncState;
    if isfield(s,'probe')
        s.probe = [];
    end
    if isfield(s,'startTimer')
        s.startTimer = [];
    end
    if isfield(s,'monitorTimer')
        s.monitorTimer = [];
    end
end
end
