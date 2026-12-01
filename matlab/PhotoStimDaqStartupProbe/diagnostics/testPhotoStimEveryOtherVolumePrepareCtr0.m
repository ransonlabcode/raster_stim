function result = testPhotoStimEveryOtherVolumePrepareCtr0(hSI)
global photoStimEveryOtherVolumeProbe
result = struct('success', false, 'message', '', 'status', []);
try
    if ~isempty(photoStimEveryOtherVolumeProbe)
        try delete(photoStimEveryOtherVolumeProbe); catch, end
    end
    photoStimEveryOtherVolumeProbe = PhotoStimEveryOtherVolumeTest(hSI, 1e6, 0);
    photoStimEveryOtherVolumeProbe.prepare();
    result.success = true;
    result.status = photoStimEveryOtherVolumeProbe.status();
    result.message = 'Counter 0 divider and output tasks prepared; not started.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
