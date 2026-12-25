# -*- coding: utf-8 -*-
"""博物馆室内家具图（2026-11-13，art_work/museum_20261113/raw/ 的 mu_02～mu_04，主管看过合格）切图：
品红底按连通块从左到右切开、去底去紫边，原大的切件留 art_work/museum_20261113/cut/；
游戏用的缩到每格 64 源像素宽（展柜都是 1 格宽，服务台 3 格、隔离栏 2 格、长凳 2 格、指示牌 1 格）→ assets/map_interior/museum/<编号>.png。
竹编陈列台上原画了几片叶子，当垫子留着（展品画在上面）。外观图 mu_01 交地图会话处理，这里不切。
能反复跑：没变的文件不重写。
用法：uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/museum/cut_museum_art.py
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "art_work/museum_20261113/raw"
CUT = ROOT / "art_work/museum_20261113/cut"
OUT = ROOT / "assets/map_interior/museum"
sys.path.insert(0, str(ROOT / "art_work/battle_art_20261110"))
import process as P  # noqa: E402  品红去底
sys.path.insert(0, str(ROOT / "art_work/insect_trial_rigs_20261110"))
import cut as C  # noqa: E402  去紫边

SHEETS = {
    "mu_02_cases_a.png": [("museum_case_tank", 1), ("museum_case_specimen", 1), ("museum_case_shelf", 1), ("museum_case_bamboo", 1)],
    "mu_03_cases_b.png": [("museum_case_glass", 1), ("museum_case_plinth", 1), ("museum_case_table", 1)],
    "mu_04_desk.png": [("museum_desk", 3), ("museum_rope", 2), ("museum_bench", 2), ("museum_signstand", 1)],
}
TILE = 64


def write_png(img, path):
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    if not path.exists() or path.read_bytes() != buf.getvalue():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(buf.getvalue())
        return True
    return False


def pieces(name, want):
    rgba = P.key_magenta(P.load(str(RAW / name)))
    mask = rgba[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=6))
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    big = [k + 1 for k in range(n) if sizes[k] > sizes.max() * 0.05]
    if len(big) != want:
        raise SystemExit("%s 切不出 %d 件（%d）" % (name, want, len(big)))
    big.sort(key=lambda k: np.where(lab == k)[1].min())
    out = []
    for k in big:
        keep = (lab == k) & mask
        ys, xs = np.where(keep)
        piece = rgba.copy()
        piece[~keep, 3] = 0
        piece = C.despill_all(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
        out.append(Image.fromarray(np.clip(piece, 0, 255).astype(np.uint8), "RGBA"))
    return out


def main():
    changed = 0
    for sheet, names in SHEETS.items():
        for (key, tiles), piece in zip(names, pieces(sheet, len(names))):
            write_png(piece, CUT / ("%s.png" % key))
            w = TILE * tiles
            small = piece.resize((w, max(1, round(piece.height * w / piece.width))), Image.LANCZOS)
            changed += write_png(small, OUT / ("%s.png" % key))
    print("博物馆家具：改了 %d 个文件" % changed)


if __name__ == "__main__":
    main()
