"""重新產生遊戲用的 emoji 子集字型（在程式裡加了新 emoji 後執行）。

1. 下載 Noto Color Emoji：https://github.com/googlefonts/noto-emoji/raw/main/fonts/NotoColorEmoji.ttf
2. pip install fonttools
3. 在專案資料夾執行：python tools/make_emoji_subset.py 下載的/NotoColorEmoji.ttf
"""
import glob, subprocess, sys

src = sys.argv[1]
chars = set()
for f in glob.glob("scripts/**/*.gd", recursive=True):
    for ch in open(f, encoding="utf-8").read():
        cp = ord(ch)
        if cp >= 0x2000 and not (0x3000 <= cp <= 0x9FFF or 0xFF00 <= cp <= 0xFFEF or 0xF900 <= cp <= 0xFAFF or 0x2000 <= cp <= 0x206F):
            chars.add(ch)
unicodes = ",".join("U+%04X" % ord(c) for c in sorted(chars)) + ",U+FE0F,U+200D"
subprocess.run([sys.executable, "-m", "fontTools.subset", src, "--unicodes=" + unicodes,
                "--output-file=assets/ui/NotoColorEmoji-subset.ttf"], check=True)
print("已更新 assets/ui/NotoColorEmoji-subset.ttf，包含", len(chars), "個符號")
