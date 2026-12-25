# -*- coding: utf-8 -*-
"""界面图标、建筑小图、手记插图的切图（2026-11-19 缺图总表第一、二节）。

原图（品红底，ChatGPT 网页版出图）在 art_work/ui_icons_20261119/raw/，
每张切成几件、每件叫什么、多大、放哪，照 art_work/ui_icons_20261119/sheets.json：
  {"原图名.png": {"rows": [每排件数...], "items": [[输出路径, 宽, 高] 或 null（不要这一件）, ...]}}
items 从左到右、从上到下。

做的事：去品红底（同 tools/art/battle_icons/cut_battle_art.py 的 key_magenta）
→ 按排的品红空隙切排、每排按列空隙切件 → 每件取有内容的包围盒、按比例缩进目标画布居中
→ 存 PNG，检查残留品红；写一张预览图到 art_work/ui_icons_20261119/cut/预览_<原图名>.png。

用法：uv run --offline --with pillow --with numpy python tools/art/ui_icons/cut_ui_icons.py [只处理的原图名...]
存完新图要补一次导入：Godot_console --headless --path . --import
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BATCH = os.path.join(ROOT, "art_work", "ui_icons_20261119")


def key_magenta(im):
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
    return (out * 255.0 + 0.5).astype(np.uint8)


def segments(profile, n):
    """有内容的连续段，合并到 n 段（每次合并间隙最窄的相邻两段）。"""
    segs, start = [], None
    for i, v in enumerate(profile):
        if v and start is None:
            start = i
        elif not v and start is not None:
            segs.append([start, i]); start = None
    if start is not None:
        segs.append([start, len(profile)])
    segs = [s for s in segs if s[1] - s[0] > 3]  # 去掉零星杂点
    while len(segs) > n:
        gaps = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
        k = int(np.argmin(gaps))
        segs[k] = [segs[k][0], segs[k + 1][1]]
        del segs[k + 1]
    if len(segs) != n:
        raise SystemExit("切不出 %d 段，只找到 %d 段" % (n, len(segs)))
    return segs


def bbox_crop(piece):
    ys, xs = np.nonzero(piece[..., 3] > 8)
    return Image.fromarray(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")


def fit(piece, w, h, margin, scale=None):
    """scale 给定时用同一比例（同组件保留原图里的大小差，如虫包小中大），否则缩到填满。"""
    crop = bbox_crop(piece)
    if scale is None:
        scale = min((w - 2 * margin) / crop.width, (h - 2 * margin) / crop.height)
    size = (max(1, round(crop.width * scale)), max(1, round(crop.height * scale)))
    crop = crop.resize(size, Image.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(crop, ((w - size[0]) // 2, (h - size[1]) // 2))
    return canvas


def main():
    sheets = json.load(open(os.path.join(BATCH, "sheets.json"), encoding="utf-8"))
    only = set(sys.argv[1:])
    for name, spec in sheets.items():
        if name.startswith("_") or (only and name not in only):
            continue
        rgba = key_magenta(Image.open(os.path.join(BATCH, "raw", name)))
        solid = rgba[..., 3] > 40
        rows = segments(solid.any(axis=1), len(spec["rows"]))
        pieces = []
        for (y0, y1), count in zip(rows, spec["rows"]):
            band = rgba[y0:y1]
            for x0, x1 in segments((band[..., 3] > 40).any(axis=0), count):
                pieces.append(band[:, x0:x1])
        assert len(pieces) == len(spec["items"]), name
        # items 第 5 项是组名：同组取能让每件都放得下的最小比例
        group_scale = {}
        for piece, item in zip(pieces, spec["items"]):
            if item and len(item) > 4:
                crop = bbox_crop(piece)
                margin = item[3]
                s = min((item[1] - 2 * margin) / crop.width, (item[2] - 2 * margin) / crop.height)
                group_scale[item[4]] = min(s, group_scale.get(item[4], s))
        previews = []
        for piece, item in zip(pieces, spec["items"]):
            if not item:
                continue
            path, w, h = item[0], item[1], item[2]
            margin = item[3] if len(item) > 3 else 1
            img = fit(piece, w, h, margin, group_scale.get(item[4]) if len(item) > 4 else None)
            px = np.asarray(img)
            pink = ((px[..., 0] > 200) & (px[..., 1] < 60) & (px[..., 2] > 200) & (px[..., 3] > 128)).sum()
            if pink:
                print("  残留品红 %d 像素：%s" % (pink, path))
            out = os.path.join(ROOT, path)
            os.makedirs(os.path.dirname(out), exist_ok=True)
            img.save(out)
            previews.append(img)
            print("%s -> %s %dx%d" % (name, path, w, h))
        cell = max(max(p.width, p.height) for p in previews) + 8
        sheet = Image.new("RGBA", (cell * len(previews), cell), (245, 236, 214, 255))
        for i, p in enumerate(previews):
            sheet.alpha_composite(p, (i * cell + 4, 4))
        sheet.save(os.path.join(BATCH, "cut", "预览_" + name))


if __name__ == "__main__":
    main()
