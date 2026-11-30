function ok = cleanupPhotoStimPxiOneMHzTest()
global photoStimPxiOneMHzProbe
ok = true;
try
    if ~isempty(photoStimPxiOneMHzProbe)
        delete(photoStimPxiOneMHzProbe);
    end
catch
    ok = false;
end
photoStimPxiOneMHzProbe = [];
end
