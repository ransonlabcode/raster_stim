function s=queryPhotoStimDaqPortsV2(deviceName)
if nargin<1, deviceName='Dev1'; end
d=dabs.ni.daqmx.Device(deviceName);
s=struct('deviceName',deviceName,'doLines',d.get('DOLines'),...
    'doPorts',d.get('DOPorts'),'ciPhysicalChans',d.get('CIPhysicalChans'),...
    'coPhysicalChans',d.get('COPhysicalChans'));
end
