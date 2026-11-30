function result = testPhotoStimEveryOtherVolumePrepare(hSI, counterID)
%TESTPHOTOSTIMEVERYOTHERVOLUMEPREPARE Prepare-only divider validation.
global photoStimEveryOtherVolumeProbe
result = struct('success', false, 'message', '', 'status', []);
if nargin < 2 || isempty(counterID), counterID = 0; end
try
    if ~isempty(photoStimEveryOtherVolumeProbe)
        try delete(photoStimEveryOtherVolumeProbe); catch, end
    end
    photoStimEveryOtherVolumeProbe = PhotoStimEveryOtherVolumeTest(hSI, 1e6, counterID);
    photoStimEveryOtherVolumeProbe.prepare();
    result.success = true;
    result.status = photoStimEveryOtherVolumeProbe.status();
    result.message = 'Divider and output tasks prepared; not started.';
catch ME
    result.message = getReport(ME, 'extended');
end
end
