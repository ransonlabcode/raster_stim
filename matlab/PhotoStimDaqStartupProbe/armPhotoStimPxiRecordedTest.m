function s = armPhotoStimPxiRecordedTest()
global photoStimPxiRecordedProbe
photoStimPxiRecordedProbe.arm();
s = photoStimPxiRecordedProbe.status();
end
