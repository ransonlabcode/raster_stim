function ok = cleanupPhotoStimEveryOtherVolumeTest()
global photoStimEveryOtherVolumeProbe
ok = true;
try
    if ~isempty(photoStimEveryOtherVolumeProbe)
        delete(photoStimEveryOtherVolumeProbe);
    end
catch
    ok = false;
end
photoStimEveryOtherVolumeProbe = [];
end
