function result = setPhotoStimTestNumVolumes(hSI, n)
%SETPHOTOSTIMTESTNUMVOLUMES Temporarily set finite test volume count.
result = struct('oldValue', hSI.hStackManager.numVolumes, 'newValue', n);
hSI.hStackManager.numVolumes = n;
result.newValue = hSI.hStackManager.numVolumes;
end
