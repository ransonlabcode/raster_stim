"""Three fixed-baseline training Grabs, then three frozen held-out Grabs."""
import datetime
import hashlib
import json
import socket
import sys
import time
from pathlib import Path
import numpy as np
import tifffile
from scipy.io import loadmat,savemat
from drift50_analysis import analyze,FIELDS

ROOT=Path(r'V:\temp\stimtest')
KEY=Path(r'C:\temp\mlkey.txt')
PREFIX='drift50_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
if len(sys.argv)>1: PREFIX=sys.argv[1]
def query(code):
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as sock:
        sock.settimeout(4)
        sock.sendto((KEY.read_text().strip()+' '+code).encode(),('127.0.0.1',5010))
        reply=sock.recv(65000).decode()
    if not reply.startswith('OK '): raise RuntimeError(reply)
    return reply[3:]
def send(code):
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as sock:
        sock.sendto((KEY.read_text().strip()+' NOWAIT '+code).encode(),('127.0.0.1',5011))
def status():
    return json.loads(query("fprintf('%s',jsonencode(struct('state',hSI.acqState,'volumes',hSI.hStackManager.volumesDone,'target',hSI.hStackManager.numVolumes,'event',grabListener.status())));"))
def compact(r):
    return {k:r[k] for k in ('name','offset_us','drift_ns_per_frame','line_drift_ns','visible_frames','visible_volumes','maximum_observed_top_error_pixels','within_10_pixels_all_measured_tops','sections')}
def run(name,calibration_file,settings):
    # Reuse completed raw acquisitions on resume; never overwrite a trial.
    files=list(ROOT.glob(name+'_*.tif'))
    if files:
        with tifffile.TiffFile(files[0]) as tif:
            complete='frameNumberAcquisition = 265' in tif.pages[-1].description
        if complete:
            result=analyze(ROOT,name,settings)
            print('REANALYZED '+json.dumps(compact(result)),flush=True)
            return result
        print('EXCLUDED incomplete acquisition '+name,flush=True)
        manifest.setdefault('excluded_runs',[]).append(name)
        name+='_retry1'
    for _ in range(3):
        assert status()['state']=='idle','Acquisition is not idle between trials'
        time.sleep(1)
    before=status()
    assert before['state']=='idle',before
    assert not list(ROOT.glob(name+'*')),'Refusing to overwrite an existing trial'
    initial_count=before['event']['receivedCount']
    send(r"addpath('C:\Code\raster_stim\matlab\PhotoStimDaqStartupProbe\diagnostics'); "+
         "trial=load('"+str(calibration_file)+"'); runPhotoStimFrameVerification(hSI,'"+name+"',trial.calibration);")
    print('START '+name,flush=True)
    deadline=time.monotonic()+240
    last_progress=0
    while time.monotonic()<deadline:
        time.sleep(2)
        s=status()
        if s['event']['receivedCount']>initial_count and s['event']['lastError']:
            raise RuntimeError(s['event']['lastError'])
        if time.monotonic()-last_progress>35:
            print('PROGRESS '+name+' '+json.dumps(s),flush=True);last_progress=time.monotonic()
        if list(ROOT.glob(name+'_*.tif')) and s['state']=='idle' and s['volumes']==s['target']:
            final=json.loads(query("z=photoStimVolumeController.status(); fprintf('%s',jsonencode(struct('generated',z.generatedSamples,'expected',z.expectedSamples,'completed',z.completed,'armed',z.armed)));"))
            assert final['completed'] and not final['armed'] and final['generated']==final['expected'],final
            result=analyze(ROOT,name,settings)
            result['completion']=final
            (ROOT/(name+'_drift50.json')).write_text(json.dumps(result,indent=2))
            print('RESULT '+json.dumps(compact(result)),flush=True)
            return result
    raise TimeoutError('No confirmed completed Grab for '+name+'; no retry sent')

assert status()['state']=='idle'
manifest_file=ROOT/(PREFIX+'_experiment.json')
if manifest_file.exists():
    manifest=json.loads(manifest_file.read_text())
    base=manifest['baseline']
    if 'frozen' not in manifest: manifest['training']=[]
    manifest['validation']=[]
    manifest.pop('failure',None)
else:
    base=loadmat(ROOT/'verify_frame6_long_calibration.mat',simplify_cells=True)['calibration']
    base={k:float(base[k]) for k in FIELDS}
    base.update(triggerSlot=1.0,recordVolumes=50.0)
    manifest=dict(prefix=PREFIX,training=[],validation=[],baseline=base,
        protocol='3 training + 3 held-out Grabs, 50 stimulated volumes each; no held-out retuning',
        working_tolerance='All measured top centers within 10 pixels; at least 95% frames measured, both parities')
base_file=ROOT/(PREFIX+'_baseline.mat')
if not base_file.exists(): savemat(base_file,dict(calibration=base))
def save(): manifest_file.write_text(json.dumps(manifest,indent=2))
save()
print('EXPERIMENT '+str(manifest_file),flush=True)
try:
    if 'frozen' not in manifest:
        for i in range(1,4):
            manifest['training'].append(run(PREFIX+'_train'+str(i),base_file,base));save()
        # One equal-run robust estimate; freeze before acquiring validation data.
        frozen={field:float(np.median([r['proposed'][field] for r in manifest['training']])) for field in FIELDS}
        frozen.update(triggerSlot=1.0,recordVolumes=50.0)
        frozen_file=ROOT/(PREFIX+'_frozen.mat')
        savemat(frozen_file,dict(calibration=frozen))
        frozen_hash=hashlib.sha256(frozen_file.read_bytes()).hexdigest()
        manifest.update(frozen=frozen,frozen_file=str(frozen_file),frozen_sha256=frozen_hash)
        save();print('FROZEN '+json.dumps(frozen),flush=True)
    else:
        frozen=manifest['frozen'];frozen_file=Path(manifest['frozen_file']);frozen_hash=manifest['frozen_sha256']
        assert hashlib.sha256(frozen_file.read_bytes()).hexdigest()==frozen_hash
        print('REUSING FROZEN '+json.dumps(frozen),flush=True)
    for i in range(1,4):
        assert hashlib.sha256(frozen_file.read_bytes()).hexdigest()==frozen_hash
        manifest['validation'].append(run(PREFIX+'_heldout'+str(i),frozen_file,frozen));save()
    manifest['complete']=True;save();print('COMPLETE '+str(manifest_file),flush=True)
except Exception as error:
    manifest['failure']=str(error);save();raise
