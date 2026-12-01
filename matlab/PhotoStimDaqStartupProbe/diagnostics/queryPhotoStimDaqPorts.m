function s=queryPhotoStimDaqPorts(deviceName)
if nargin<1, deviceName='Dev1'; end
d=dabs.ni.daqmx.Device(deviceName);
s=struct('deviceName',deviceName,'doPhysicalChans',get(d,'DOPhysicalChans'),...
    'ciPhysicalChans',get(d,'CIPhysicalChans'),'coPhysicalChans',get(d,'COPhysicalChans'));
end
