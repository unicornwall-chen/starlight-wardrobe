"""從 AI 拆件圖切出物件 → 去背（含白邊還原）→ 縮放貼到 1440x2160 素體畫布。
用法：python fit_items.py <config.json> <輸出資料夾>"""
import sys, os, json, math
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seg_sheet import cutout

W, H = 1440, 2160

def extract(sheet, comp_ids, holes, holes_region=None):
    rgb, bg, objs = cutout(sheet)
    m = np.zeros(bg.shape, bool)
    for cid in comp_ids:
        m |= objs[cid]["mask"]
    # 把物件 bbox 內的非背景都算進來（細線、小碎片）
    ys, xs = np.where(m)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    pad = 4
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad); x1, y1 = min(bg.shape[1], x1 + pad), min(bg.shape[0], y1 + pad)
    sub_rgb = rgb[y0:y1, x0:x1].astype(np.float32)
    fg = ~bg[y0:y1, x0:x1]
    # 只保留跟選定物件連在一起的前景
    lab, _ = ndi.label(ndi.binary_dilation(fg, iterations=6))
    keep_labels = set(np.unique(lab[m[y0:y1, x0:x1]])) - {0}
    fg &= np.isin(lab, list(keep_labels))
    mn = sub_rgb.min(2); mx = sub_rgb.max(2)
    if holes:
        # 被包住的白色區塊（臉的位置、項鍊圈內、提把圈內）也挖空
        whiteish = (mn >= 232) & ((mx - mn) <= 20) & fg
        hl, hn = ndi.label(whiteish)
        sizes = ndi.sum(whiteish, hl, range(1, hn + 1))
        hh = whiteish.shape[0]
        for i, s in enumerate(sizes, 1):
            if s >= holes:
                region = hl == i
                if holes_region:
                    # 只挖指定高度範圍內的洞（例如提把圈在上半部）
                    ys = np.where(region.any(1))[0]
                    cy = (ys.min() + ys.max()) / 2 / hh
                    if not (holes_region[0] <= cy <= holes_region[1]):
                        continue
                fg &= ~region
    # 柔邊：邊緣 2px 依「離白色多遠」決定透明度，並把白色混色還原
    alpha = fg.astype(np.float32)
    dist = ndi.distance_transform_edt(fg)
    edge = fg & (dist <= 2.5)
    a_edge = np.clip((255.0 - mn) / 70.0, 0.0, 1.0)
    alpha = np.where(edge, np.maximum(a_edge, 0.0), alpha)
    alpha = ndi.gaussian_filter(alpha, 0.6) * fg + alpha * 0  # 輕微柔化
    alpha = np.clip(alpha, 0, 1)
    safe = np.maximum(alpha, 1e-3)[..., None]
    col = np.clip((sub_rgb - (1 - alpha[..., None]) * 255.0) / safe, 0, 255)
    out = np.dstack([col, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")

def place(img, scale, anchor_src, anchor_dst, rotate=0.0):
    """把 img 縮放 scale，使 img 上的 anchor_src（相對 0~1）落在畫布 anchor_dst。"""
    w, h = img.size
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    im = img.resize((nw, nh), Image.LANCZOS)
    ax, ay = anchor_src[0] * nw, anchor_src[1] * nh
    if rotate:
        im = im.rotate(rotate, resample=Image.BICUBIC, expand=True, center=(ax, ay))
        # expand 後錨點位置要重新算
        rad = math.radians(rotate)
        cx, cy = nw / 2, nh / 2
        dx, dy = ax - cx, ay - cy
        rx = dx * math.cos(rad) + dy * math.sin(rad)
        ry = -dx * math.sin(rad) + dy * math.cos(rad)
        ax, ay = im.width / 2 + rx, im.height / 2 + ry
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    canvas.alpha_composite(im, (round(anchor_dst[0] - ax), round(anchor_dst[1] - ay)))
    return canvas

def split_rows(canvas, y_cut, below_to_back=True):
    """以 y_cut 把畫布拆成上（前層）與全部（後層）。"""
    a = np.array(canvas)
    front = a.copy(); front[y_cut:, :, 3] = 0
    return Image.fromarray(front), canvas

def face_opening(img):
    """髮型的臉部開口：從中線往下找第一個透明列，量那附近的開口寬度。回傳 (cx, top, width)。"""
    a = np.array(img)[:, :, 3] > 20
    h, w = a.shape
    cx = w // 2
    top = None
    for y in range(h):
        if not a[y, cx] and a[:y, cx].any():
            top = y; break
    spans = []
    for y in range(top, min(h, top + int(h * 0.30))):
        if a[y, cx]: continue
        l = cx
        while l > 0 and not a[y, l - 1]: l -= 1
        r = cx
        while r < w - 1 and not a[y, r + 1]: r += 1
        if l > 0 and r < w - 1:
            spans.append((l, r))
    widths = [s[1] - s[0] for s in spans]
    k = int(np.argsort(widths)[int(len(widths) * 0.8)])   # 取較寬處（約臉頰高度）
    l, r = spans[k]
    return (l + r) / 2, top, r - l

def hole_bbox(img):
    """找出圖中最大的透明「洞」（被物件包住的透明區）bbox，回傳相對座標。"""
    a = np.array(img)[:, :, 3] < 10
    lab, n = ndi.label(a)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])))
    best = None
    for i in range(1, n + 1):
        if i in border: continue
        s = (lab == i).sum()
        if best is None or s > best[0]: best = (s, i)
    if not best: return None
    ys, xs = np.where(lab == best[1])
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

if __name__ == "__main__":
    cfg = json.load(open(sys.argv[1], encoding="utf-8"))
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for it in cfg["items"]:
        img = extract(cfg["sheets"][it["sheet"]], it["comps"], it.get("holes", 0), it.get("holes_region"))
        img.save(os.path.join(out, it["id"] + "_cut.png"))
        w, h = img.size
        if it.get("fit") == "face_hole":
            fcx, ftop, fw = face_opening(img)
            scale = it["face_w"] / fw
            anchor_src = (fcx / w, ftop / h)
            anchor_dst = (it["face_cx"], it["face_top"])
        else:
            scale = it["width"] / w
            anchor_src = tuple(it.get("anchor", [0.5, 0.0]))
            anchor_dst = tuple(it["dst"])
        canvas = place(img, scale, anchor_src, anchor_dst, it.get("rotate", 0.0))
        if it.get("split") == "hair":
            front, back = split_rows(canvas, it["cut_y"])
            if it.get("clear_face_below"):
                # 臉的範圍（素體不透明處）在這個高度以下的頭髮移到後層，避免蓋住嘴巴下巴
                body = np.array(Image.open(cfg["body"]).convert("RGBA"))[:, :, 3] > 20
                fa = np.array(front)
                y0 = it["clear_face_below"]
                mask = np.zeros(body.shape, bool); mask[y0:it["cut_y"], :] = body[y0:it["cut_y"], :]
                fa[mask, 3] = 0
                front = Image.fromarray(fa)
            front.save(os.path.join(out, it["id"] + "_wear.png")); back.save(os.path.join(out, it["id"] + "_back.png"))
        elif it.get("split") == "ring":
            a = np.array(canvas)
            ys = np.where(a[:, :, 3].any(1))[0]; mid = int(it.get("ring_mid", (ys.min() + ys.max()) / 2))
            front = a.copy(); front[:mid, :, 3] = 0
            back = a.copy(); back[mid:, :, 3] = 0
            Image.fromarray(front).save(os.path.join(out, it["id"] + "_wear.png"))
            Image.fromarray(back).save(os.path.join(out, it["id"] + "_back.png"))
        else:
            canvas.save(os.path.join(out, it["id"] + "_wear.png"))
        print(it["id"], "scale=%.3f" % scale, canvas.getbbox())
