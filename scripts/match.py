#!/usr/bin/env python3
"""Template matching for GUI automation (no OpenCV needed).

Normalized cross-correlation (TM_CCOEFF_NORMED) computed with numpy FFT, plus
integral images for local mean/variance. Prints JSON with match centers in the
haystack's pixel coordinates.

Usage:
  python match.py --haystack screen.png --template btn.png [--threshold 0.8] [--limit 5]
  python match.py --haystack screen.png --template btn.png --scales 0.9,1.0,1.1
  python match.py --selftest
"""
import argparse
import json
import math
import sys

import numpy as np
from PIL import Image


def load_gray(path):
    # float64: float32 FFT noise on 4K screenshots produces scores above 1.0
    return np.asarray(Image.open(path).convert("L"), dtype=np.float64)


def ncc_map(hay, tpl):
    """Return (scores, map_shape) for valid positions, or (None, None)."""
    H, W = hay.shape
    h, w = tpl.shape
    if h > H or w > W:
        return None, None
    t0 = tpl - tpl.mean()
    t_energy = float((t0 * t0).sum())
    if t_energy <= 1e-9:
        return None, None

    fh = np.fft.rfft2(hay, s=(H + h - 1, W + w - 1))
    ft = np.fft.rfft2(np.flipud(np.fliplr(t0)), s=(H + h - 1, W + w - 1))
    corr = np.fft.irfft2(fh * ft, s=(H + h - 1, W + w - 1))
    num = corr[h - 1:H, w - 1:W]

    padded = np.pad(hay, ((1, 0), (1, 0)))
    ii = padded.cumsum(0).cumsum(1)
    ii2 = np.pad(hay * hay, ((1, 0), (1, 0))).cumsum(0).cumsum(1)

    a = ii[h:H + 1, w:W + 1]
    b = ii[0:H - h + 1, w:W + 1]
    c = ii[h:H + 1, 0:W - w + 1]
    d = ii[0:H - h + 1, 0:W - w + 1]
    s1 = a - b - c + d

    a2 = ii2[h:H + 1, w:W + 1]
    b2 = ii2[0:H - h + 1, w:W + 1]
    c2 = ii2[h:H + 1, 0:W - w + 1]
    d2 = ii2[0:H - h + 1, 0:W - w + 1]
    s2 = a2 - b2 - c2 + d2

    n = float(h * w)
    var = s2 - (s1 * s1) / n
    var = np.clip(var, 0.0, None)
    denom = np.sqrt(var * t_energy)
    scores = np.divide(num, denom, out=np.zeros_like(num), where=denom > 1e-9)
    np.clip(scores, -1.0, 1.0, out=scores)
    return scores, scores.shape


def find_matches(hay, tpl, threshold, limit):
    scores, shape = ncc_map(hay, tpl)
    if scores is None:
        return []
    h, w = tpl.shape
    flat = scores.ravel()
    order = np.argsort(flat)[::-1]
    picked = []
    min_dist = max(4, min(h, w) // 3)
    for idx in order:
        s = float(flat[idx])
        if s < threshold:
            break
        y, x = divmod(int(idx), scores.shape[1])
        cy, cx = y + h // 2, x + w // 2
        if any((cx - px) ** 2 + (cy - py) ** 2 < min_dist ** 2 for px, py in [(p["cx"], p["cy"]) for p in picked]):
            continue
        picked.append({"x": x, "y": y, "w": w, "h": h, "cx": cx, "cy": cy, "score": round(s, 4)})
        if len(picked) >= limit:
            break
    return picked


def correlate_valid(a, k):
    """Correlation of image a with kernel k, 'valid' region: out[y,x] = sum a[y+i,x+j]*k[i,j]."""
    H, W = a.shape
    h, w = k.shape
    fa = np.fft.rfft2(a, s=(H + h - 1, W + w - 1))
    fk = np.fft.rfft2(np.flipud(np.fliplr(k)), s=(H + h - 1, W + w - 1))
    c = np.fft.irfft2(fa * fk, s=(H + h - 1, W + w - 1))
    return c[h - 1:H, w - 1:W]


def find_matches_masked(hay, rgba, threshold, limit, alpha_min=200):
    """Masked NCC: only pixels whose template alpha >= alpha_min participate."""
    alpha = rgba[:, :, 3].astype(np.float64)
    mask = (alpha >= alpha_min).astype(np.float64)
    if mask.sum() < 12:
        return []
    rgb = rgba[:, :, :3].astype(np.float64)
    gray = rgb @ np.array([0.299, 0.587, 0.114])
    mean_t = float((gray * mask).sum() / mask.sum())
    t0 = (gray - mean_t) * mask          # sum(mask * t0) == 0 by construction
    energy = float((t0 * t0).sum())
    if energy <= 1e-9:
        return []

    n_w = float(mask.sum())
    num = correlate_valid(hay, t0)
    sum_i = correlate_valid(hay, mask)
    sum_i2 = correlate_valid(hay * hay, mask)
    var_i = np.clip(sum_i2 - (sum_i * sum_i) / n_w, 0.0, None)
    denom = np.sqrt(var_i * energy)
    scores = np.divide(num, denom, out=np.zeros_like(num), where=denom > 1e-9)
    np.clip(scores, -1.0, 1.0, out=scores)

    h, w = mask.shape
    flat = scores.ravel()
    order = np.argsort(flat)[::-1]
    picked = []
    min_dist = max(4, min(h, w) // 3)
    for idx in order:
        s = float(flat[idx])
        if s < threshold:
            break
        y, x = divmod(int(idx), scores.shape[1])
        cy, cx = y + h // 2, x + w // 2
        if any((cx - p["cx"]) ** 2 + (cy - p["cy"]) ** 2 < min_dist ** 2 for p in picked):
            continue
        picked.append({"x": x, "y": y, "w": w, "h": h, "cx": cx, "cy": cy, "score": round(s, 4)})
        if len(picked) >= limit:
            break
    return picked


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--haystack")
    ap.add_argument("--template")
    ap.add_argument("--threshold", type=float, default=0.8)
    ap.add_argument("--limit", type=int, default=5)
    ap.add_argument("--scales", default="1.0")
    ap.add_argument("--masked", action="store_true", help="use template alpha as mask (cursor shape)")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        rng = np.random.default_rng(7)
        base = (rng.random((300, 400)) * 255).astype(np.float32)
        base[100:140, 200:260] = 25.0
        base[105:135, 205:255] = 230.0
        tpl = base[100:140, 200:260].copy()
        matches = find_matches(base, tpl, 0.95, 3)
        ok = bool(matches) and abs(matches[0]["x"] - 200) <= 1 and abs(matches[0]["y"] - 100) <= 1
        print(json.dumps({"selftest_ok": ok, "matches": matches[:3]}, ensure_ascii=False))
        return 0 if ok else 1

    hay = load_gray(args.haystack)
    if args.masked:
        rgba = np.asarray(Image.open(args.template).convert("RGBA"))
        matches = find_matches_masked(hay, rgba, args.threshold, args.limit)
        print(json.dumps({"matches": matches}, ensure_ascii=False))
        return 0

    tpl0 = load_gray(args.template)
    best = []
    for sc in [float(s) for s in args.scales.split(",") if s.strip()]:
        if abs(sc - 1.0) < 1e-9:
            tpl = tpl0
        else:
            new_w = max(4, int(round(tpl0.shape[1] * sc)))
            new_h = max(4, int(round(tpl0.shape[0] * sc)))
            tpl = np.asarray(
                Image.fromarray(tpl0.astype(np.uint8)).resize((new_w, new_h), Image.BILINEAR),
                dtype=np.float32,
            )
        for m in find_matches(hay, tpl, args.threshold, args.limit):
            m["scale"] = sc
            best.append(m)
    best.sort(key=lambda m: m["score"], reverse=True)
    print(json.dumps({"matches": best[: args.limit]}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
