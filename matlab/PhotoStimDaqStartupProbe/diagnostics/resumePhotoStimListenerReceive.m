function ok = resumePhotoStimListenerReceive()
%RESUMEPHOTOSTIMLISTENERRECEIVE Resume the existing SI listener receive loop.
global netObj
assert(~isempty(netObj),'SI listener socket is not available.');
netObj.BeginReceive;
ok = true;
end
