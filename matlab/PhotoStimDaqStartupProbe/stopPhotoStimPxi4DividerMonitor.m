function s=stopPhotoStimPxi4DividerMonitor()
global photoStimPxi4DividerMonitor
if ~isempty(photoStimPxi4DividerMonitor), photoStimPxi4DividerMonitor.stop(); end
s=true;
end
