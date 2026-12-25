# -*- coding: utf-8 -*-
"""斗虫图标和 16 类特效的切图（2026-11-12 斗虫会话）。

两批原图（品红底，主管出图，不进 git）：
  art_work/battle_icons_20261111/raw/      7 张，37 件不带字的图标
  art_work/battle_class_fx_20261111/raw/   6 张，每张 3 条特效、每条 6 帧
每张图里有哪几件、切成多大、放到哪，照各批的 sheets.json（从左到右、从上到下）。

做的事：
  去品红底（纯品红变透明，边上混了品红的按含量估透明度再减掉品红）
  → 图标：按排、再按列的品红空隙切开，每件按比例缩进 sheets.json 写的尺寸、居中
  → 特效：按排切成 3 条，每条按六等分切 6 帧；同一条的 6 帧用同一个比例、同一个锚点，拼成一横条（每帧 256×256）
  → 存到 sheets.json 的 use 写的路径；检查残留品红、切线有没有切到东西，写一张预览图。
特效只切图，不登记进 fx.json，等三层方案做到接入那一步再登记。

用法（要 PIL、numpy）：
  uv run --offline --with pillow --with numpy python tools/art/battle_icons/cut_battle_art.py [预览图输出目录]
存完新图要补一次导入：Godot_console --headless --path . --import
"""
import io
import json
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ICONS = os.path.join(ROOT, "art_work", "battle_icons_20261111")
FX = os.path.join(ROOT, "art_work", "battle_class_fx_20261111")
ICON_ROWS = {"bi_badges.png": 2, "bi_buttons.png": 2, "bi_signs.png": 2}  # 别的都是一排
FRAME = 256
problems = []


def key_magenta(im):
    """去品红底（同 tools/art/festival_decor/cut_decor.py）。"""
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


def zero_runs(profile, lo, hi):
    """profile[lo:hi] 里连续为 0 的段，[(起, 止)]，止不含。"""
    runs = []
    start = None
    for i in range(lo, hi):
        if profile[i] == 0:
            if start is None:
                start = i
        elif start is not None:
            runs.append((start, i)); start = None
    if start is not None:
        runs.append((start, hi))
    return runs


def cuts(profile, n, window, prefer_even, label):
    """把有内容的范围切成 n 段，返回 n+1 个边界。切点在等分点附近（±window×段宽）找品红空隙：
    prefer_even 为真时等分点本身在空隙里就用等分点（特效的帧），否则用窗口里最宽的空隙的中点（图标）。
    窗口里没有空隙：切在内容最少的那一列，并记一条问题（两件贴在一起）。"""
    nz = np.nonzero(profile)[0]
    lo, hi = int(nz[0]), int(nz[-1]) + 1
    if prefer_even:  # 帧按整张图六等分排的
        lo, hi = 0, len(profile)
    step = (hi - lo) / float(n)
    out = [lo]
    for k in range(1, n):
        mid = lo + step * k
        a = int(max(lo + 1, mid - step * window)); b = int(min(hi - 1, mid + step * window))
        if prefer_even and profile[int(mid)] == 0:
            out.append(int(mid)); continue
        runs = zero_runs(profile, a, b)
        if runs:
            s, e = max(runs, key=lambda r: (r[1] - r[0], -abs((r[0] + r[1]) / 2.0 - mid)))
            out.append((s + e) // 2)
        else:
            at = a + int(np.argmin(profile[a:b]))
            problems.append("%s：第 %d 和第 %d 件之间没有品红空隙，切在内容最少处（切到 %d 个像素）" % (label, k, k + 1, int(profile[at])))
            out.append(at)
    out.append(hi)
    return out


def magenta_left(piece):
    """切好的一件里还有多少明显偏品红的不透明像素。"""
    r, g, b, a = [piece[..., i].astype(np.int32) for i in range(4)]
    return int(np.sum((a > 128) & (r > 190) & (b > 190) & (g < 110) & (abs(r - b) < 50)))


def shrink(piece, w, h, pad=1):
    """按比例缩进 w×h（四边留 pad 像素）、居中。先预乘透明度再缩，免得边上发黑。"""
    im = Image.fromarray(piece, "RGBA").convert("RGBa")
    k = min((w - 2 * pad) / float(im.width), (h - 2 * pad) / float(im.height))
    nw, nh = max(1, int(round(im.width * k))), max(1, int(round(im.height * k)))
    small = im.resize((nw, nh), Image.LANCZOS).convert("RGBA")
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.paste(small, ((w - nw) // 2, (h - nh) // 2))
    return canvas


def target(entry):
    path = re.match(r"(assets/[^（ ]+\.png)", entry["use"]).group(1)
    return os.path.join(ROOT, path)


def cut_icons(preview):
    sheets = json.load(io.open(os.path.join(ICONS, "sheets.json"), encoding="utf-8"))
    done = 0
    for fname, items in sheets.items():
        src = os.path.join(ICONS, "raw", fname)
        if not os.path.exists(src):
            problems.append("没有原图 " + fname); continue
        rgba = key_magenta(Image.open(src))
        mask = rgba[..., 3] > 25
        rows = ICON_ROWS.get(fname, 1)
        per = len(items) // rows
        ys = cuts(mask.sum(axis=1), rows, 0.4, False, fname + " 排")
        index = 0
        for r in range(rows):
            band = mask[ys[r]:ys[r + 1]]
            xs = cuts(band.sum(axis=0), per, 0.45, False, "%s 第 %d 排" % (fname, r + 1))
            for c in range(per):
                cell = mask[ys[r]:ys[r + 1], xs[c]:xs[c + 1]]
                py, px = np.nonzero(cell)
                box = rgba[ys[r] + py.min():ys[r] + py.max() + 1, xs[c] + px.min():xs[c] + px.max() + 1]
                entry = items[index]; index += 1
                w, h = [int(v) for v in re.search(r"(\d+)×(\d+)", entry["size"]).groups()]
                out = shrink(box, w, h)
                left = magenta_left(np.asarray(out))
                if left:
                    problems.append("%s：残留品红 %d 个像素" % (entry["name"], left))
                path = target(entry)
                os.makedirs(os.path.dirname(path), exist_ok=True)
                out.save(path)
                preview.append((entry["name"], out, "%d×%d ← %d×%d" % (w, h, box.shape[1], box.shape[0])))
                done += 1
    return done


def cut_fx(preview):
    sheets = json.load(io.open(os.path.join(FX, "sheets.json"), encoding="utf-8"))
    done = 0
    for fname, items in sheets.items():
        src = os.path.join(FX, "raw", fname)
        if not os.path.exists(src):
            problems.append("没有原图 " + fname); continue
        rgba = key_magenta(Image.open(src))
        mask = rgba[..., 3] > 25
        ys = cuts(mask.sum(axis=1), len(items), 0.3, False, fname + " 排")
        for r, entry in enumerate(items):
            band = mask[ys[r]:ys[r + 1]]
            xs = cuts(band.sum(axis=0), 6, 0.25, True, "%s %s" % (fname, entry["name"]))
            py = np.nonzero(band.sum(axis=1))[0]
            top, bottom = ys[r] + int(py[0]), ys[r] + int(py[-1]) + 1
            cy = (top + bottom) / 2.0
            # 一条里六帧同一个比例：最宽的一格和这一排的高都要放得进一帧。
            widest = max(xs[c + 1] - xs[c] for c in range(6))
            k = min(1.0, (FRAME - 4) / float(max(widest, bottom - top)))
            strip = Image.new("RGBA", (FRAME * 6, FRAME), (0, 0, 0, 0))
            for c in range(6):
                cx = (xs[c] + xs[c + 1]) / 2.0
                cell = Image.fromarray(rgba[top:bottom, xs[c]:xs[c + 1]], "RGBA").convert("RGBa")
                nw, nh = max(1, int(round(cell.width * k))), max(1, int(round(cell.height * k)))
                small = cell.resize((nw, nh), Image.LANCZOS).convert("RGBA") if k < 1.0 else cell.convert("RGBA")
                ox = c * FRAME + FRAME // 2 - int(round((cx - xs[c]) * k)); oy = FRAME // 2 - int(round((cy - top) * k))
                if ox < c * FRAME or ox + nw > (c + 1) * FRAME or oy < 0 or oy + nh > FRAME:
                    problems.append("%s 第 %d 帧放不进 %d×%d" % (entry["name"], c + 1, FRAME, FRAME))
                strip.paste(small, (ox, oy))
            left = magenta_left(np.asarray(strip))
            if left:
                problems.append("%s：残留品红 %d 个像素" % (entry["name"], left))
            path = target(entry)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            strip.save(path)
            preview.append((entry["name"], strip, "比例 %.2f" % k))
            done += 1
    return done


def contact(pieces, path, cell_h, cols, grounds):
    """预览：每件放在深、浅两种底上，按 cell_h 高排开。"""
    tiles = []
    for name, im, _note in pieces:
        k = cell_h / float(im.height)
        big = im.resize((max(1, int(im.width * k)), cell_h), Image.NEAREST if k >= 2 else Image.LANCZOS)
        tile = Image.new("RGB", (big.width * len(grounds) + 8, cell_h + 8), (60, 60, 60))
        for i, ground in enumerate(grounds):
            bg = Image.new("RGB", big.size, ground)
            bg.paste(big, (0, 0), big)
            tile.paste(bg, (4 + i * big.width, 4))
        tiles.append(tile)
    w = max(t.width for t in tiles); rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (w * cols, (cell_h + 8) * rows), (60, 60, 60))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * w, (i // cols) * (cell_h + 8)))
    sheet.save(path, quality=90)


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, ".test_runs", "battle_audit")
    os.makedirs(out_dir, exist_ok=True)
    icons, fx = [], []
    n_icons = cut_icons(icons)
    n_fx = cut_fx(fx)
    if icons:
        contact(icons, os.path.join(out_dir, "cut_icons_preview.jpg"), 128, 8, [(243, 234, 210), (59, 51, 38)])
    if fx:
        contact(fx, os.path.join(out_dir, "cut_fx_preview.jpg"), 128, 2, [(40, 44, 52)])
    for name, _im, note in icons:
        print("%-14s %s" % (name, note))
    for name, _im, note in fx:
        print("%-14s %s" % (name, note))
    print("图标 %d 件，特效 %d 条；问题 %d 条" % (n_icons, n_fx, len(problems)))
    for p in problems:
        print("问题：" + p)


if __name__ == "__main__":
    main()
