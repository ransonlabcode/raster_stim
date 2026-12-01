"""Streaming analysis for independent 50-volume strip timing trials."""
import json
import re
from pathlib import Path
import numpy as np
import tifffile
from scipy.io import loadmat
from scipy.ndimage import uniform_filter1d
from types import SimpleNamespace

def linregress(x,y):
    slope,intercept=np.polyfit(x,y,1)
    error=y-(intercept+slope*x)
    stderr=np.sqrt(np.sum(error**2)/max(1,len(x)-2)/np.sum((x-np.mean(x))**2))
    return SimpleNamespace(slope=slope,stderr=stderr)

FIELDS=('frameStartOffsetS','framePeriodCorrectionS','linePeriodCorrectionS')

def analyze(root, name, frozen):
    root=Path(root)
    meta=loadmat(root/(name+'_timing.mat'),simplify_cells=True)
    timing=meta['timing']
    assert int(timing['recordVolumes'])==50
    for field in FIELDS:
        assert abs(float(timing[field])-float(frozen[field]))<1e-18,(name,field,'timing changed')
    channels=np.atleast_1d(meta['savedChannels']).astype(int).tolist()
    edges=np.r_[0,np.cumsum(timing['acquisitionMask'])]/timing['sampleRateAcq']
    points=[]
    top={}
    timestamps=[]
    examples={}
    files=list(root.glob(name+'_*.tif'))
    assert len(files)==1,files
    with tifffile.TiffFile(files[0]) as tif:
        pages=list(tif.pages)[channels.index(1)::len(channels)]
        for page in pages:
            frame=int(re.search(r'(?m)^frameNumberAcquisition\s*=\s*(\d+)',page.description)[1])
            timestamps.append(float(re.search(r'(?m)^frameTimestamps_sec\s*=\s*([^\r\n]+)',page.description)[1]))
            if not (6<=frame<256) or (frame-1)%5 not in (0,2,4): continue
            im=page.asarray().astype(float)
            if frame in (6,126,251): examples[frame]=im.astype(np.float32)
            top[frame]=[]
            for parity in (0,1):
                for start in range(0,320,16):
                    profile=uniform_filter1d(im[start+parity:start+16:2].mean(axis=0),7)
                    weights=np.maximum(profile-np.median(profile)-100,0)
                    mass=weights.sum()
                    if mass<5000 or (weights[:10].sum()+weights[-10:].sum())/mass>.03: continue
                    center=float(weights@(np.arange(512)+.5)/mass)
                    if not 60<center<452: continue
                    phase=np.interp(center,np.arange(513),edges)-edges[256]
                    if bool(parity)^bool(timing['reverseLineRead']): phase=-phase
                    points.append([1,frame-6,start+parity+7,phase])
                    if start==0: top[frame].append(center)
    a=np.asarray(points)
    assert len(a)>100,'Insufficient unclipped strip measurements'
    # A centered bar repeats every resonant half-period. If it leaves the
    # FOV and returns a sweep later, raw centroid phase wraps. Bridge gaps
    # using the slope of the preceding visible segment, recording the choice.
    half_period=float(timing['linePeriodS'])
    if not timing['bidirectional']: half_period/=2
    history=[]
    unwrap_events=[]
    for frame_index in np.unique(a[:,1]):
        selected=a[:,1]==frame_index
        raw=float(np.median(a[selected,3]))
        predicted=raw
        if history:
            slope=0 if len(history)<3 else np.polyfit(np.asarray(history[-15:])[:,0],np.asarray(history[-15:])[:,1],1)[0]
            predicted=history[-1][1]+slope*(frame_index-history[-1][0])
        turns=int(np.round((predicted-raw)/half_period))
        a[selected,3]+=turns*half_period
        if turns and (not history or turns!=history[-1][2]):
            unwrap_events.append(dict(frame=int(frame_index+6),sweeps=turns,
                prediction_error_us=float((raw+turns*half_period-predicted)*1e6)))
        history.append([frame_index,raw+turns*half_period,turns])
    good=np.ones(len(a),bool)
    for _ in range(5):
        beta=np.linalg.lstsq(a[good,:3],a[good,3],rcond=None)[0]
        residual=a[:,3]-a[:,:3]@beta
        scale=max(.1e-6,1.4826*np.median(np.abs(residual[good]-np.median(residual[good]))))
        good=np.abs(residual)<4*scale
    per_frame=[]
    for frame_index in np.unique(a[good,1]):
        selected=good & (a[:,1]==frame_index)
        if selected.sum()<20: continue
        phase=float(np.median(a[selected,3]-beta[2]*a[selected,2]))
        per_frame.append([float(frame_index),phase])
    volumes=[]
    for volume in range(50):
        selected=[p for p in per_frame if int(p[0])//5==volume]
        if len(selected)>=2: volumes.append(np.mean(selected,axis=0).tolist())
    assert len(volumes)>=5,'Too few visible volumes to estimate drift'
    v=np.asarray(volumes)
    slope=linregress(v[:,0],v[:,1])
    ci=1.96*slope.stderr # approximate within-run interval; not between-run variability
    sections=[]
    for lo,hi in ((0,17),(17,34),(34,50)):
        section=v[(v[:,0]//5>=lo)&(v[:,0]//5<hi)]
        if len(section)>=4:
            fit=linregress(section[:,0],section[:,1])
            sections.append(dict(first_volume=lo+1,last_volume=hi,visible_volumes=len(section),
                drift_ns_per_frame=float(fit.slope*1e9)))
        else: sections.append(dict(first_volume=lo+1,last_volume=hi,visible_volumes=len(section),drift_ns_per_frame=None))
    correction={field:float(timing[field]-b) for field,b in zip(FIELDS,beta)}
    first_points=a[a[:,1]==0]
    first_offset=float(np.polyfit(first_points[:,2],first_points[:,3],1)[1]) if len(first_points)>=20 else float(beta[0])
    # Anchor the starting offset to the actual first frame, not an intercept
    # extrapolated from a long record that may have changing drift.
    correction['frameStartOffsetS']=float(timing['frameStartOffsetS']-first_offset)
    report=dict(name=name,applied={f:float(timing[f]) for f in FIELDS},
        offset_us=float(beta[0]*1e6),drift_ns_per_frame=float(beta[1]*1e9),
        line_drift_ns=float(beta[2]*1e9),volume_fit_drift_ns_per_frame=float(slope.slope*1e9),
        volume_fit_approx_95ci_ns_per_frame=[float((slope.slope-ci)*1e9),float((slope.slope+ci)*1e9)],
        fit_rms_us=float(np.sqrt(np.mean(residual[good]**2))*1e6),
        visible_frames=len(per_frame),expected_visible_frames=150,visible_volumes=len(volumes),
        top_centers=top,sections=sections,per_frame_phase_us=[[f,p*1e6] for f,p in per_frame],
        per_volume_phase_us=[[f,p*1e6] for f,p in volumes],proposed=correction,
        recorded_frame_period_s=float(np.median(np.diff(timestamps))),
        first_frame_centers=top.get(6,[]),last_frame_centers=top.get(255,[]))
    report['phase_unwrap_events']=unwrap_events
    report['initial_offset_us']=first_offset*1e6
    report['unwrap_assumption']='Timing changes smoothly across missing/clipped intervals; sweep count inferred from preceding visible slope.'
    report['maximum_observed_top_error_pixels']=float(max([abs(x-256) for centers in top.values() for x in centers],default=float('nan')))
    # This criterion is declared before examining held-out runs. Missing bars fail it.
    report['within_10_pixels_all_measured_tops']=bool(len(per_frame)>=143 and
        sum(len(c)==2 for c in top.values())>=143 and report['maximum_observed_top_error_pixels']<=10)
    (root/(name+'_drift50.json')).write_text(json.dumps(report,indent=2))
    np.savez_compressed(root/(name+'_examples.npz'),**{str(k):v for k,v in examples.items()})
    return report
