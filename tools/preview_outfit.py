"""依遊戲圖層順序把一套衣服疊在素體上預覽。用法：preview_outfit.py <素體資料夾> <服裝資料夾> <前綴> <輸出> [要穿的部位,逗號分隔]"""
import sys, os
from PIL import Image
body_dir, item_dir, prefix, out = sys.argv[1:5]
parts = sys.argv[5].split(",") if len(sys.argv) > 5 else None
Z = [("wings_wear", 10), ("bow_wear", 10), ("headband_back", 18), ("crown_back", 18), ("hair_back", 20), ("necklace_back", 25),
     ("dress_back", 26), ("BODY", 30), ("shoes_wear", 40), ("dress_wear", 50), ("necklace_wear", 56), ("bag_back", 58),
     ("ARMS", 60), ("bag_wear", 62), ("wand_wear", 62), ("GRIP", 64), ("hair_wear", 80), ("headband_wear", 86), ("crown_wear", 86)]
canvas = Image.new("RGBA", (1440, 2160), (250, 244, 250, 255))
for key, z in sorted(Z, key=lambda t: t[1]):
    if key == "BODY": p = os.path.join(body_dir, "base_body.png")
    elif key == "ARMS": p = os.path.join(body_dir, "arms_foreground.png")
    elif key == "GRIP":
        for g in (["hand_grip_left.png"] if not parts or "bag" in parts else []) + (["hand_grip_right.png"] if not parts or "wand" in parts else []):
            canvas.alpha_composite(Image.open(os.path.join(body_dir, g)).convert("RGBA"))
        continue
    else:
        part = key.split("_")[0]
        if parts and part not in parts: continue
        p = os.path.join(item_dir, f"{prefix}_{key}.png")
    if os.path.exists(p):
        canvas.alpha_composite(Image.open(p).convert("RGBA"))
canvas.convert("RGB").save(out, quality=90)
