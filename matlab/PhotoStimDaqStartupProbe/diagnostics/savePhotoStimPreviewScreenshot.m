function ok = savePhotoStimPreviewScreenshot(pathName,modeValue)
%SAVEPHOTOSTIMPREVIEWSCREENSHOT Select preview mode and save the GUI image.
if nargin < 1 || isempty(pathName), pathName='C:\temp\photostim_preview.png'; end
if nargin < 2 || isempty(modeValue), modeValue=2; end
h=findall(0,'Type','figure','Tag','PhotoStimVolumeGUI');
assert(~isempty(h),'Photostimulation GUI is not open.');
u=findobj(h(1),'Tag','PhotoStimGuiPreviewMode');
assert(~isempty(u),'Preview mode control was not found.');
set(u,'Value',modeValue);
cb=get(u,'Callback');
if isa(cb,'function_handle'), feval(cb,u,[]); end
drawnow;
fr=getframe(h(1));
imwrite(fr.cdata,pathName);
ok=true;
end
