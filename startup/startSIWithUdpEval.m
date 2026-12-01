%STARTSIWITHUDPEVAL Start ScanImage and the authenticated MATLAB UDP evaluator.
% Use this script when launching ScanImage with the raster_stim repository.
% MATLAB with -r "run('...\startSIWithUdpEval.m')".

clearvars -global hSI hSICtl;
global hSI
global hSICtl

% Resolve repository paths from this script so MATLAB may be launched from
% any working directory. Legacy ScanImage helper functions remain in the
% separate siListen checkout; UDP, photostimulation, and the MDF are kept
% inside this repository.
startupDir = fileparts(mfilename('fullpath'));
repoRoot = fileparts(startupDir);
addpath(fullfile(repoRoot,'matlab_udp'));
addpath('C:\Code\siListen');
addpath(fullfile(repoRoot,'matlab','PhotoStimDaqStartupProbe'));

% Start control first so its token and UDP endpoint are ready during SI startup.
listener = startUdpEvalListener(5010);

% Initialize ScanImage with the specified MDF to bypass its MDF chooser.
mdfPath = fullfile(repoRoot,'config','Machine_Data_File_PhotoStimulation.m');
[hSI,hSICtl] = scanimage(mdfPath);
while or(~exist('hSI'),~exist('hSICtl'))
    drawnow
end

% Load the selected ScanImage configuration after the engine is initialized.
hSI.hConfigurationSaver.cfgLoadConfig( ...
    'C:\Users\ScanImage\Documents\SI\Ruben\fastz-5-planes_sparse_30.cfg');

% cfgLoadConfig can replace optional-component instances after the initial
% SI initialization. Rebind the final instance to its startup-owned probe
% task, clearing only a stale task with this exact diagnostic name.
if isprop(hSI,'hPhotoStimDaqStartupProbe')
    probeTaskName = 'PhotoStim_DO_StartupProbe';
    taskMap = dabs.ni.daqmx.Task.getTaskMap();
    if taskMap.isKey(probeTaskName)
        delete(taskMap(probeTaskName));
    end
    hSI.hPhotoStimDaqStartupProbe.reinitialize();
end

siListener
zfocus
setBeamCalibration();

% Start the software-first photostimulation controls after the final
% ScanImage configuration is loaded. The GUI and listener do not reserve a
% DAQ resource at startup; PREP creates the divider, output, and monitor tasks.
startPhotoStimListener(5012);
startPhotoStimGui(hSI);
