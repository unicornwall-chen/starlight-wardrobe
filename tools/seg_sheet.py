"""把 AI 拆件圖去背並切成個別物件：回傳/輸出每個物件的 RGBA 與在原圖的 bbox。"""
import sys, os, json
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

def cutout(path, white_thr=236, sat_thr=18, min_area=1500):
    rgb = np.array(Image.open(path).convert("RGB")).astype(np.int16)
    mn = rgb.min(2); mx = rgb.max(2)
    whiteish = (mn >= white_thr) & ((mx - mn) <= sat_thr)
    lab, n = ndi.label(whiteish)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    fg = ~bg
    # 物件：前景連通區塊（膨脹一點把同一件的碎片連起來）
    lab2, n2 = ndi.label(ndi.binary_dilation(fg, iterations=6))
    objs = []
    for i in range(1, n2 + 1):
        m = (lab2 == i) & fg
        area = int(m.sum())
        if area < min_area:
            continue
        ys, xs = np.where(m)
        objs.append({"id": len(objs), "bbox": [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1], "area": area, "mask": m})
    return rgb.astype(np.uint8), bg, objs

if __name__ == "__main__":
    rgb, bg, objs = cutout(sys.argv[1])
    for o in objs:
        print(o["id"], o["bbox"], o["area"])
