"""Fit observed resonant strip phase against absolute frame and line indices."""
import json
import re
import sys
from pathlib import Path
import numpy as np
import tifffile
from scipy.io import loadmat, savemat
from scipy.ndimage import uniform_filter1d

root=Path(r'V:\temp\stimtest')
name=sys.argv[1]
meta=loadmat(root/(name+'_timing.mat'),simplify_cells=True)
t=meta['timing']
channels=np.atleast_1d(meta['savedChannels']).astype(int).tolist()
with tifffile.TiffFile(next(root.glob(name+'_*.tif'))) as f:
    pages=list(f.pages)[channels.index(1)::len(channels)]
    frames=[int(re.search(r'(?m)^frameNumberAcquisition\s*=\s*(\d+)',p.description)[1]) for p in pages]
    timestamps=[float(re.search(r'(?m)^frameTimestamps_sec\s*=\s*([^\r\n]+)',p.description)[1]) for p in pages]
    images=[p.asarray().astype(float) for p in pages]
edges=np.r_[0,np.cumsum(t['acquisitionMask'])]/t['sampleRateAcq']
rows=[]
top_centers={}
for frame,im in zip(frames,images):
    if not (6 <= frame < 6+5*t['recordVolumes']) or (frame-1)%5 not in (0,2,4): continue
    # Average adjacent same-direction sweeps; omit the end guard and edges.
    top_centers[frame]=[]
    for parity in (0,1):
        for start in range(0,320,16):
            prof=uniform_filter1d(im[start+parity:start+16:2].mean(axis=0),7)
            background=np.median(prof)
            weight=np.maximum(prof-background-100,0)
            if weight.sum()<5000: continue
            center=(weight@(np.arange(512)+0.5))/weight.sum()
            if not 60<center<452: continue
            phase=np.interp(center,np.arange(513),edges)-edges[256]
            reverse=bool(parity)^bool(t['reverseLineRead'])
            if reverse: phase=-phase
            rows.append([1,frame-6,start+parity+7,phase])
            if start==0: top_centers[frame].append(float(center))
a=np.array(rows)
assert len(a)>100
keep=np.ones(len(a),bool)
for _ in range(4):
    beta=np.linalg.lstsq(a[keep,:3],a[keep,3],rcond=None)[0]
    residual=a[:,3]-a[:,:3]@beta
    scale=max(0.1e-6,1.4826*np.median(np.abs(residual[keep]-np.median(residual[keep]))))
    keep=np.abs(residual)<4*scale
calibration=dict(frameStartOffsetS=float(t['frameStartOffsetS']-beta[0]),
    framePeriodCorrectionS=float(t['framePeriodCorrectionS']-beta[1]),
    linePeriodCorrectionS=float(t['linePeriodCorrectionS']-beta[2]),triggerSlot=1)
report=dict(source=name,observed_offset_us=float(beta[0]*1e6),
    observed_frame_drift_us=float(beta[1]*1e6),observed_line_drift_ns=float(beta[2]*1e9),
    residual_rms_us=float(np.sqrt(np.mean(residual[keep]**2))*1e6),
    fit_samples=int(keep.sum()),measured_frame_period_s=float(np.median(np.diff(timestamps))),
    top_strip_centers=top_centers,calibration=calibration)
print(json.dumps(report,indent=2))
(root/(name+'_fit.json')).write_text(json.dumps(report,indent=2))
savemat(root/(name+'_calibration.mat'),dict(calibration=calibration))
