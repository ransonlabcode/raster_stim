function ok = stopPhotoStimSingleShot1MHz()
global photoStim1MHzProbe
ok=true;
if isempty(photoStim1MHzProbe), return, end
try delete(photoStim1MHzProbe); catch, ok=false; end
photoStim1MHzProbe=[];
end
