function result = testPhotoStimPxiOneMHzPrepare(hSI)
%TESTPHOTOSTIMPXIONEMHZPREPARE Prepare-only PXI DO validation.
global photoStimPxiOneMHzProbe
result = struct('success', false, 'message', '', 'status', []);
try
    if ~isempty(photoStimPxiOneMHzProbe)
        try delete(photoStimPxiOneMHzProbe); catch, end
    end
    photoStimPxiOneMHzProbe = PhotoStimPxiOneMHzDOTest(hSI);
    photoStimPxiOneMHzProbe.prepare();
    result.success = true;
    result.status = photoStimPxiOneMHzProbe.status();
    result.message = 'PXI1Slot4/port0/line7 prepared; not started.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
