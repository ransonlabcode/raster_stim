"""Compare acquisition-orientation strip images before and after timing fit."""
import sys
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
import tifffile
from scipy.io import loadmat

root=Path(r'V:\temp\stimtest')
after=sys.argv[1]
fig,axes=plt.subplots(2,3,figsize=(11,8),constrained_layout=True)
for row,name in enumerate(['verify_frame6_run2',after]):
    meta=loadmat(root/(name+'_timing.mat'),simplify_cells=True)
    channels=np.atleast_1d(meta['savedChannels']).astype(int).tolist()
    with tifffile.TiffFile(next(root.glob(name+'_*.tif'))) as f:
        for col,frame in enumerate([6,16,26]):
            im=f.pages[(frame-1)*len(channels)+channels.index(1)].asarray()
            ax=axes[row,col]
            ax.imshow(im,cmap='gray',vmin=0,vmax=np.percentile(im,99.5))
            ax.axvline(255.5,color='cyan',linewidth=.6)
            ax.set_title(f"{'Before' if row==0 else 'Calibrated'}: frame {frame}, plane 1")
            ax.set_xlabel('Pixel'); ax.set_ylabel('Acquired line')
fig.savefig(root/(after+'_comparison.png'),dpi=140)
print(root/(after+'_comparison.png'))
