"""家具开关验收对照表（2026-11-16）：batch.json 每件一格，左原图、右新图，放大 2 倍，深底。
用法：uv run --offline --with pillow python tools/art/furniture_switch/pair_sheet.py <输出 png>
"""
import json, os, sys
from PIL import Image

batch = json.load(open("tools/art/furniture_switch/batch.json", encoding="utf-8"))["items"]
extra = [("assets/items/furniture/furn_07_2_map.png", "off"), ("assets/items/furniture/furn_05_5_map.png", "off"), ("assets/items/furniture/furn_04_3_map.png", "off"),
         ("assets/items/placed/equip_04_1_map.png", "off"), ("assets/items/placed/equip_04_2_map.png", "off")]
pairs = [(it["map"], it["state"]) for it in batch] + extra
cw, ch, cols = 380, 360, 6
rows = (len(pairs) + cols - 1) // cols
sheet = Image.new("RGBA", (cw * cols, ch * rows), (40, 42, 56, 255))
for i, (m, st) in enumerate(pairs):
    b, e = os.path.splitext(m)
    a, n = Image.open(m).convert("RGBA"), Image.open(b + "_" + st + e).convert("RGBA")
    k = min(2.0, 170 / max(a.width, 1), 340 / max(a.height, 1))
    a = a.resize((max(1, int(a.width * k)), max(1, int(a.height * k))), Image.NEAREST)
    n = n.resize((max(1, int(n.width * k)), max(1, int(n.height * k))), Image.NEAREST)
    x, y = (i % cols) * cw, (i // cols) * ch
    sheet.alpha_composite(a, (x + 95 - a.width // 2, y + ch - 10 - a.height))
    sheet.alpha_composite(n, (x + 285 - n.width // 2, y + ch - 10 - n.height))
sheet.save(sys.argv[1])
print(len(pairs))
