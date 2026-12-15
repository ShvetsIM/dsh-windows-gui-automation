#!/usr/bin/env python3
"""Locate the magenta cursor marker drawn by Save-ScreenCursor -Marker.

The OS cursor is not part of the framebuffer, so screenshots show it only when a
tool composites it. This marker is a pure-magenta crosshair: rare enough in UI to
be found by color, and its centroid is the cursor point.

Usage: python find_marker.py --image shot.png [--tolerance 40] [--limit 3]
"""
import argparse
import collections
import json

import numpy as np
from PIL import Image


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--image", required=True)
    ap.add_argument("--tolerance", type=int, default=40)
    ap.add_argument("--limit", type=int, default=3)
    ap.add_argument("--min-pixels", type=int, default=25)
    args = ap.parse_args()

    arr = np.asarray(Image.open(args.image).convert("RGB")).astype(np.int16)
    target = np.array([255, 0, 255], dtype=np.int16)
    mask = (np.abs(arr - target).max(axis=2) <= args.tolerance)

    H, W = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    found = []
    for yy in range(H):
        row = mask[yy]
        if not row.any():
            continue
        for xx in np.flatnonzero(row):
            if seen[yy, xx]:
                continue
            q = collections.deque([(yy, xx)])
            seen[yy, xx] = True
            sumx = sumy = count = 0
            minx = maxx = xx
            miny = maxy = yy
            while q:
                cy, cx = q.popleft()
                count += 1
                sumx += cx
                sumy += cy
                if cx < minx: minx = cx
                if cx > maxx: maxx = cx
                if cy < miny: miny = cy
                if cy > maxy: maxy = cy
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if count >= args.min_pixels:
                found.append({
                    "x": int(round(sumx / count)),
                    "y": int(round(sumy / count)),
                    "pixels": count,
                    "bbox": [int(minx), int(miny), int(maxx - minx + 1), int(maxy - miny + 1)],
                })
            if len(found) >= args.limit:
                break
        if len(found) >= args.limit:
            break

    found.sort(key=lambda f: f["pixels"], reverse=True)
    print(json.dumps({"markers": found, "color": [255, 0, 255]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
