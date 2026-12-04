"""v7 圖層裁切工具：把 1440x2160 全畫布的衣服圖裁到只剩內容範圍，
並把位移合併寫入 resources/layer_offsets.json（已裁切過的圖會自動略過）。

用法（在專案資料夾執行，需要 Python 3 與 Pillow：pip install pillow）：
    python tools/crop_layers.py .
"""
import sys, json, glob, os
from PIL import Image

root = sys.argv[1]
CANVAS = (1440, 2160)
PAD = 4
out = os.path.join(root, "resources", "layer_offsets.json")
offsets = {}
if os.path.exists(out):
    with open(out, encoding="utf-8") as f:
        offsets = json.load(f)
new_count = 0
before = after = 0
for path in sorted(glob.glob(os.path.join(root, "assets", "**", "*.png"), recursive=True)):
    im = Image.open(path)
    if im.size != CANVAS:
        continue
    im = im.convert("RGBA")
    bbox = im.getchannel("A").point(lambda a: 255 if a > 2 else 0).getbbox()
    if bbox is None:
        continue
    x0, y0, x1, y1 = bbox
    x0, y0 = max(0, x0 - PAD), max(0, y0 - PAD)
    x1, y1 = min(CANVAS[0], x1 + PAD), min(CANVAS[1], y1 + PAD)
    cropped = im.crop((x0, y0, x1, y1))
    before += CANVAS[0] * CANVAS[1]
    after += cropped.size[0] * cropped.size[1]
    cropped.save(path, optimize=True)
    rel = "res://" + os.path.relpath(path, root).replace(os.sep, "/")
    new_count += 1
    offsets[rel] = [round((x0 + x1) / 2 - CANVAS[0] / 2, 1), round((y0 + y1) / 2 - CANVAS[1] / 2, 1)]

with open(out, "w", encoding="utf-8") as f:
    json.dump(offsets, f, ensure_ascii=False, indent=1)
if new_count:
    print(f"裁切 {new_count} 張圖層，像素 {before/1e6:.1f}M -> {after/1e6:.1f}M ({after/before:.0%})")
else:
    print("沒有需要裁切的 1440x2160 圖層")
