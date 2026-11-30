function ok = installPhotoStimDirectStartHandler()
%INSTALLPHOTOSTIMDIRECTSTARTHANDLER Add a test-only start callback.
% This uses the already-running SI listener socket, but never sends GOGO.
global netObj photoStimDirectStartListener
assert(~isempty(netObj), 'The ScanImage listener socket is not running.');
if isempty(photoStimDirectStartListener)
    photoStimDirectStartListener = addlistener(netObj,'OnReceive',@directStartHandler);
end
ok = true;

    function directStartHandler(~,datain)
        global hSI
        try
            msg = hlp_deserialize(char(int32(datain)));
            if isstruct(msg) && isfield(msg,'messageType') && ...
                    isfield(msg,'messageData') && strcmp(msg.messageType,'COM') && ...
                    strcmp(msg.messageData,'PHOTOSTIM_DIRECT_START')
                hSI.startGrab();
            end
        catch ME
            warning('PhotoStimDirectStart:Callback', '%s', ME.message);
        end
    end
end
