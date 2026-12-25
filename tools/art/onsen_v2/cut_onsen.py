"""云隐温泉重做切图（2026-11-12，批次 art_work/onsen_v2_20261112/）。

品红底的原图按 sheets.json 的件数切开（去品红、连通块、按行再按列排序，做法同 tools/art/festival_decor/cut_decor.py），
每件缩到“占地宽 × 64”源像素宽，存 assets/map_world/spring/onsen/<名字>.png；
地面纹理、水面是整张无缝图，直接缩到 512×512 存同一目录。件数对不上的原图列出来、不存。

用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/onsen_v2/cut_onsen.py
存完要补一次导入：Godot_console --headless --path . --import
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(ROOT, "tools", "art", "festival_decor"))
from cut_decor import clean_edges, key_magenta, split_pieces  # noqa: E402

BATCH = os.path.join(ROOT, "art_work", "onsen_v2_20261112")
OUT = os.path.join(ROOT, "assets", "map_world", "spring", "onsen")
TEXTURES = {"on_ground_gravel.png", "on_ground_sulfur.png", "on_water_milky.png", "on_water_blue.png", "on_water_green.png", "on_water_ochre.png"}


def main():
    os.makedirs(OUT, exist_ok=True)
    sheets = json.load(open(os.path.join(BATCH, "sheets.json"), encoding="utf-8"))
    bad = []
    for file, items in sheets.items():
        path = os.path.join(BATCH, "raw", file)
        if not os.path.exists(path):
            bad.append(f"{file} 没有原图")
            continue
        im = Image.open(path).convert("RGBA")
        if file in TEXTURES:
            im.convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, items[0]["name"] + ".png"))
            continue
        pieces = split_pieces(key_magenta(im), len(items))
        if pieces is None or len(pieces) != len(items):
            bad.append(f"{file} 件数对不上（要 {len(items)}，切出 {0 if pieces is None else len(pieces)}）")
            continue
        for it, piece in zip(items, pieces):
            piece = clean_edges(piece)
            w = max(8, int(round(it["size"][0] * 64)))
            h = max(8, int(round(piece.size[1] * w / piece.size[0])))
            piece.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, it["name"] + ".png"))
    print("坏的：", bad if bad else "没有")


if __name__ == "__main__":
    main()
