# 用法：python tools/align_socks.py <原始1440x2160素體> <原始1440x2160鞋子圖> <輸出>（之後再跑 crop_layers.py）
"""Fit each sock (left/right half of a shoe image) onto the body's leg:
horizontal shift + slight horizontal scale, fitted on sock rows above the ankle."""
import sys, json
import numpy as np
from PIL import Image

BODY = sys.argv[1]          # full-canvas base_body.png (original 1440x2160)
SPLIT = 742                 # column between the legs
ANKLE = 1720                # fit only on rows above this (sock on the leg)

body = np.array(Image.open(BODY).convert("RGBA"))[:, :, 3] > 20

def span(row, lo, hi):
    c = np.where(row[lo:hi])[0]
    return (lo + c.min(), lo + c.max()) if len(c) else None

def fit(shoe_alpha, side):
    lo, hi = (520, SPLIT) if side == "L" else (SPLIT, 960)
    top = np.where(shoe_alpha[:, lo:hi].any(1))[0].min()
    dcs, scales = [], []
    for y in range(top + 25, ANKLE, 4):
        b = span(body[y], lo, hi); s = span(shoe_alpha[y], lo, hi)
        if not b or not s:
            continue
        bw, sw = b[1] - b[0], s[1] - s[0]
        if sw < 30 or sw > bw * 1.6:      # skip bows / frills
            continue
        dcs.append((b[0] + b[1]) / 2 - (s[0] + s[1]) / 2)
        scales.append((bw + 4) / sw)
    dc = float(np.median(dcs)) if dcs else 0.0
    sc = float(np.clip(np.median(scales), 1.0, 1.15)) if scales else 1.0
    centre = None
    rows = [span(shoe_alpha[y], lo, hi) for y in range(top + 25, ANKLE, 4)]
    rows = [r for r in rows if r]
    centre = float(np.median([(a + b) / 2 for a, b in rows]))
    return dc, sc, centre

def transform_half(img, side, dc, sc, centre):
    arr = np.array(img)
    out = np.zeros_like(arr)
    h, w = arr.shape[:2]
    lo, hi = (0, SPLIT) if side == "L" else (SPLIT, w)
    half = Image.fromarray(np.where(
        (np.arange(w)[None, :, None] >= lo) & (np.arange(w)[None, :, None] < hi), arr, 0).astype(np.uint8))
    # x' = centre + dc + (x - centre) * sc
    a = 1.0 / sc
    c = centre - (centre + dc) * a
    return half.transform(img.size, Image.AFFINE, (a, 0, c, 0, 1, 0), resample=Image.BICUBIC)

if __name__ == "__main__":
    shoe_path, out_path = sys.argv[2], sys.argv[3]
    img = Image.open(shoe_path).convert("RGBA")
    alpha = np.array(img)[:, :, 3] > 20
    result = Image.new("RGBA", img.size, (0, 0, 0, 0))
    info = {}
    for side in ("L", "R"):
        dc, sc, centre = fit(alpha, side)
        info[side] = {"shift": round(dc, 1), "scale": round(sc, 3)}
        result.alpha_composite(transform_half(img, side, dc, sc, centre))
    result.save(out_path)
    print(json.dumps(info))
