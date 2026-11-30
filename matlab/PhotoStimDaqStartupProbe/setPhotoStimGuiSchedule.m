function ok=setPhotoStimGuiSchedule(mode)
%SETPHOTOSTIMGUISCHEDULE Set GUI schedule: 1=every, 2=every other.
h=findall(0,'Type','figure','Tag','PhotoStimVolumeGUI');
assert(~isempty(h),'PhotoStimulation GUI is not open.');
assert(ismember(mode,[1 2]),'Schedule mode must be 1 or 2.');
u=findobj(h(1),'Tag','PhotoStimGuiSchedule');
set(u,'Value',mode);
ok=true;
end
