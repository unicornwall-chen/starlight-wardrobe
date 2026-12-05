"""把一套已對位的服裝加進遊戲：複製圖層、產生圖示、.tres、盲盒、ItemDatabase、任務標籤。
用法：python add_theme.py <遊戲資料夾> <對位輸出資料夾> <theme.json>"""
import sys, os, glob, json, shutil
from PIL import Image
G, FIT, META = sys.argv[1], sys.argv[2], sys.argv[3]
m = json.load(open(META, encoding="utf-8"))
T = m["theme"]
dst = os.path.join(G, "assets/clothing", T); os.makedirs(dst, exist_ok=True)
for f in glob.glob(os.path.join(FIT, f"{T}_*_wear.png")) + glob.glob(os.path.join(FIT, f"{T}_*_back.png")):
    shutil.copy2(f, os.path.join(dst, os.path.basename(f)))
for f in glob.glob(os.path.join(FIT, f"{T}_*_cut.png")):
    im = Image.open(f).convert("RGBA"); S, pad = 384, 22
    s = min((S - 2 * pad) / im.width, (S - 2 * pad) / im.height)
    t = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0)); icon.alpha_composite(t, ((S - t.width) // 2, (S - t.height) // 2))
    icon.save(os.path.join(dst, os.path.basename(f).replace("_cut.png", "_icon.png")), optimize=True)
CAT = {"HAIR": 0, "DRESS": 1, "SHOES": 2, "WINGS": 3, "ACCESSORY": 4, "HANDHELD": 5, "NECKLACE": 6}
RAR = {"R": 0, "SR": 1, "SSR": 2}; GRIP = {"": 0, "L": 1, "R": 2}
paths = []
for it in m["items"]:
    iid = f"{T}_{it['part']}"
    back = os.path.exists(os.path.join(dst, f"{iid}_back.png"))
    res = ['[ext_resource type="Script" path="res://scripts/resources/clothing_item.gd" id="1_script"]',
           f'[ext_resource type="Texture2D" path="res://assets/clothing/{T}/{iid}_icon.png" id="2_icon"]',
           f'[ext_resource type="Texture2D" path="res://assets/clothing/{T}/{iid}_wear.png" id="3_wear"]']
    if back: res.append(f'[ext_resource type="Texture2D" path="res://assets/clothing/{T}/{iid}_back.png" id="4_back"]')
    body = ['script = ExtResource("1_script")', f'id = "{iid}"', f'item_name = "{it["name"]}"', f'category = {CAT[it["cat"]]}',
            f'rarity = {RAR[it["rarity"]]}', f'grip_side = {GRIP[it.get("grip", "")]}',
            'theme_tags = PackedStringArray(%s)' % ", ".join(f'"{t}"' for t in it["tags"])]
    if it["cat"] == "SHOES": body.append("body_mask_from_y = %.1f" % it.get("mask", 1790))
    body += ['icon_texture = ExtResource("2_icon")', 'wear_texture = ExtResource("3_wear")']
    if back: body.append('back_texture = ExtResource("4_back")')
    p = f"resources/items/{iid}.tres"
    open(os.path.join(G, p), "w", encoding="utf-8").write(
        f'[gd_resource type="Resource" script_class="ClothingItem" load_steps={len(res)+1} format=3]\n\n' + "\n".join(res) + "\n\n[resource]\n" + "\n".join(body) + "\n")
    paths.append(p)
ext = ['[ext_resource type="Script" path="res://scripts/resources/blind_box_pool.gd" id="1_pool"]']; refs = []
for i, p in enumerate(paths, 2):
    ext.append(f'[ext_resource type="Resource" path="res://{p}" id="{i}_item"]'); refs.append(f'ExtResource("{i}_item")')
r, g, b = m["pool_color"]
open(os.path.join(G, f"resources/pools/pool_{T}.tres"), "w", encoding="utf-8").write(
    f'[gd_resource type="Resource" script_class="BlindBoxPool" load_steps={len(ext)+1} format=3]\n\n' + "\n".join(ext) +
    f'\n\n[resource]\nscript = ExtResource("1_pool")\npool_id = "pool_{T}"\npool_name = "{m["pool_name"]}"\npull_cost = 100\n'
    f'accent_color = Color({r}, {g}, {b}, 1)\nitems = Array[Resource]([{", ".join(refs)}])\nweight_r = 52.0\nweight_sr = 32.0\nweight_ssr = 16.0\n')
p = os.path.join(G, "scripts/autoload/item_database.gd"); s = open(p, encoding="utf-8").read()
if f"{T}_hair.tres" not in s:
    add = f'\t# {m["pool_name"].replace("盲盒", "")}系列 (10件)\n' + "".join(f'\t"res://{x}",\n' for x in paths)
    s = s.replace('\t# 百搭甜美配件 (3件)\n', add + '\t# 百搭甜美配件 (3件)\n', 1)
    s = s.replace('\t"res://resources/pools/pool_sunflower.tres",\n', f'\t"res://resources/pools/pool_sunflower.tres",\n\t"res://resources/pools/pool_{T}.tres",\n', 1) \
        if f"pool_{T}.tres" not in s else s
    q = m["quest"]
    s = s.replace('\t\tPhotoQuest.new("q_fantasy",', f'\t\tPhotoQuest.new("q_{T}", "{q["title"]}", "{q["tag"]}", {q["count"]}, {q["reward"]}),\n\t\tPhotoQuest.new("q_fantasy",', 1)
    open(p, "w", encoding="utf-8").write(s)
p = os.path.join(G, "scripts/resources/photo_quest.gd"); s = open(p, encoding="utf-8").read()
tag, tname = m["tag"]
if f'"{tag}":' not in s:
    s = s.replace('\t"sunflower": "向日葵",', f'\t"sunflower": "向日葵",\n\t"{tag}": "{tname}",', 1)
    open(p, "w", encoding="utf-8").write(s)
print("added", T, len(paths), "items")
