function ok = focusPhotoStimGui()
%FOCUSPHOTOSTIMGUI Make the existing photostimulation GUI visible/frontmost.
h = findall(0,'Type','figure','Tag','PhotoStimVolumeGUI');
if isempty(h)
    ok = false;
    return
end
set(h(1),'Visible','on','WindowState','normal');
figure(h(1));
drawnow;
ok = true;
end
