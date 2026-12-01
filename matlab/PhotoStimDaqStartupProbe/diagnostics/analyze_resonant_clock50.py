"""Measure center-strip drift from a resonant-timebase 50-volume grab."""
import json
import sys
from pathlib import Path

import numpy as np
import tifffile
from scipy.ndimage import uniform_filter1d


def analyze(tiff_path, timing_path):
    tiff_path = Path(tiff_path)
    timing_path = Path(timing_path)
    frames = {}
    with tifffile.TiffFile(tiff_path) as tif:
        for index, page in enumerate(tif.pages):
            # The saved TIFF interleaves channels; channel 1 is the odd-
            # numbered ScanImage channel at indices 0, 2, 4, ... .
            if index % 2:
                continue
            description = page.description or ""
            line = next((x for x in description.splitlines()
                         if x.startswith("frameNumberAcquisition")), None)
            if line is None:
                continue
            frame = int(line.split("=", 1)[1])
            frames[frame] = page.asarray().astype(float)

    points = []
    for frame, image in sorted(frames.items()):
        if frame < 6 or frame > 255 or (frame - 1) % 5 not in (0, 2, 4):
            continue
        centers = []
        for parity in (0, 1):
            for start in range(0, 320, 16):
                profile = uniform_filter1d(
                    image[start + parity:start + 16:2].mean(axis=0), 7)
                background = np.percentile(profile, 20)
                weights = np.maximum(profile - background, 0)
                weights[:150] = 0
                weights[362:] = 0
                mass = weights.sum()
                if mass < 1000:
                    continue
                center = float(weights @ (np.arange(512) + 0.5) / mass)
                centers.append(center)
        if centers:
            points.append({"frame": frame, "center": float(np.median(centers)),
                           "measurements": len(centers)})

    if len(points) < 20:
        raise RuntimeError(f"Only {len(points)} stimulated frames were detected")
    x = np.asarray([p["frame"] for p in points], dtype=float)
    y = np.asarray([p["center"] for p in points], dtype=float)
    slope = float(np.polyfit(x, y, 1)[0])
    result = {
        "tiff": str(tiff_path),
        "timing": str(timing_path),
        "acquired_frames": len(frames),
        "detected_stimulated_frames": len(points),
        "expected_stimulated_frames": 150,
        "first_center_median": float(np.median(y[:10])),
        "last_center_median": float(np.median(y[-10:])),
        "center_min": float(y.min()),
        "center_max": float(y.max()),
        "drift_px_per_frame": slope,
        "drift_px_over_record": float(slope * (x[-1] - x[0])),
        "points": points,
    }
    return result


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: analyze_resonant_clock50.py TIFF TIMING_MAT")
    report = analyze(sys.argv[1], sys.argv[2])
    output = Path(sys.argv[1]).with_name(Path(sys.argv[1]).stem + "_resclock_analysis.json")
    output.write_text(json.dumps(report, indent=2))
    print(json.dumps({k: v for k, v in report.items() if k != "points"}, indent=2))
