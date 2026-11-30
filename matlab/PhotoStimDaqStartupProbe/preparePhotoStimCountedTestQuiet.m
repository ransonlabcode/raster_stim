function s = preparePhotoStimCountedTestQuiet()
%PREPAREPHOTOSTIMCOUNTEDTESTQUIET Return preparation status without console output.
[~,s] = evalc('preparePhotoStimCountedTest()');
end
