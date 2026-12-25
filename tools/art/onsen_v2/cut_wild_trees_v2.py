"""能砍的柿树、白桦、桤木切图（2026-11-12，批次 art_work/wild_trees_v2_20261112/）。

每张原图一排四棵（春、夏、秋、冬），去品红、按连通块切成 4 件（同 tools/art/festival_decor/cut_decor.py），
四季用同一个缩放（按四棵里最高的缩到 HEIGHT），放进同样大小的画布、树干根部（底边正中）对齐，
存 assets/map_world/<季节>/wildtree_<树种>.png，盖掉占位图。
用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/onsen_v2/cut_wild_trees_v2.py
"""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(ROOT, "tools", "art", "festival_decor"))
from cut_decor import clean_edges, key_magenta, split_pieces  # noqa: E402

RAW = os.path.join(ROOT, "art_work", "wild_trees_v2_20261112", "raw")
OUT = os.path.join(ROOT, "assets", "map_world", "%s", "wildtree_%s.png")
SEASONS = ["spring", "summer", "autumn", "winter"]
SHEETS = {"wt_kaki.png": "persimmon", "wt_birch.png": "birch", "wt_alder.png": "alder"}
HEIGHT = 200  # 和现有阔叶野树（栗、枫、榉 187～190 高）差不多，白桦、桤木本来细高


def main():
    for file, key in SHEETS.items():
        im = Image.open(os.path.join(RAW, file)).convert("RGBA")
        pieces = split_pieces(key_magenta(im), 4)
        if len(pieces) != 4:
            print("件数不对", file, len(pieces))
            continue
        pieces = [clean_edges(p) for p in pieces]
        pieces = [p.crop(p.getbbox()) for p in pieces]
        k = HEIGHT / max(p.size[1] for p in pieces)
        pieces = [p.resize((max(1, round(p.size[0] * k)), max(1, round(p.size[1] * k))), Image.LANCZOS) for p in pieces]
        W = max(p.size[0] for p in pieces) + 4
        H = max(p.size[1] for p in pieces)
        for season, p in zip(SEASONS, pieces):
            canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            canvas.alpha_composite(p, ((W - p.size[0]) // 2, H - p.size[1]))
            canvas.save(OUT % (season, key))
        print("ok", key, (W, H))


if __name__ == "__main__":
    main()
