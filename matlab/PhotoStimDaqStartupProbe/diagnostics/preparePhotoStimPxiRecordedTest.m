function result = preparePhotoStimPxiRecordedTest(hSI)
%PREPAREPHOTOSTIMPXIRECORDEDTEST Prepare internal-counter recording test.
global photoStimPxiRecordedProbe
result = struct('success', false, 'message', '', 'status', []);
try
    if ~isempty(photoStimPxiRecordedProbe)
        try delete(photoStimPxiRecordedProbe); catch, end
    end
    photoStimPxiRecordedProbe = PhotoStimPxiOneMHzRecordedTest(hSI);
    photoStimPxiRecordedProbe.prepare();
    result.success = true;
    result.status = struct('sampleRateHz', 1e6, 'sampleCount', 40000, ...
        'outputChannel', 'PXI1Slot4/port0/line7', ...
        'triggerSource', '/PXI1Slot3/PXI_Trig1', ...
        'startMonitor', '/PXI1Slot4/do/StartTrigger', ...
        'sampleMonitor', '/PXI1Slot4/do/SampleClock');
    result.message = 'Prepared; not armed or started.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
