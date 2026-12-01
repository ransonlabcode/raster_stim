function ok = stopPhotoStimCountedTest()
%STOPPHOTOSTIMCOUNTEDTEST Stop and clear the counted direct-command test.
global photoStimCountedProbe
ok = true;
if isempty(photoStimCountedProbe), return; end
try photoStimCountedProbe.disarm(); catch, ok = false; end
try photoStimCountedProbe.stopHardwareCounter(); catch, ok = false; end
try delete(photoStimCountedProbe); catch, ok = false; end
photoStimCountedProbe = [];
end
