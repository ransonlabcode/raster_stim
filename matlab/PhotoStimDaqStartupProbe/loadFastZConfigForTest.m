function ok = loadFastZConfigForTest(hSI)
%LOADFASTZCONFIGFORTEST Load the validated FastZ test configuration.
% A one-output wrapper is used because the UDP evaluator expects the
% evaluated MATLAB expression to produce a return value.
validateattributes(hSI, {'scanimage.SI'}, {'scalar'});
hSI.hConfigurationSaver.cfgLoadConfig( ...
    'C:\Users\ScanImage\Documents\SI\Ruben\fastz-5-planes_sparse_30.cfg');
ok = true;
end
