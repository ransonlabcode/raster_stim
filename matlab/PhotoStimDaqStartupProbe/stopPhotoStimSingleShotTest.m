function ok = stopPhotoStimSingleShotTest()
global photoStimSingleShotProbe
ok = true;
if isempty(photoStimSingleShotProbe), return; end
try delete(photoStimSingleShotProbe); catch, ok = false; end
photoStimSingleShotProbe = [];
end
