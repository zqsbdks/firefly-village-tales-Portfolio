"""节日年度小节目展台切图接入（2026-11-10，批次 art_work/festival_booths_20261110/）。

每张原图（品红底，横版）从左到右 4 件：展台、图样卡一、二、三（art_work/festival_booths_20261110/sheets.json）。
做的事：去品红底 → 按连通块切 4 件、核对件数 → 展台缩到宽 128 源像素（占地 2 格；高按比例、不超过 176），
图样卡放进 96×128 的格子居中 → 存进 assets/minigames/festival/annual/ → 写登记 config/festival_booths.json。
件数对不上的原图不处理，列出来等重画；没到的原图跳过。游戏按登记找图，没登记的照旧只有文字。

用法（要 PIL、numpy、scipy）：
  uv run --offline --with pillow --with numpy --with scipy python tools/art/festival_booths/cut_booths.py [--raw 目录] [--check]
存完新图要补一次导入：Godot_console --headless --path . --import（别处生成的 .import、.uid 不是自己的就删掉）。
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BATCH = os.path.join(ROOT, "art_work", "festival_booths_20261110")
OUT_DIR = os.path.join(ROOT, "assets", "minigames", "festival", "annual")
REGISTRY = os.path.join(ROOT, "config", "festival_booths.json")
BOOTH_WIDTH = 128
BOOTH_MAX_HEIGHT = 176
CARD = (96, 128)
MIN_FRAGMENT = 40  # 比这少的连通块（像素）当碎点丢掉


def key_magenta(im):
    """去品红底（算法同 tools/art/minigames/slice_rows.gd 的 _key）：纯品红变透明，边上混了品红的按含量估透明度再减掉品红。"""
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


def split_pieces(im, count):
    """按连通块切成 count 件（从左到右）。最大的 count 块当主体（展台、三张卡），其余小块（挂出去的灯笼、小旗）
    并进横向最近的主体，几个像素的碎点丢掉；每件只留自己的像素，两件列上重叠也不会切进邻居。
    2026-11-11 原来按空列切，展台和第一张卡只隔五六个像素或列上重叠时切不开，改成这样。
    三张卡宽度差太多（主体认错，比如两件粘在一起）返回 []。"""
    arr = np.asarray(im)
    alpha = arr[..., 3] > 25
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    if n < count:
        return []
    boxes = ndimage.find_objects(labels)
    areas = ndimage.sum(alpha, labels, range(1, n + 1))
    order = list(np.argsort(areas)[::-1])
    seeds = sorted(order[:count], key=lambda i: boxes[i][1].start)
    owner = {i + 1: i + 1 for i in seeds}
    for i in order[count:]:
        if areas[i] < MIN_FRAGMENT:
            continue
        cx = (boxes[i][1].start + boxes[i][1].stop) / 2
        near = min(seeds, key=lambda s: 0 if boxes[s][1].start <= cx < boxes[s][1].stop
                   else min(abs(cx - boxes[s][1].start), abs(cx - boxes[s][1].stop)))
        owner[i + 1] = near + 1
    widths = [boxes[s][1].stop - boxes[s][1].start for s in seeds[1:]]
    if max(widths) > min(widths) * 1.3:
        return []
    pieces = []
    for s in seeds:
        mask = np.isin(labels, [k for k, v in owner.items() if v == s + 1])
        part = arr.copy()
        part[~mask] = 0
        ys, xs = np.where(mask)
        pieces.append(Image.fromarray(part, "RGBA").crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)))
    return pieces


def resize(im, size):
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")  # 预乘透明度再缩，边上不留色边


def fit_booth(piece):
    scale = BOOTH_WIDTH / piece.width
    height = round(piece.height * scale)
    if height > BOOTH_MAX_HEIGHT:
        scale = BOOTH_MAX_HEIGHT / piece.height
        height = BOOTH_MAX_HEIGHT
    return resize(piece, (max(1, round(piece.width * scale)), height))


def fit_card(piece):
    scale = min(CARD[0] / piece.width, CARD[1] / piece.height)
    small = resize(piece, (max(1, round(piece.width * scale)), max(1, round(piece.height * scale))))
    canvas = Image.new("RGBA", CARD, (0, 0, 0, 0))
    canvas.alpha_composite(small, ((CARD[0] - small.width) // 2, (CARD[1] - small.height) // 2))
    return canvas


def process(raw_dir, write=True):
    sheets = json.load(open(os.path.join(BATCH, "sheets.json"), encoding="utf-8"))
    registry = {"version": 1, "content_notice": "tools/art/festival_booths/cut_booths.py 生成；展台和图样卡的样子开发定·暂定（原件只定了节目内容和选项）。",
                "booths": {}, "cards": {}}
    missing, bad = [], []
    for file, items in sheets.items():
        path = os.path.join(raw_dir, file)
        if not os.path.exists(path):
            missing.append(file)
            continue
        pieces = split_pieces(key_magenta(Image.open(path)), len(items))
        if not pieces:
            bad.append(file)
            continue
        stem = file[3:-4]  # fb_circus_b.png → circus_b
        for index, (item, piece) in enumerate(zip(items, pieces)):
            if index == 0:
                out, name = fit_booth(piece), "booth_%s.png" % stem
                fid, variant = item["use"].split("：")[1].split(" 的 annual_display.")
                registry["booths"].setdefault(fid, {})[variant] = {"texture": "res://assets/minigames/festival/annual/" + name, "name": item["name"],
                                                                   "size": [out.width, out.height]}
            else:
                out, name = fit_card(piece), "card_%s_%s.png" % (stem, item["name"].rsplit(".", 1)[1])
                registry["cards"][item["name"]] = "res://assets/minigames/festival/annual/" + name
            if write:
                os.makedirs(OUT_DIR, exist_ok=True)
                out.save(os.path.join(OUT_DIR, name))
    if write:
        # 换场展台和更新的卡片由后续批次制作，重切原批时保留其登记。
        if os.path.isfile(REGISTRY):
            with open(REGISTRY, encoding="utf-8") as f:
                current = json.load(f)
            for key in ("venue_booths", "card_overrides"):
                if key in current:
                    registry[key] = current[key]
        with open(REGISTRY, "w", encoding="utf-8", newline="\n") as f:
            json.dump(registry, f, ensure_ascii=False, indent=1)
            f.write("\n")
    return registry, missing, bad


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    raw_dir = os.path.join(BATCH, "raw")
    if "--raw" in sys.argv:
        raw_dir = sys.argv[sys.argv.index("--raw") + 1]
    registry, missing, bad = process(raw_dir, "--check" not in sys.argv)
    done = sum(len(v) for v in registry["booths"].values())
    print("展台 %d 个，图样卡 %d 张%s" % (done, len(registry["cards"]), "（只检查，没写文件）" if "--check" in sys.argv else ""))
    if missing:
        print("原图还没到 %d 张：%s" % (len(missing), "、".join(missing)))
    if bad:
        print("件数对不上、要重画 %d 张：%s" % (len(bad), "、".join(bad)))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
