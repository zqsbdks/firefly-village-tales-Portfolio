# -*- coding: utf-8 -*-
"""图鉴分类索引贴的图标（2026-11-12）：
- art_work/codex_tabs_20261112/raw/ct_01_tabs.png（嫩芽、竹篮、陶罐，品红底）按连通块从左到右切三件，去品红底、去紫边，
  缩成 128×128（主体 112）→ assets/ui/codex_tab_crop.png、codex_tab_forage.png、codex_tab_relic.png；
- 鱼的标签原来用香鱼图鉴图（细长、四周留白多，标签上只剩一条线）：改用体形圆的真鲷图鉴图，裁掉留白再缩 → assets/ui/codex_tab_fish.png。
能反复跑：没变的文件不重写。
用法：uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/codex_tabs/cut_tabs.py
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "art_work/codex_tabs_20261112/raw/ct_01_tabs.png"
OUT = ROOT / "assets/ui"
sys.path.insert(0, str(ROOT / "art_work/battle_art_20261110"))
import process as P  # noqa: E402  品红去底
sys.path.insert(0, str(ROOT / "art_work/insect_trial_rigs_20261110"))
import cut as C  # noqa: E402  去紫边

NAMES = ["crop", "forage", "relic"]


def write_png(img, path):
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    if not path.exists() or path.read_bytes() != buf.getvalue():
        path.write_bytes(buf.getvalue())
        return True
    return False


def fit(img, size=128, room=112):
    k = min(room / img.width, room / img.height)
    small = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(small, ((size - small.width) // 2, (size - small.height) // 2))
    return canvas


def pieces():
    rgba = P.key_magenta(P.load(str(RAW)))
    mask = rgba[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=4))
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    big = [k + 1 for k in range(n) if sizes[k] > sizes.max() * 0.08]
    if len(big) != len(NAMES):
        raise SystemExit("切不出 %d 件（%d）" % (len(NAMES), len(big)))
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
    for name, piece in zip(NAMES, pieces()):
        changed += write_png(fit(piece), OUT / ("codex_tab_%s.png" % name))
    fish = Image.open(ROOT / "assets/items/fish/fish_26_1_codex.png").convert("RGBA")
    changed += write_png(fit(fish.crop(fish.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox())), OUT / "codex_tab_fish.png")
    print("图鉴分类图标：改了 %d 个文件" % changed)


if __name__ == "__main__":
    main()
