"""Summarize training vs genuinely frozen held-out raster timing trials."""
import json
import hashlib
import sys
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from scipy.io import loadmat

manifest_file=Path(sys.argv[1])
m=json.loads(manifest_file.read_text())
assert m.get('complete'),'Experiment has not completed'
fig,axes=plt.subplots(1,2,figsize=(12,4),constrained_layout=True)
table=[]
for ax,key,title in zip(axes,['training','validation'],['Training: unchanged starting calibration','Held-out: one frozen correction']):
    for i,r in enumerate(m[key],1):
        points=np.asarray(r['per_volume_phase_us'])
        x=points[:,0]/5+1
        y=points[:,1]
        gaps=np.flatnonzero(np.diff(x)>1.5)+1
        x=np.insert(x,gaps,np.nan); y=np.insert(y,gaps,np.nan)
        ax.plot(x,y,'.-',markersize=3,label=f'Grab {i}')
        table.append(dict(group=key,grab=i,drift_ns_per_frame=r['drift_ns_per_frame'],
            line_drift_ns=r['line_drift_ns'],fit_rms_us=r['fit_rms_us'],
            visible_frames=r['visible_frames'],expected=150,
            maximum_top_error_pixels=r['maximum_observed_top_error_pixels'],
            within_10_pixels=r['within_10_pixels_all_measured_tops'],sections=r['sections']))
    ax.axhline(0,color='k',linewidth=.5)
    ax.axhspan(-.75,.75,color='gray',alpha=.1,label='Approx. +/-10 px near center')
    ax.set(title=title,xlabel='Stimulated volume',xlim=(0,51))
    ax.legend()
for ax in axes: ax.set_ylabel('Strip timing error at top of frame (µs)')
image_file=manifest_file.with_name(m['prefix']+'_comparison.png')
fig.savefig(image_file,dpi=150)
plt.close(fig)
# Show identical frame indices from every trial. No image alignment applied.
fig,axes=plt.subplots(6,3,figsize=(10,18),constrained_layout=True)
for row,r in enumerate(m['training']+m['validation']):
    examples=np.load(manifest_file.parent/(r['name']+'_examples.npz'))
    for col,frame in enumerate([6,126,251]):
        ax=axes[row,col]
        image=examples[str(frame)]
        ax.imshow(image,cmap='gray',vmin=0,vmax=np.percentile(examples['6'],99.5))
        ax.axvline(255.5,color='cyan',linewidth=.5)
        ax.set_title(f"{'Train' if row<3 else 'Held-out'} {row%3+1}: frame {frame}",fontsize=9)
        ax.set_xticks([0,256,511]);ax.set_yticks([0,256,511])
montage_file=manifest_file.with_name(m['prefix']+'_frames.png')
fig.savefig(montage_file,dpi=110)
plt.close(fig)
identities=[]
for group in ('training','validation'):
    for r in m[group]:
        data=loadmat(manifest_file.parent/(r['name']+'_timing.mat'),simplify_cells=True)
        timing=data['timing']
        identities.append(dict(group=group,name=r['name'],
            waveform_sha256=hashlib.sha256(np.asarray(data['waveform'],dtype=np.uint8).tobytes()).hexdigest(),
            frame_period_s=float(timing['framePeriodS']),line_period_s=float(timing['linePeriodS']),
            sample_rate_hz=float(timing['sampleRateHz']),trigger_holdoff=int(timing['triggerHoldOff'])))
heldout_hashes={r['waveform_sha256'] for r in identities if r['group']=='validation'}
assert len(heldout_hashes)==1,'Held-out waveform buffers were not identical'
summary=dict(frozen=m['frozen'],runs=table,waveform_identities=identities,
    identical_heldout_waveforms=True,
    all_heldout_within_10_pixels=all(r['within_10_pixels_all_measured_tops'] for r in m['validation']),
    frozen_sha256=m['frozen_sha256'],comparison=str(image_file),frames=str(montage_file))
manifest_file.with_name(m['prefix']+'_summary.json').write_text(json.dumps(summary,indent=2))
print(json.dumps(summary,indent=2))
