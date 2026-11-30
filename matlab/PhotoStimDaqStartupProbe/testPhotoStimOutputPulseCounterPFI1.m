function s = testPhotoStimOutputPulseCounterPFI1()
%TESTPHOTOSTIMOUTPUTPULSECOUNTERPFI1 Verify the loopback counter route.
c = PhotoStimOutputPulseCounter('PFI1');
cleanup = onCleanup(@()delete(c));
c.prepare();
s = c.status();
end
