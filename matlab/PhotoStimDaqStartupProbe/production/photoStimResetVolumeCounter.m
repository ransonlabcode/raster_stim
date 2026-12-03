function s=photoStimResetVolumeCounter(hSI,force)
%PHOTOSTIMRESETVOLUMECOUNTER Reset/start the volume divider before a grab.
% Pass true to stop stimulation and reset during Grab for phase diagnostics.
if nargin < 2, force=false; end
global photoStimVolumeController
if isempty(photoStimVolumeController) || ~isa(photoStimVolumeController,'PhotoStimVolumeController')
    photoStimVolumeController=PhotoStimVolumeController(hSI);
end
photoStimVolumeController.resetVolumeCounter(force);
s=photoStimVolumeController.status();
end
