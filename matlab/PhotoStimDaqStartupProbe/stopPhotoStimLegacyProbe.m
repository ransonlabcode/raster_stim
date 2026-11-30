function ok = stopPhotoStimLegacyProbe()
%STOPPHOTOSTIMLEGACYPROBE Disarm and delete the diagnostic task.
global photoStimLegacyProbe
ok = true;
if isempty(photoStimLegacyProbe), return; end
try photoStimLegacyProbe.disarm(); catch, ok = false; end
try photoStimLegacyProbe.stopHardwareCounter(); catch, ok = false; end
try delete(photoStimLegacyProbe); catch, ok = false; end
photoStimLegacyProbe = [];
end
