# -*- coding: utf-8 -*-
"""借过气泡 emotes_excuse（缺图总表 T06）：外框、尾巴、中心沿用 emotes_question（104×99），
只把中间的问号换成新画的“举手请让”图案（art_work/ui_icons_20261119/cut/bubble_hand_src.png，由 cut_ui_icons.py 切出）。

用法：uv run --offline --with pillow --with numpy python tools/art/ui_icons/make_excuse_bubble.py
"""
import os
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
SRC = os.path.join(ROOT, "art_work", "ui_icons_20261119", "cut", "bubble_hand_src.png")
BASE = os.path.join(ROOT, "assets", "ui", "emotes_question.png")
OUT = os.path.join(ROOT, "assets", "ui", "emotes_excuse.png")


def components(mask):
    h, w = mask.shape
    seen = np.zeros_like(mask)
    out = []
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not seen[y, x]:
                pts, q = [], deque([(y, x)])
                seen[y, x] = True
                while q:
                    cy, cx = q.popleft(); pts.append((cy, cx))
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; q.append((ny, nx))
                out.append(pts)
    return out


def main():
    src = np.asarray(Image.open(SRC).convert("RGBA")).astype(np.int32)
    h, w = src.shape[:2]
    y0, y1, x0, x1 = int(h * 0.10), int(h * 0.80), int(w * 0.15), int(w * 0.88)
    region = src[y0:y1, x0:x1]
    white = np.array([252, 248, 238])
    ink = (np.abs(region[..., :3] - white).sum(axis=2) > 40) & (region[..., 3] > 200)
    keep = np.zeros_like(ink)
    rh, rw = ink.shape
    for pts in components(ink):
        ys = [p[0] for p in pts]; xs = [p[1] for p in pts]
        if min(ys) == 0 or min(xs) == 0 or max(ys) == rh - 1 or max(xs) == rw - 1 or len(pts) < 20:
            continue  # 碰到边的是气泡外框
        for p in pts:
            keep[p] = True
    ys, xs = np.nonzero(keep)
    art = region[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    art[..., 3] = np.where(keep[ys.min():ys.max() + 1, xs.min():xs.max() + 1], art[..., 3], 0)
    art_img = Image.fromarray(art.astype(np.uint8), "RGBA")

    base = np.asarray(Image.open(BASE).convert("RGBA")).copy()
    # 问号：气泡内部偏蓝的像素（含它自己的深蓝描边）
    r, g, b = base[..., 0].astype(int), base[..., 1].astype(int), base[..., 2].astype(int)
    blue = (b > r + 25) & (base[..., 3] > 0)
    qy, qx = np.nonzero(blue)
    by0, by1, bx0, bx1 = qy.min() - 2, qy.max() + 3, qx.min() - 2, qx.max() + 3
    fill = base[by0 - 4, (bx0 + bx1) // 2].copy()  # 问号正上方的气泡底色
    base[by0:by1, bx0:bx1] = fill
    out = Image.fromarray(base, "RGBA")
    box_w, box_h = bx1 - bx0 + 6, by1 - by0 + 2
    scale = min(box_w / art_img.width, box_h / art_img.height)
    art_img = art_img.resize((round(art_img.width * scale), round(art_img.height * scale)), Image.LANCZOS)
    cx, cy = (bx0 + bx1) // 2, (by0 + by1) // 2
    out.alpha_composite(art_img, (cx - art_img.width // 2, cy - art_img.height // 2))
    out.save(OUT)
    print("问号范围", (bx0, by0, bx1, by1), "存到", OUT, out.size)


if __name__ == "__main__":
    main()
