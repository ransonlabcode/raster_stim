function ok=reloadPhotoStimVolumeCode()
global photoStimVolumeController
if ~isempty(photoStimVolumeController)
    try photoStimVolumeController.stop(); catch, end
    try photoStimVolumeController.stopVolumeCounter(); catch, end
end
photoStimVolumeController=[];
clear buildPhotoStimPlaceholderVolumeTTL
clear capturePhotoStimVolumeTiming
clear PhotoStimVolumeController
ok=true;
end
