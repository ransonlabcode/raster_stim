"""Compare logged checkerboard frames with the requested 100-pixel mask."""
import json
import re
import sys
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
import tifffile
from scipy.io import loadmat

root=Path(r'V:\temp\stimtest')
name=sys.argv[1]
meta=loadmat(root/(name+'_timing.mat'),simplify_cells=True)
t=meta['timing']
channels=np.atleast_1d(meta['savedChannels']).astype(int).tolist()
with tifffile.TiffFile(next(root.glob(name+'_*.tif'))) as f:
    pages=list(f.pages)[channels.index(1)::len(channels)]
    frames=np.array([int(re.search(r'(?m)^frameNumberAcquisition\s*=\s*(\d+)',p.description)[1]) for p in pages])
    images=np.stack([p.asarray() for p in pages]).astype(float)
yy,xx=np.indices((512,512))
ideal=(xx//100+yy//100)%2==0
stats=[]
start=6
stop=start+5*int(t['recordVolumes'])
for frame,im in zip(frames,images):
    expected=start<=frame<stop
    rows=np.arange(340) # excludes plane-five end guard in every volume
    interior=((xx%100)>15)&((xx%100)<85)&((yy%100)>4)&((yy%100)<95)&(yy<340)
    on=float(im[ideal&interior].mean())
    off=float(im[~ideal&interior].mean())
    contrast=(on-off)/max(1,on+off)
    lags=[]
    scores=[]
    if expected:
        for parity in (0,1):
            rr=rows[rows%2==parity]
            ysign=np.where((rr//100)%2==0,1,-1)
            profile=np.mean(im[rr]*ysign[:,None],axis=0)[30:482]
            trial=[]
            for lag in range(-40,41):
                reference=np.where(((np.arange(30,482)-lag)//100)%2==0,1,-1)
                trial.append(float(np.corrcoef(profile,reference)[0,1]))
            best=int(np.argmax(trial))
            lags.append(best-40)
            scores.append(trial[best])
    stats.append(dict(frame=int(frame),plane=(int(frame)-1)%5+1,expected=bool(expected),
        mean=float(im.mean()),on=on,off=off,contrast=contrast,
        odd_even_shift_pixels=lags,odd_even_profile_correlation=scores))
observed=[s['frame'] for s in stats if s['mean']>20]
expected_frames=frames[(frames>=start)&(frames<stop)].tolist()
active=[s for s in stats if s['expected']]
fig,axes=plt.subplots(2,3,figsize=(11,8),constrained_layout=True)
choices=[6,7,10,41,81]
for ax,frame in zip(axes.flat,choices):
    im=images[np.where(frames==frame)[0][0]]
    ax.imshow(im,cmap='gray',vmin=0,vmax=np.percentile(images[5],99.5))
    ax.set_title(f'Frame {frame}, plane {(frame-1)%5+1}')
    ax.set_xlabel('Pixel'); ax.set_ylabel('Acquired line')
axes.flat[-1].imshow(ideal,cmap='gray',vmin=0,vmax=1)
axes.flat[-1].set_title('Requested 100-pixel checkerboard')
fig.savefig(root/(name+'_comparison.png'),dpi=140)
plt.close(fig)
fig,ax=plt.subplots(figsize=(10,3),constrained_layout=True)
for parity,label in enumerate(['Odd lines','Even lines']):
    ax.plot([s['frame'] for s in active],[s['odd_even_shift_pixels'][parity] for s in active],'.-',label=label)
ax.axhline(0,color='k',linewidth=.5)
ax.set(xlabel='Acquired frame',ylabel='Horizontal displacement (pixels)')
ax.legend()
fig.savefig(root/(name+'_drift.png'),dpi=140)
plt.close(fig)
report=dict(file=name,frame_schedule_pass=observed==expected_frames,
    median_contrast=float(np.median([s['contrast'] for s in active])),
    median_profile_correlation=float(np.median([v for s in active for v in s['odd_even_profile_correlation']])),
    first_frame=active[0],last_frame=active[-1],frames=stats)
(root/(name+'_analysis.json')).write_text(json.dumps(report,indent=2))
print(json.dumps({k:v for k,v in report.items() if k!='frames'},indent=2))
