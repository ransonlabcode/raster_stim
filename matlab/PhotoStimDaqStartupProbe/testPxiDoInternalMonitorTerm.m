function result = testPxiDoInternalMonitorTerm(term, counterID)
%TESTPXIDOINTERNALMONITORTERM Validate a counter route to an internal DO signal.
if nargin < 2 || isempty(counterID), counterID = 0; end
result = struct('success', false, 'term', term, 'counterID', counterID, 'message', '');
t = [];
try
    t = dabs.ni.daqmx.Task(sprintf('PhotoStim_InternalMonitor_Ctr%d', counterID));
    t.createCICountEdgesChan('PXI1Slot4', counterID, 'PhotoStimMonitor', ...
        'DAQmx_Val_CountUp', 'DAQmx_Val_Rising', 0);
    t.channels(1).set('countEdgesTerm', term);
    t.control('DAQmx_Val_Task_Verify');
    result.success = true;
    result.message = 'Internal monitor route accepted.';
catch ME
    result.message = getReport(ME, 'extended');
end
if ~isempty(t)
    try t.abort(); catch, end
    try t.control('DAQmx_Val_Task_Unreserve'); catch, end
    try delete(t); catch, end
end
end
