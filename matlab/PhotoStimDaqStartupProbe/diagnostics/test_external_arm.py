"""Live integration test: counter3 digital TTL -> arm counter2 -> volume -> DO.

Run only against an idle, initialized ScanImage session. Restores acquisition
settings and releases the test pulse task after the finite Grab.
"""
import json
import socket
import time
from pathlib import Path

KEY = Path(r'C:\temp\mlkey.txt')

def query(code):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.settimeout(8)
        sock.sendto((KEY.read_text().strip()+' '+code).encode(), ('127.0.0.1',5010))
        reply = sock.recv(65000).decode()
    if not reply.startswith('OK '):
        raise RuntimeError(reply)
    return reply[3:]

def status():
    return json.loads(query("global photoStimVolumeController; es=photoStimVolumeController.status(); "
        "fprintf('%s',jsonencode(struct('state',hSI.acqState,'count',es.volumeCount,"
        "'samples',es.generatedSamples,'expected',es.expectedSamples,'done',es.completed)));"))

def wait_for(predicate, seconds=180):
    end = time.monotonic()+seconds
    while time.monotonic()<end:
        s = status()
        if predicate(s):
            return s
        time.sleep(.1)
    raise TimeoutError(s)

assert query("disp(hSI.acqState);").strip() == 'idle'
report = {}
try:
    print(query("global photoStimVolumeController; "
        "extArmOldVolumes=hSI.hStackManager.numVolumes; extArmOldLogging=hSI.hChannels.loggingEnable; "
        "hSI.hChannels.loggingEnable=0; hSI.hStackManager.numVolumes=100; "
        "photoStimVolumeController.resetVolumeCounter(); "
        "photoStimPrep(.25,struct('externalArmSource','/PXI1Slot4/Ctr3InternalOutput',"
        "'frameStartOffsetS',-9.95e-6,'pattern','center_strip_frames_1_3_5')); "
        "extArmPulse=dabs.ni.daqmx.Task('PhotoStim_TestExternalTTL'); "
        "extArmPulse.createCOPulseChanTime('PXI1Slot4',3,'TestTTL',.001,.001,0); "
        "extArmPulse.cfgImplicitTiming('DAQmx_Val_FiniteSamps',1); "
        "extArmPulse.control('DAQmx_Val_Task_Verify'); "
        "photoStimVolumeController.arm(); disp('PREPARED');"), flush=True)
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as sock:
        sock.sendto((KEY.read_text().strip()+' NOWAIT hSI.startGrab;').encode(),('127.0.0.1',5011))
    before = wait_for(lambda s: s['count'] is not None and s['count']>=5)
    assert before['samples']==0 and not before['done'], before
    report['before_ttl']=before
    print('BEFORE_TTL '+json.dumps(before),flush=True)
    query('extArmPulse.start();')
    after = wait_for(lambda s: s['samples'] is not None and s['samples']>0, 10)
    assert after['count']==before['count']+1, ('Playback was not observed on next volume',before,after)
    report['after_ttl']=after
    print('AFTER_TTL '+json.dumps(after),flush=True)
    done = wait_for(lambda s: s['done'], 10)
    assert done['samples']==done['expected'], done
    report['completed']=done
    # Later volume edges must not replay the one-shot record.
    later = wait_for(lambda s: s['count']>=done['count']+3, 10)
    assert later['samples']==done['samples'], later
    report['later']=later
    print('LATER '+json.dumps(later),flush=True)
    wait_for(lambda s: s['state']=='idle', 60)
    report['passed']=True
finally:
    print(query("if ~strcmpi(hSI.acqState,'idle'), hSI.abort(); end; "
        "global photoStimVolumeController; photoStimVolumeController.stop(); "
        "if exist('extArmPulse','var') && isvalid(extArmPulse), "
        "try extArmPulse.abort(); catch, end; "
        "try extArmPulse.control('DAQmx_Val_Task_Unreserve'); catch, end; delete(extArmPulse); end; "
        "hSI.hStackManager.numVolumes=extArmOldVolumes; "
        "hSI.hChannels.loggingEnable=extArmOldLogging; disp('CLEANED');"),flush=True)
    Path(r'V:\temp\stimtest\external_arm_test.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report,indent=2))
