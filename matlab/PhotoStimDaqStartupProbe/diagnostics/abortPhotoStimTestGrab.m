function state = abortPhotoStimTestGrab(hSI)
%ABORTPHOTOSTIMTESTGRAB Stop a controlled validation grab.
try hSI.abort(); catch, end
state = hSI.acqState;
end
