function ok = invokePhotoStimGuiButton(name)
%INVOKEPHOTOSTIMGUIBUTTON Debug helper for exercising a GUI callback.
hFig=findall(0,'Type','figure','Tag','PhotoStimVolumeGUI');
assert(~isempty(hFig),'PhotoStimulation GUI is not open.');
h=findobj(hFig,'Tag',['PhotoStimGui' upper(name(1)) lower(name(2:end))]);
assert(~isempty(h),'Unknown PhotoStimulation GUI button: %s',name);
cb=get(h(1),'Callback');
feval(cb,h(1),[]);
ok=true;
end
