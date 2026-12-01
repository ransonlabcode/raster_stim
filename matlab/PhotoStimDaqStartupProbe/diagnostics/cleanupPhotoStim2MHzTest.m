function ok = cleanupPhotoStim2MHzTest()
%CLEANUPPHOTOSTIM2MHZ Cleanup helper for the guarded 2 MHz setup test.
global photoStim2MHzProbe
ok = true;
try
    if ~isempty(photoStim2MHzProbe)
        delete(photoStim2MHzProbe);
    end
catch
    ok = false;
end
photoStim2MHzProbe = [];
end
