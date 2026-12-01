"""Inspect raw logged channel-1 frames against the frame-six strip schedule."""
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
from scipy.ndimage import binary_opening

root = Path(r'V:\temp\stimtest')
name = sys.argv[1]
files = sorted(root.glob(name + '_*.tif'))
assert len(files) == 1, files
meta = loadmat(root / (name + '_timing.mat'), simplify_cells=True)
channels = np.atleast_1d(meta['savedChannels']).astype(int)
channel_index = list(channels).index(1)
with tifffile.TiffFile(files[0]) as tif:
    pages = list(tif.pages)[channel_index::len(channels)]
    images = np.stack([p.asarray() for p in pages]).astype(float)
    frames = np.array([int(re.search(r'(?m)^frameNumberAcquisition\s*=\s*(\d+)', p.description)[1]) for p in pages])
t = meta['timing']
last = 6 + 5 * int(t['recordVolumes'])
means = images.mean(axis=(1, 2))
baseline = float(np.median(means[:5]))
noise = float(max(1, np.std(means[:5])))
result = []
for frame, image, mean in zip(frames, images, means):
    plane = (int(frame) - 1) % 5 + 1
    expected = 6 <= frame < last and plane in (1, 3, 5)
    row_base = np.median(image, axis=1, keepdims=True)
    weight = np.maximum(0, image-row_base-100)
    centers = (weight @ (np.arange(image.shape[1])+0.5)) / np.maximum(weight.sum(axis=1), 1)
    result.append(dict(frame=int(frame), plane=plane, expected=bool(expected),
        mean=float(mean), above_baseline=float(mean-baseline),
        odd_center=float(np.median(centers[:350:2])),
        even_center=float(np.median(centers[1:350:2])),
        bottom_to_top=float(image[-100:].mean()/max(1,image[:300].mean()))))
if '--no-plot' not in sys.argv:
    volume_rows=int(np.ceil(len(images)/5))
    fig, axs = plt.subplots(volume_rows, 5, figsize=(12, 2.1*volume_rows), constrained_layout=True)
    vmax = np.percentile(images, 99.7)
    for ax, image, row in zip(axs.flat, images, result):
        ax.imshow(image, cmap='gray', vmin=0, vmax=vmax)
        ax.set_title(f"F{row['frame']} P{row['plane']} {'ON' if row['expected'] else 'OFF'}", fontsize=9)
        ax.axis('off')
    fig.savefig(root / (name+'_montage.png'), dpi=120)
    plt.close(fig)
observed = frames[means > baseline + max(20, 10*noise)].tolist()
expected = [r['frame'] for r in result if r['expected']]
edges = np.r_[0, np.cumsum(t['acquisitionMask'])] / t['sampleRateAcq']
active_rows = [r for r in result if r['expected']]
phase = [(np.interp(r['odd_center'], np.arange(513), edges) -
          np.interp(r['even_center'], np.arange(513), edges))/2 for r in active_rows]
phase_fit = np.polyfit([r['frame']-6 for r in active_rows], phase, 1)
guards = []
for i, row in enumerate(result):
    if row['expected'] and row['plane'] == 5:
        profile = images[i].mean(axis=1)
        # Reject isolated hot rows in the otherwise blank guard interval.
        active_lines = np.flatnonzero(binary_opening(profile > baseline + 20, structure=np.ones(5)))
        cutoff = int(active_lines[-1]+1) if len(active_lines) else 0
        guards.append(dict(frame=row['frame'], last_lit_row=cutoff,
            blank_tail_ms=float(1000*(t['framePeriodS']-cutoff*t['linePeriodS']))))
summary = dict(file=str(files[0]), baseline=baseline, noise=noise,
    observed_active_frames=observed, expected_active_frames=expected,
    frame_schedule_pass=observed == expected,
    phase_drift_us_per_frame=float(phase_fit[0]*1e6), guards=guards, frames=result)
(root / (name+'_analysis.json')).write_text(json.dumps(summary, indent=2))
print(json.dumps({k:v for k,v in summary.items() if k != 'frames'}, indent=2))
