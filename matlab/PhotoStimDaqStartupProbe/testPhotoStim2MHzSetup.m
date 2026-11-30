function result = testPhotoStim2MHzSetup(hSI)
%TESTPHOTOSTIM2MHZSETUP Safely test 2 MHz finite digital-output setup.
% This is a setup-only test; it does not start acquisition or trigger output.

global photoStim2MHzProbe
result = struct('success', false, 'message', '', 'status', []);

try
    if ~isempty(photoStim2MHzProbe)
        try
            delete(photoStim2MHzProbe);
        catch
        end
    end

    photoStim2MHzProbe = PhotoStimSingleShotDOTestRate(hSI, 2e6);
    photoStim2MHzProbe.prepare();
    photoStim2MHzProbe.arm();
    result.success = true;
    result.status = photoStim2MHzProbe.status();
    result.message = '2 MHz task prepared and armed.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
