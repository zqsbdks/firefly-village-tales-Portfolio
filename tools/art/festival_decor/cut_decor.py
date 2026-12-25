"""节日会场布置切图接入（2026-11-11，批次 art_work/festival_decor_20261111/）。

每张原图（品红底）里的件数和顺序见 art_work/festival_decor_20261111/sheets.json（从左到右、从上到下）。
做的事：去品红底 → 按连通块切出件数个主体（落在大件外框里的块和小块并进那件，碎点丢掉），按行再按列排序、核对件数
→ 空隙里画暗、画淡了的品红再去一遍（本身有紫色的件除外），清边（边上混了品红的像素换成里面的颜色）
→ 每件缩到“占地宽 × 64”源像素宽（高按比例，超过“画面高度 + 1 格”再缩）→ 存 assets/minigames/festival/decor/<图种>.png
→ 写登记 config/festival_decor_art.json（{"art": {图种: 图路径}}）。游戏（runtime/festival_decor.gd）按登记找图，有图才在会场画、才挡路。
件数对不上的原图不处理，列出来等重画；没到的原图跳过，登记里保留以前切好的。

用法（要 PIL、numpy、scipy）：
  uv run --offline --with pillow --with numpy --with scipy python tools/art/festival_decor/cut_decor.py [--raw 目录] [--check]
存完新图要补一次导入：Godot_console --headless --path . --import（别处生成的 .import、.uid 不是自己的就删掉）。
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BATCH = os.path.join(ROOT, "art_work", "festival_decor_20261111")
OUT_DIR = os.path.join(ROOT, "assets", "minigames", "festival", "decor")
REGISTRY = os.path.join(ROOT, "config", "festival_decor_art.json")
KINDS = os.path.join(ROOT, "config", "festival_decor.json")
MIN_FRAGMENT = 40  # 比这少的连通块（像素）当碎点丢掉
# 封闭空隙（环里、轮辐间、网眼）的底被画成淡品红的件；这几件本身没有粉紫色，按色相再去一遍（key_pale）
PALE_KINDS = {"backstage_props", "circus_wagon", "ball_catch_stall", "rod_rental", "release_buckets"}
# 本身画了紫色的件（紫布、紫灯笼、茄子、葡萄、粉紫花笺、紫盖果酱）：不做“深品红”那一遍（key_deep），免得把画吃掉
KEEP_PURPLE = {"parade_stage", "stall_night_b", "mask_table", "riddle_table", "harvest_stall_a", "platter_table", "wish_card_stall", "products_tent"}


def key_magenta(im):
    """去品红底（同 tools/art/festival_booths/cut_booths.py）：纯品红变透明，边上混了品红的按含量估透明度再减掉品红。"""
    a = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    dist = np.sqrt((r - 1.0) ** 2 + g ** 2 + (b - 1.0) ** 2)
    alpha = np.clip((dist - 0.18) / 0.4, 0.0, 1.0)
    safe = np.maximum(alpha, 1e-3)
    out = np.zeros(a.shape[:2] + (4,), dtype=np.float32)
    out[..., 0] = np.clip((r - (1.0 - alpha)) / safe, 0.0, 1.0)
    out[..., 1] = np.clip(g / safe, 0.0, 1.0)
    out[..., 2] = np.clip((b - (1.0 - alpha)) / safe, 0.0, 1.0)
    out[..., 3] = alpha
    out[alpha <= 0.0] = 0.0
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def _box_gap(a, b):
    """两个框之间的空隙（像素，重叠为 0）。"""
    dy = max(0, max(a[0].start, b[0].start) - min(a[0].stop, b[0].stop))
    dx = max(0, max(a[1].start, b[1].start) - min(a[1].stop, b[1].stop))
    return (dx * dx + dy * dy) ** 0.5


def split_pieces(im, count):
    """按连通块切成 count 件：最大的 count 块当主体，别的小块（挂出去的灯笼、小旗、绳子）并进离它最近的主体，碎点丢掉。
    排序：按主体中心的高低分行（中心高差小于主体平均高度一半的算同一行），行内从左到右。切不出 count 个主体返回 []。"""
    arr = np.asarray(im)
    alpha = arr[..., 3] > 25
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    if n < count:
        return []
    boxes = ndimage.find_objects(labels)
    areas = ndimage.sum(alpha, labels, range(1, n + 1))
    seeds = []
    for i in np.argsort(areas)[::-1]:
        cy = (boxes[i][0].start + boxes[i][0].stop) / 2.0
        cx = (boxes[i][1].start + boxes[i][1].stop) / 2.0
        if any(boxes[s][0].start <= cy < boxes[s][0].stop and boxes[s][1].start <= cx < boxes[s][1].stop for s in seeds):
            continue  # 中心落在更大一件的外框里（棚下的桌凳）：是那件的一部分，不另算一件
        seeds.append(i)
        if len(seeds) == count:
            break
    if len(seeds) < count:
        return []
    owner = {}
    for i in range(n):
        if i in seeds:
            owner[i] = i
        elif areas[i] >= MIN_FRAGMENT:
            owner[i] = min(seeds, key=lambda s: _box_gap(boxes[i], boxes[s]))
    centers = {s: ((boxes[s][0].start + boxes[s][0].stop) / 2.0, (boxes[s][1].start + boxes[s][1].stop) / 2.0) for s in seeds}
    mean_h = sum(boxes[s][0].stop - boxes[s][0].start for s in seeds) / float(count)
    rows = []
    for s in sorted(seeds, key=lambda s: centers[s][0]):
        if rows and abs(centers[s][0] - centers[rows[-1][0]][0]) < mean_h / 2.0:
            rows[-1].append(s)
        else:
            rows.append([s])
    ordered = [s for row in rows for s in sorted(row, key=lambda s: centers[s][1])]
    out = []
    for s in ordered:
        mask = np.zeros(alpha.shape, dtype=bool)
        for i, o in owner.items():
            if o == s:
                mask |= labels == (i + 1)
        ys, xs = np.nonzero(mask)
        piece = arr.copy()
        piece[~mask] = 0
        out.append(Image.fromarray(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA"))
    return out


def key_pale(piece):
    """封闭空隙里的底被画成淡品红（不是纯品红）时按色相再去一遍。只给 PALE_KINDS 里本身没有粉紫色的件用。"""
    a = np.asarray(piece).astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    pale = (a[..., 3] > 0.0) & (np.minimum(r, b) - g > 0.08) & (r > 0.5) & (b > 0.45)
    out = np.asarray(piece).copy()
    out[pale] = 0
    return Image.fromarray(out, "RGBA")


def key_deep(piece):
    """檐下、帘子边的空隙里底被画暗了的深品红：红蓝接近、都比绿高出一截的去掉。KEEP_PURPLE 里的件不做。"""
    a = np.asarray(piece).astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    deep = (a[..., 3] > 0.0) & (np.minimum(r, b) - g > 0.2) & (np.abs(r - b) < 0.25)
    out = np.asarray(piece).copy()
    out[deep] = 0
    return Image.fromarray(out, "RGBA")


def clean_edges(piece):
    """边上一圈（原图 2 像素）混了品红或半透明的像素：颜色换成往里最近的干净像素的颜色，透明度按品红含量减。"""
    a = np.asarray(piece).astype(np.float32) / 255.0
    al = a[..., 3]
    inside = al > 0.02
    band = inside & ~ndimage.binary_erosion(inside, structure=np.ones((3, 3)), iterations=2)
    spill = np.clip(np.minimum(a[..., 0], a[..., 2]) - a[..., 1], 0.0, 1.0)
    dirty = band & ((spill > 0.15) | (al < 0.98))
    clean = inside & ~dirty
    if not clean.any() or not dirty.any():
        return piece
    near = ndimage.distance_transform_edt(~clean, return_distances=False, return_indices=True)
    out = a.copy()
    out[..., :3][dirty] = a[near[0][dirty], near[1][dirty], :3]
    out[..., 3][dirty] = al[dirty] * (1.0 - spill[dirty])
    out[~inside] = 0.0
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def fit(piece, kind):
    """缩到占地宽 × 64 源像素宽；高超过“画面高度 + 1 格”（一格宽的件是“画面高度”）再按高缩（美术标准 §4.1：每格 64 源像素）。"""
    w, _d = kind["size"]
    width = int(w * 64)
    height = max(1, int(round(piece.height * width / float(piece.width))))
    slack = 0.0 if w <= 1 else 1.0  # 一格宽的细高件（小旗、桩）不留余量，不然按宽放大会比画面高度高出一倍
    limit = int(round((float(kind["tall"]) + slack) * 64))
    if height > limit:
        width = max(1, int(round(width * limit / float(height))))
        height = limit
    return piece.resize((width, height), Image.LANCZOS)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    raw = os.path.join(BATCH, "raw")
    if "--raw" in sys.argv:
        raw = sys.argv[sys.argv.index("--raw") + 1]
    check = "--check" in sys.argv
    sheets = json.load(open(os.path.join(BATCH, "sheets.json"), encoding="utf-8"))
    kinds = json.load(open(KINDS, encoding="utf-8"))["kinds"]
    registry = json.load(open(REGISTRY, encoding="utf-8")) if os.path.exists(REGISTRY) else {"art": {}}
    art = registry.setdefault("art", {})
    bad, done, absent = [], [], []
    for file, items in sheets.items():
        path = os.path.join(raw, file)
        if not os.path.exists(path):
            absent.append(file)
            continue
        pieces = split_pieces(key_magenta(Image.open(path)), len(items))
        if len(pieces) != len(items):
            bad.append("%s：要 %d 件，切出 %d 件" % (file, len(items), len(pieces)))
            continue
        for item, piece in zip(items, pieces):
            kid = item["name"]
            if kid not in KEEP_PURPLE:
                piece = key_deep(piece)
            if kid in PALE_KINDS:
                piece = key_pale(piece)
            out = fit(clean_edges(piece), kinds[kid])
            done.append("%s %dx%d" % (kid, out.width, out.height))
            if check:
                continue
            os.makedirs(OUT_DIR, exist_ok=True)
            out.save(os.path.join(OUT_DIR, kid + ".png"))
            art[kid] = "res://assets/minigames/festival/decor/%s.png" % kid
    print("切好 %d 件；没到的原图 %d 张；件数对不上 %d 张" % (len(done), len(absent), len(bad)))
    for line in bad:
        print("  重画：" + line)
    if check:
        for line in done:
            print("  " + line)
    if not check and done:
        registry["status"] = "节日会场布置的图（tools/art/festival_decor/cut_decor.py 写，别手改）"
        registry["art"] = dict(sorted(art.items()))
        with open(REGISTRY, "w", encoding="utf-8", newline="\n") as f:
            json.dump(registry, f, ensure_ascii=False, indent=1)
            f.write("\n")
        print("登记写到 config/festival_decor_art.json（%d 种）；记得补一次 --import" % len(registry["art"]))


if __name__ == "__main__":
    main()
