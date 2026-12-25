"""把一串“图 + 格子范围”从整图渲染里裁出来（四周各多 6 格），框上红框、写上编号，拼成一张给人看（2026-11-15 全面检查·地图）。
用法：uv run --offline --with pillow python tools/qa/map_audit/crop_sheet.py <清单.json> <输出.jpg> [渲染目录] [季=spring] [挡路=1]
清单每项 [编号, 图, "x0,y0～x1,y1"]。挡路=1 时把挡路格涂成半透明红（看挡路和画面对不对得上）。
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

try:
    FONT = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 12)
except OSError:
    FONT = None

items = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
out = Path(sys.argv[2])
src = Path(sys.argv[3] if len(sys.argv) > 3 else ".test_runs/qa_maps/render")
season = sys.argv[4] if len(sys.argv) > 4 else "spring"
show_block = (sys.argv[5] if len(sys.argv) > 5 else "1") == "1"
PAD, TILE, COLS = 6, 220, 5
tiles = []
for label, m, rng in items:
    a, b = rng.split("～")
    x0, y0 = map(int, a.split(","))
    x1, y1 = map(int, b.split(","))
    im = Image.open(src / m / f"full_{season}.png").convert("RGBA")
    if show_block:
        cells = json.loads((src / m / "cells.json").read_text(encoding="utf-8"))
        W, H = cells["size"]
        ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(ov)
        for y in range(max(0, y0 - PAD), min(H, y1 + PAD + 1)):
            for x in range(max(0, x0 - PAD), min(W, x1 + PAD + 1)):
                if cells["cells"][y * W + x]["b"]:
                    d.rectangle([x * 16, y * 16, x * 16 + 15, y * 16 + 15], fill=(255, 0, 0, 70))
        im = Image.alpha_composite(im, ov)
    box = ((x0 - PAD) * 16, (y0 - PAD) * 16, (x1 + PAD + 1) * 16, (y1 + PAD + 1) * 16)
    c = im.crop(box)
    d = ImageDraw.Draw(c)
    d.rectangle([PAD * 16 - 2, PAD * 16 - 2, (x1 - x0 + PAD + 1) * 16 + 1, (y1 - y0 + PAD + 1) * 16 + 1], outline=(255, 255, 0, 255), width=2)
    c.thumbnail((TILE, TILE))
    t = Image.new("RGB", (TILE, TILE + 16), (30, 30, 30))
    t.paste(c, (0, 16))
    ImageDraw.Draw(t).text((3, 2), f"{label} {m} {rng}", fill=(255, 255, 255), font=FONT)
    tiles.append(t)
rows = (len(tiles) + COLS - 1) // COLS
sheet = Image.new("RGB", (COLS * TILE, rows * (TILE + 16)), (0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % COLS) * TILE, (i // COLS) * (TILE + 16)))
out.parent.mkdir(parents=True, exist_ok=True)
sheet.save(out, quality=85)
print(out, len(tiles))
