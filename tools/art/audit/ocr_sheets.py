# -*- coding: utf-8 -*-
"""找带字的图·第一步（2026-11-11，美术会话）：把 assets/ 下全部 PNG 拼成给文字识别用的大拼图。
小图放大（最多 4 倍）贴进 512×512 的格子、浅灰底，一张拼图 10×6 格；任一边超过 700 像素的大图（背景、房子、开场画）单独存一张（最长边缩到 2400 以内）。
输出 <目录>/sheet_XXXX.png、big_XXXX.png 和 index.json（每张拼图里第几格是哪个文件）。第二步 ocr_run.ps1 用系统自带的文字识别逐张认，第三步 ocr_hits.py 汇总。
用法：uv run --offline --with pillow python -X utf8 tools/art/audit/ocr_sheets.py <输出目录>"""
import json, os, sys
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = sys.argv[1]
TILE, COLS, ROWS = 512, 10, 6
BG = (232, 232, 232)

os.makedirs(OUT, exist_ok=True)
files = []
for d, _, fs in os.walk(os.path.join(ROOT, "assets")):
    for f in sorted(fs):
        if f.lower().endswith(".png"):
            files.append(os.path.relpath(os.path.join(d, f), ROOT).replace("\\", "/"))
files.sort()
index = {"sheets": [], "big": []}
small = []
for rel in files:
    with Image.open(os.path.join(ROOT, rel)) as im:
        w, h = im.size
    (index["big"] if max(w, h) > 700 else small).append(rel)
bigs = index["big"]
index["big"] = []
for i, rel in enumerate(bigs):
    im = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
    bg = Image.new("RGBA", im.size, BG + (255,))
    bg.alpha_composite(im)
    bg = bg.convert("RGB")
    if max(bg.size) > 2400:
        bg.thumbnail((2400, 2400), Image.LANCZOS)
    name = "big_%04d.png" % i
    bg.save(os.path.join(OUT, name))
    index["big"].append({"sheet": name, "file": rel})
per = COLS * ROWS
for s in range(0, len(small), per):
    part = small[s:s + per]
    sheet = Image.new("RGB", (TILE * COLS, TILE * ROWS), BG)
    for i, rel in enumerate(part):
        im = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
        k = min(4.0, (TILE - 16) / im.width, (TILE - 16) / im.height)
        im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS if k < 1 else Image.BICUBIC)
        tile = Image.new("RGBA", (TILE, TILE), BG + (255,))
        tile.alpha_composite(im, ((TILE - im.width) // 2, (TILE - im.height) // 2))
        sheet.paste(tile.convert("RGB"), ((i % COLS) * TILE, (i // COLS) * TILE))
    name = "sheet_%04d.png" % (s // per)
    sheet.save(os.path.join(OUT, name))
    index["sheets"].append({"sheet": name, "files": part})
with open(os.path.join(OUT, "index.json"), "w", encoding="utf8") as fp:
    json.dump(index, fp, ensure_ascii=False)
print("小图", len(small), "张 →", len(index["sheets"]), "张拼图；大图", len(index["big"]), "张")
