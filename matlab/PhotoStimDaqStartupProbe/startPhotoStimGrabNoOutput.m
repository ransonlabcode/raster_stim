function startPhotoStimGrabNoOutput(hSI)
%STARTPHOTOSTIMGRABNOOUTPUT Start ScanImage without returning a value.
% The authenticated UDP evaluator wraps evaluated expressions and can report
% "Too many output arguments" for direct method calls. This wrapper keeps the
% start operation as a normal no-output function call.
hSI.startGrab();
end
