function runPhotoStimFrameVerification(hSI,runName,calibration,pattern)
% Logged, finite center-strip test started from the UDP .NET event callback.
global photoStimVolumeController
assert(strcmpi(hSI.acqState,'idle'),'ScanImage must be idle.');
% A disabled WSConnector can retain an active flag after a short Grab ends
% during startup callbacks. Clear only that disabled component's stale state.
if ~hSI.hWSConnector.enable && hSI.hWSConnector.active
    hSI.hWSConnector.abort();
end
assert(hSI.hChannels.loggingEnable==1,'Enable logging before this diagnostic.');
assert(hSI.hStackManager.numFramesPerVolumeWithFlyback==5, ...
    'This diagnostic checks the five-plane 1/3/5 strip pattern.');
gui=findall(0,'Type','figure','Tag','PhotoStimVolumeGUI');
refresh=[];
if ~isempty(gui), ui=guidata(gui(1)); refresh=ui.timer; stop(refresh); end
restore=onCleanup(@()resumeDiagnosticRefresh(refresh)); %#ok<NASGU>
photoStimVolumeController.stop();
photoStimVolumeController.resetVolumeCounter();
durationS=0.8;
if nargin>=3 && isfield(calibration,'stimDurationS'), durationS=calibration.stimDurationS; end
if nargin>=3 && isfield(calibration,'recordVolumes')
    validateattributes(calibration.recordVolumes,{'numeric'},{'scalar','integer','positive'});
    % Stay safely inside the rounding bin so PREP requests exactly N volumes.
    durationS=(double(calibration.recordVolumes)-0.25)*photoStimVolumeController.timing.volumeDurationS;
end
validateattributes(durationS,{'numeric'},{'scalar','finite','positive'});
hSI.hStackManager.numVolumes=max(10,ceil(durationS/photoStimVolumeController.timing.volumeDurationS)+3);
hSI.hScan2D.logFilePath='V:\temp\stimtest';
hSI.hScan2D.logFileStem=runName;
options=struct('pattern','center_strip_frames_1_3_5','triggerSlot',1, ...
    'everyNthVolume',1,'frameStartOffsetS',0,'framePeriodCorrectionS',0, ...
    'linePeriodCorrectionS',0);
if nargin>=4, options.pattern=pattern; end
if nargin >= 3
    names={'frameStartOffsetS','framePeriodCorrectionS','linePeriodCorrectionS'};
    for j=1:numel(names), options.(names{j})=calibration.(names{j}); end
end
photoStimPrep(durationS,options);
timing=photoStimVolumeController.timing;
if nargin>=3 && isfield(calibration,'recordVolumes')
    assert(timing.recordVolumes==calibration.recordVolumes,'Unexpected prepared volume count.');
end
waveform=photoStimVolumeController.waveform;
savedChannels=hSI.hChannels.channelSave;
save(fullfile(hSI.hScan2D.logFilePath,[runName '_timing.mat']), ...
    'timing','waveform','savedChannels');
photoStimVolumeController.arm();
fprintf('VERIFY %s: first expected frame=6, record=%d volumes\n',runName,timing.recordVolumes);
hSI.startGrab;
end

function resumeDiagnosticRefresh(refresh)
if ~isempty(refresh) && isvalid(refresh), start(refresh); end
end
