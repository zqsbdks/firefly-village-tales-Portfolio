# -*- coding: utf-8 -*-
"""虫箱正式图（2026-11-12，art_work/insect_boxes_20261112/raw/ 的 ib_04、ib_05，主管看过合格）处理进游戏：
- ib_05_<种类>_inside.png（1536×1024）裁中间 16:9 → assets/minigames/insect_box/inside_<种类>.png（三档共用，游戏里按档再裁中间）；
  旧虫箱没有单独的内部图，先用沙土箱的。
- ib_04_<种类>_tiers.png（三档并排、品红底）按连通块从左到右切小、中、大三件，去品红底：
  地图图按占地每格 64 源像素缩（小 64、中 128、大 192 宽，底边对齐）→ assets/items/insect_boxes/insect_box_<种类>_<s|m|l>_map.png；
  背包图标 128×128（主体 112）→ ..._icon.png；切下的原件留在 art_work/insect_boxes_20261112/cut/。
能反复跑：没变的文件不重写（免得 Godot 重新导入）。
用法：uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/insect_boxes/make_box_art.py
"""
import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "art_work/insect_boxes_20261112/raw"
CUT = ROOT / "art_work/insect_boxes_20261112/cut"
OUT_INSIDE = ROOT / "assets/minigames/insect_box"
OUT_ITEMS = ROOT / "assets/items/insect_boxes"
sys.path.insert(0, str(ROOT / "art_work/battle_art_20261110"))
import process as P  # noqa: E402  品红去底
sys.path.insert(0, str(ROOT / "art_work/insect_trial_rigs_20261110"))
import cut as C  # noqa: E402  整片去紫边（纱网、竹篾缝里透出的一点粉；8 种箱子本身都没有紫色）

KINDS = ["sand", "kuchiki", "leaf", "water", "garden", "cave", "bamboo", "amber"]
TIERS = [("s", 1), ("m", 2), ("l", 3)]
NAMES = {"sand": "沙土箱", "kuchiki": "朽木箱", "leaf": "枝叶笼", "water": "水箱", "garden": "花园箱", "cave": "岩洞箱", "bamboo": "竹笼", "amber": "琥珀箱"}  # 同 runtime/insect_boxes.gd
TIER_NAMES = {"s": "小", "m": "中", "l": "大"}
INDEX = ROOT / "assets/items/index.json"
CATEGORY = "虫箱"
CAGE_SIZES = ["small", "medium", "large"]  # 同 runtime/insect_boxes.gd 的 CAGES
CAGE_NAMES = {"small": "小捕虫笼", "medium": "中捕虫笼", "large": "大捕虫笼"}
TILE = 64


def write_png(img, path):
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    if not path.exists() or path.read_bytes() != buf.getvalue():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(buf.getvalue())
        return True
    return False


def inside(kind):
    src = RAW / ("ib_05_%s_inside.png" % kind)
    im = Image.open(src).convert("RGB")
    w, h = im.size
    ch = round(w * 9 / 16)
    top = (h - ch) // 2
    return im.crop((0, top, w, top + ch))


def tiers(kind):
    src = RAW / ("ib_04_%s_tiers_v2.png" % kind)  # 叶网箱、竹笼重画版（纱网、竹缝透粉，redo_ib04_v2.json），有就用
    if not src.exists():
        src = RAW / ("ib_04_%s_tiers.png" % kind)
    rgba = P.key_magenta(P.load(str(src)))
    mask = rgba[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=4))
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    big = [k + 1 for k in range(n) if sizes[k] > sizes.max() * 0.08]
    big.sort(key=lambda k: np.where(lab == k)[1].min())
    if len(big) != 3:
        raise SystemExit("%s 切不出三件（%d）" % (kind, len(big)))
    out = []
    for k in big:
        keep = (lab == k) & mask
        ys, xs = np.where(keep)
        piece = rgba.copy()
        piece[~keep, 3] = 0
        piece = C.despill_all(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
        out.append(Image.fromarray(np.clip(piece, 0, 255).astype(np.uint8), "RGBA"))
    return out


def pieces(name, want):
    """品红底的一张图按连通块切开，去底、去紫边，按行（上下）再按列（左右）排好。"""
    rgba = P.key_magenta(P.load(str(RAW / name)))
    mask = rgba[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=4))
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    big = [k + 1 for k in range(n) if sizes[k] > sizes.max() * 0.08]
    if len(big) != want:
        raise SystemExit("%s 切不出 %d 件（%d）" % (name, want, len(big)))
    boxes = []
    for k in big:
        ys, xs = np.where(lab == k)
        boxes.append((k, int((ys.min() + ys.max()) / 2 > mask.shape[0] / 2), xs.min()))  # 中心在下半张的算第二行
    boxes.sort(key=lambda b: (b[1], b[2]))
    out = []
    for k, _, _ in boxes:
        keep = (lab == k) & mask
        ys, xs = np.where(keep)
        piece = rgba.copy()
        piece[~keep, 3] = 0
        piece = C.despill_all(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
        out.append(Image.fromarray(np.clip(piece, 0, 255).astype(np.uint8), "RGBA"))
    return out


def fit_icon(img, size=128, room=112):
    k = min(room / img.width, room / img.height)
    small = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(small, ((size - small.width) // 2, (size - small.height) // 2))
    return canvas


def main():
    changed = 0
    for kind in KINDS:
        changed += write_png(inside(kind), OUT_INSIDE / ("inside_%s.png" % kind))
    changed += write_png(inside("sand"), OUT_INSIDE / "inside_old.png")
    for kind in KINDS:
        for (tier, tiles), piece in zip(TIERS, tiers(kind)):
            write_png(piece, CUT / ("insect_box_%s_%s.png" % (kind, tier)))
            w = TILE * tiles
            map_img = piece.resize((w, max(1, round(piece.height * w / piece.width))), Image.LANCZOS)
            changed += write_png(map_img, OUT_ITEMS / ("insect_box_%s_%s_map.png" % (kind, tier)))
            changed += write_png(fit_icon(piece), OUT_ITEMS / ("insect_box_%s_%s_icon.png" % (kind, tier)))
    # 捕虫笼 ib_03（2026-11-12）：上排三档背包图标，下排三档举过头顶用的简化小图（64×64）。
    cages = pieces("ib_03_cages.png", 6)
    for i, size in enumerate(CAGE_SIZES):
        write_png(cages[i], CUT / ("insect_cage_%s.png" % size))
        write_png(cages[3 + i], CUT / ("insect_cage_%s_held.png" % size))
        changed += write_png(fit_icon(cages[i]), OUT_ITEMS / ("insect_cage_%s_icon.png" % size))
        changed += write_png(fit_icon(cages[3 + i], 64, 60), OUT_ITEMS / ("insect_cage_%s_held.png" % size))
    register()
    print("虫箱图：内部 %d 张、外观 %d 种 × 3 档；改了 %d 个文件" % (len(KINDS) + 1, len(KINDS), changed))


def register():
    """背包图标登记进 assets/items/index.json：虫箱物品是旧物品（家园会话登记，名字 = 小沙土箱、旧虫箱……），
    图按物品名找 sheet 以 ii_ 开头、use 为 icon 的条目（runtime/item_catalog.gd 的 legacy_art）。
    地图上的样子家园会话在家具表里直接指 ..._map.png，这里不登记。新条目放回原位，免得整份重排、合并冲突。"""
    index = json.loads(INDEX.read_text(encoding="utf-8"))
    old_at = [i for i, f in enumerate(index["files"]) if f.get("category") == CATEGORY]
    index["files"] = [f for f in index["files"] if f.get("category") != CATEGORY]
    rows = [(TIER_NAMES[t] + NAMES[k], "insect_box_%s_%s" % (k, t)) for k in KINDS for t, _ in TIERS] + [("旧虫箱", "insect_box_sand_s")]
    rows += [(CAGE_NAMES[s], "insect_cage_%s" % s) for s in CAGE_SIZES]
    fresh = [{"category": CATEGORY, "file": "insect_boxes/%s_icon.png" % key, "item": name, "kind": "icon", "n": 1,
              "sheet": "ii_%s.png" % key, "size": [128, 128], "use": "icon"} for name, key in rows]
    fresh.sort(key=lambda f: (f["file"], f["item"]))
    at = old_at[0] if old_at else next((i for i, f in enumerate(index["files"]) if str(f.get("file", "")) > fresh[0]["file"]), len(index["files"]))
    index["files"][at:at] = fresh
    index["files"] = [dict(sorted(f.items())) for f in index["files"]]
    text = json.dumps(index, ensure_ascii=False, indent=1) + "\n"
    if INDEX.read_text(encoding="utf-8") != text:
        INDEX.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
