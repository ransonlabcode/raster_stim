function s=queryPhotoStimDaqDeviceInfo(deviceName)
if nargin<1, deviceName='PXI1Slot3'; end
d=dabs.ni.daqmx.Device(deviceName);
s=struct('deviceName',deviceName,'productType',d.productType,...
    'productCategory',d.productCategory);
end
