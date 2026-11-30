function ok = removePhotoStimDirectStartHandler()
%REMOVEPHOTOSTIMDIRECTSTARTHANDLER Remove the test-only listener callback.
global photoStimDirectStartListener
ok = true;
if ~isempty(photoStimDirectStartListener)
    try delete(photoStimDirectStartListener); catch, ok = false; end
end
photoStimDirectStartListener = [];
end
