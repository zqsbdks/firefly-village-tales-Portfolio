# -*- coding: utf-8 -*-
"""村民形象重设计（2026-11-09 起）新图的切图、检查、对比和换进游戏。54 人（织部沙耶、黑川铃音保持原样不处理）。

原图（品红底，不进 git）：<原图目录>/s2_raw（春版表情表 expr、季节服装表 seasons）、s3_raw（春装走路 walk、跑步 run、动作表 poses）、
s4_raw（各版本表情表 expr_<版本>、走路 walk_<版本>、夏秋冬跑步 run_<版本>）。版本名同 ui/clear_farm/character_art.gd：
summer、autumn、winter、yukata、newyear、hyakki。春装全身用定稿图（v6/、npc_portraits_v4_20261109/v5/）。
百鬼夜行 2026-11-11 改成每人扮不同妖怪：全部从 hyakki_v2/ 取（<村民>_hyakki.png 全身、<村民>_expr.png 表情表、<村民>_walk.png 走路），
s4_raw/*_hyakki.png（旧的秋装加纸面具）和季节服装表第 6 套作废，不再切。

分格、缩放照 tools/art/characters/slice_characters.gd（按投影分格、按身高统一缩放、脚底贴格子底；相邻两格挨着时沿空隙走弯缝，不把邻格的手脚切进来），
去底照美术标准第 5 节（不留紫边），输出和游戏同名同尺寸的文件到
暂存目录 art_work/npc_portraits_v6_20261109/sliced/<村民>/（该目录上层有 .gdignore，Godot 不导入），不动 assets/characters/。

用法（要带 Pillow 和 numpy 的 Python；本机可用 uv 的离线缓存：uv run --offline --no-project --with pillow --with numpy python tools/art/characters/npc_redesign.py …）：
  python npc_redesign.py process [--raw 原图目录] [--force] [--only 村民 …]   切图加自动检查；只处理新增或改过的原图
  python npc_redesign.py report                                              写 检查结果.md、重画清单.txt（reports/npc_redesign_compare_20261110/）
  python npc_redesign.py review                                              把有问题的原图拼成复核图（.test_runs/npc_redesign_review/）
  python npc_redesign.py dirs [--ver 版本]                                    拼走路、跑步四个朝向的复核图（同上目录），人眼看朝向
  python npc_redesign.py versions                                            拼每人 7 个版本的普通表情和小人正面（同上目录），人眼看是不是同一个人
  python npc_redesign.py compare [--only 村民 …]                              拼每人一张“旧形象 → 新形象”对比图和总览图
  python npc_redesign.py install [--apply] [--only 村民 …] [--include-flagged] 换进游戏；不加 --apply 只列出要换什么
人工复核结论写在 art_work/npc_portraits_v6_20261109/review_overrides.json：{"<原图文件名，hyakki_v2/ 的带目录>":{"verdict": "ok"|"redo", "note": "…", "sig": [大小, 修改时间]}}；
sig 照 sliced/manifest.json 里这张图的 sig 填，原图重画后旧结论自动失效（不填 sig 就一直有效）。
"""
import argparse
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / "art_work/npc_portraits_v6_20261109"
MAIN_RAW = Path("F:/gg_game_cloud/.claude/worktrees/stardew-style-map-creation-111b4e/art_work/npc_portraits_v6_20261109")
STAGE = WORK / "sliced"
MANIFEST = STAGE / "manifest.json"
OVERRIDES = WORK / "review_overrides.json"
REPORT = ROOT / "reports/npc_redesign_compare_20261110"
ASSETS = ROOT / "assets/characters"
KEEP_OLD = ("oribe_saya", "kurokawa_suzune")
FACES = ["normal", "smile", "happy", "angry", "shy", "surprised"]
FACE_CN = ["普通", "微笑", "高兴", "生气", "害羞", "惊讶"]
VERS = ["summer", "autumn", "winter", "yukata", "newyear", "hyakki"]
VER_CN = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬", "yukata": "浴衣", "newyear": "新年", "hyakki": "百鬼夜行"}
PORTRAIT_H, OUTFIT_H, BODY_H = 256, 384, 116
CELL, POSE_CELL = (96, 128), (128, 160)
FRONT_BACK_SAME = 0.985  # 朝下、朝上两行头部相似度高过这个数就提醒
FONT = "C:/Windows/Fonts/msyh.ttc"


# ---------- 名单和文件表 ----------

def people():
    """54 人：{编号: {name, dating}}，同一家人挨着。"""
    d = json.loads((ROOT / "config/npc_roster.json").read_text(encoding="utf-8"))
    house = {}
    for p in d["people"]:
        house.setdefault(p["household_id"], len(house))
    rows = sorted(d["people"], key=lambda p: house[p["household_id"]])
    return {p["id"][4:]: {"name": p["name"], "dating": bool(p["marriage_candidate"])} for p in rows if p["id"][4:] not in KEEP_OLD}


def specs(fid):
    """这个人的全部原图：(原图相对名, 种类, 版本)。种类 expr、seasons、outfit（单人全身）、walk、run、poses。"""
    out = [(f"s2_raw/{fid}_expr.png", "expr", "spring"), (f"s2_raw/{fid}_seasons.png", "seasons", ""),
           (f"s3_raw/{fid}_walk.png", "walk", "spring"), (f"s3_raw/{fid}_run.png", "run", "spring"), (f"s3_raw/{fid}_poses.png", "poses", "spring")]
    for v in VERS:
        if v == "hyakki":
            out += [(f"hyakki_v2/{fid}_hyakki.png", "outfit", v), (f"hyakki_v2/{fid}_expr.png", "expr", v), (f"hyakki_v2/{fid}_walk.png", "walk", v)]
            continue
        out.append((f"s4_raw/{fid}_expr_{v}.png", "expr", v))
        out.append((f"s4_raw/{fid}_walk_{v}.png", "walk", v))
        if v in VERS[:3]:
            out.append((f"s4_raw/{fid}_run_{v}.png", "run", v))
    return out


def outputs(kind, ver):
    """这张原图切出来的文件名（和 assets/characters/<村民>/ 里的同名）。"""
    if kind == "expr":
        return [f"portrait_{f}.png" if ver == "spring" else f"portrait_{ver}_{f}.png" for f in FACES]
    if kind == "seasons":
        return [f"outfit_{v}.png" for v in VERS if v != "hyakki"]  # 第 6 套（旧百鬼夜行）作废
    if kind == "outfit":
        return [f"outfit_{ver}.png"]
    if kind == "poses":
        return ["poses.png"]
    return [f"{kind}.png" if ver == "spring" else f"{kind}_{ver}.png"]


def okey(rel):
    """原图在人工结论和清单里的名字：一般用文件名；hyakki_v2/ 的 <村民>_expr.png、_walk.png 和春版同名，带上目录。"""
    return rel if rel.startswith("hyakki_v2/") else Path(rel).name


def spring_png(fid):
    p = WORK / "v6" / f"{fid}.png"
    return p if p.exists() else ROOT / f"art_work/npc_portraits_v4_20261109/v5/{fid}.png"


def spring_image(fid, raw):
    """春装全身定稿图：有品红原图（raw/、可婚 16 人在 npc_portraits_v4_20261109/v5_raw/）就按同样的办法重新去底，没有就用已去底的定稿图。"""
    for p in (raw / "raw" / f"{fid}.png", raw.parent / "npc_portraits_v4_20261109/v5_raw" / f"{fid}.png"):
        if p.exists():
            im = Image.fromarray(key(p)[0])
            return im.crop(im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
    return Image.open(spring_png(fid)).convert("RGBA")


def raw_root(arg):
    if arg:
        return Path(arg)
    return WORK if (WORK / "s4_raw").is_dir() and any((WORK / "s4_raw").glob("*.png")) else MAIN_RAW


# ---------- 去底（美术标准第 5 节）、分格（刀口位置、缩放、对齐同 slice_characters.gd；刀口附近走弯缝） ----------

def _dilate(m, r):
    out = m.copy()
    h, w = m.shape
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dy or dx:
                out[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)] |= m[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)]
    return out


def key(path):
    """去品红底，照美术标准第 5 节（prepare_season_art.gd 的 _clear_background）：纯品红变透明；挨着背景 2 像素内混了品红的边
    按品红含量估透明度再减掉品红，不留紫边（slice_characters.gd 按颜色距离去底，深色描边外会留一圈暗紫）；紫色、粉色的头发衣服本身不动。
    返回 (RGBA 数组, 四边底色离纯品红的距离, 没去掉的品红像素数)。"""
    c = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    dist = np.sqrt((r - 1.0) ** 2 + g ** 2 + (b - 1.0) ** 2)
    cleared = (dist < 0.18) | ((r > 0.75) & (b > 0.75) & (g < 0.35))
    a = np.where(cleared, 0.0, 1.0).astype(np.float32)
    s = np.minimum(r, b) - g  # 品红含量
    grown = cleared
    for _ in range(2):  # 第二遍处理第一遍变得很透明的像素里面那一圈（原图边缘的过渡带常有 3、4 像素宽）
        sel = _dilate(grown, 2) & ~cleared & (a >= 1.0) & (s >= 0.15)
        a2 = np.clip(1.0 - s, 0.05, 1.0)
        a = np.where(sel, a2, a)
        grown = grown | (sel & (a2 < 0.5))
    part = (a > 0) & (a < 1)
    safe = np.maximum(a, 1e-3)
    out = np.dstack([np.where(part, (r - s) / safe, r), np.where(part, g / safe, g), np.where(part, (b - s) / safe, b), a])
    out[a <= 0] = 0
    arr = (np.clip(out, 0, 1) * 255).round().astype(np.uint8)
    border = np.concatenate([c[:6].reshape(-1, 3), c[-6:].reshape(-1, 3), c[:, :6].reshape(-1, 3), c[:, -6:].reshape(-1, 3)])
    bgdist = float(np.sqrt(((np.median(border, 0) - np.array([1.0, 0.0, 1.0])) ** 2).sum()))
    # 没去掉的品红：不透明、红蓝接近、绿很低的鲜艳紫红（衣服的紫色、粉色绿分量更高，不算）
    f = arr.astype(np.float32) / 255.0
    mx, mn = np.maximum(f[..., 0], f[..., 2]), np.minimum(f[..., 0], f[..., 2])
    left = int(((f[..., 3] >= 0.9) & (mx > 0.5) & (f[..., 1] < 0.33 * mn) & ((mx - mn) < 0.2 * mx)).sum())
    return arr, bgdist, left


def _first(p, d):
    idx = np.flatnonzero(p > 2)
    return -1 if idx.size == 0 else int(idx[0] if d > 0 else idx[-1])


def _cuts(p, n):
    lo = max(0, _first(p, 1))
    hi = max(lo, _first(p, -1))
    out, dirty = [0], []
    seg = (hi - lo + 1) / n
    for i in range(1, n):
        want = lo + seg * i
        best = int(want)
        for x in range(max(lo, int(want - seg * 0.4)), min(hi, int(want + seg * 0.4)) + 1):
            if p[x] < p[best] or (p[x] == p[best] and abs(x - want) < abs(best - want)):
                best = x
        out.append(best)
        dirty.append(int(p[best]))
    out.append(len(p))
    return out, dirty


def _runs(p):
    """投影里连续有内容的段数（空隙小于 6 像素的并成一段，太窄的碎片不算）。"""
    on = p > 2
    runs, x = [], 0
    while x < len(on):
        if on[x]:
            x0 = x
            while x < len(on) and on[x]:
                x += 1
            if runs and x0 - runs[-1][1] < 6:
                runs[-1][1] = x
            else:
                runs.append([x0, x])
        x += 1
    if not runs:
        return 0
    med = float(np.median([b - a for a, b in runs]))
    return sum(1 for a, b in runs if b - a >= 0.3 * med)


def _seam(mask, cut, half):
    """在直刀 cut 左右 half 像素内，找一条从上到下穿过不透明像素最少的缝（每行最多横移 2 像素，没东西挡着时贴着直刀走）。
    相邻两格的手肘、道具伸过格子时，缝会从两个人之间的空隙绕过去。返回 (每行的 x, 穿过的不透明像素数)。"""
    h, w_all = mask.shape
    x0, x1 = max(0, cut - half), min(w_all, cut + half + 1)
    opaque = mask[:, x0:x1].astype(np.int64)
    w = x1 - x0
    cost = opaque * 10 ** 9 + np.abs(np.arange(x0, x1) - cut)[None, :]
    dp = cost[0].copy()
    back = np.zeros((h, w), np.int8)
    big = np.int64(1) << 60
    for y in range(1, h):
        best, arg = dp.copy(), np.zeros(w, np.int8)
        for d in (-2, -1, 1, 2):  # 从上一行的 x-d 过来
            sh = np.full(w, big, np.int64)
            if d > 0:
                sh[d:] = dp[:-d]
            else:
                sh[:d] = dp[-d:]
            better = sh < best
            best, arg = np.where(better, sh, best), np.where(better, d, arg).astype(np.int8)
        dp = cost[y] + best
        back[y] = arg
    x = int(dp.argmin())
    xs = np.empty(h, np.int32)
    for y in range(h - 1, -1, -1):
        xs[y] = x + x0
        x -= int(back[y][x])
    return xs, int(opaque[np.arange(h), xs - x0].sum())


def cells(arr, rows, cols):
    """分格。返回 (每格去掉邻格内容后的 RGBA 小图（行优先；空格子是 None）, 每格外框, 各条缝穿过的不透明像素数, 每行看到几个人物)。
    刀口位置同 slice_characters.gd（投影的等分点附近最空处）；在刀口附近改走弯缝，邻格伸过来的手脚、道具不会被切进这一格。"""
    m = arr[..., 3] > 127
    h, w = m.shape
    prof_y = m.sum(axis=1)
    yc, _ = _cuts(prof_y, rows)
    lo, hi = max(0, _first(prof_y, 1)), max(0, _first(prof_y, -1))
    half_y = max(4, int((hi - lo + 1) / rows * 0.4))
    row_id = np.zeros((h, w), np.int8)
    dirty = []
    for k in range(1, rows):
        ys, crossed = _seam(m.T, yc[k], half_y)  # 转置后找横缝：ys[x] 是这一列的分界 y
        dirty.append(crossed)
        row_id += (np.arange(h)[:, None] >= ys[None, :]).astype(np.int8)
    pieces, boxes, seen = [], [], []
    for r in range(rows):
        mr = m & (row_id == r)
        ysel = np.flatnonzero(mr.any(axis=1))
        if ysel.size == 0:
            pieces += [None] * cols
            boxes += [None] * cols
            seen.append(0)
            continue
        y0b, y1b = int(ysel[0]), int(ysel[-1]) + 1
        band = mr[y0b:y1b]
        prof = band.sum(axis=0)
        xc, _ = _cuts(prof, cols)
        seen.append(_runs(prof))
        lo, hi = max(0, _first(prof, 1)), max(0, _first(prof, -1))
        half_x = max(4, int((hi - lo + 1) / cols * 0.4))
        col_id = np.zeros(band.shape, np.int8)
        for k in range(1, cols):
            xs, crossed = _seam(band, xc[k], half_x)
            dirty.append(crossed)
            col_id += (np.arange(w)[None, :] >= xs[:, None]).astype(np.int8)
        for c in range(cols):
            cm = band & (col_id == c)
            py, px = cm.sum(axis=1), cm.sum(axis=0)
            ya, xa = _first(py, 1), _first(px, 1)
            if ya < 0 or xa < 0:
                pieces.append(None)
                boxes.append(None)
                continue
            yb, xb = _first(py, -1), _first(px, -1)
            box = (max(0, xa - 2), max(0, y0b + ya - 2), min(w, xb + 3), min(h, y0b + yb + 3))
            piece = arr[box[1]:box[3], box[0]:box[2]].copy()
            own = np.zeros((h, w), bool)
            own[y0b:y1b] = (row_id[y0b:y1b] == r) & (col_id == c)
            piece[~own[box[1]:box[3], box[0]:box[2]]] = 0
            pieces.append(piece)
            boxes.append(box)
    return pieces, boxes, dirty, seen


def _shadow(piece):
    """跳起来的格子底下常画一块发紫的椭圆影子：和人物隔开至少 2 行、又扁又发紫的，改成半透明黑影（同 slice_characters.gd）。"""
    a = piece[..., 3].astype(np.float32) / 255.0
    h = a.shape[0]
    rows = (a > 0.1).sum(axis=1)
    bottom = h - 1
    while bottom > 0 and rows[bottom] == 0:
        bottom -= 1
    top = bottom
    while top > 0 and rows[top - 1] > 0:
        top -= 1
    if top < 3 or bottom - top + 1 > h * 0.15 or rows[top - 2] != 0:
        return piece
    band = piece[top:bottom + 1].astype(np.float32) / 255.0
    mx, mn = band[..., :3].max(axis=2), band[..., :3].min(axis=2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    sel = (band[..., 3] > 0.1) & (sat > 0.15)
    if not sel.any():
        return piece
    r, g, b = band[..., 0], band[..., 1], band[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    if not 0.72 <= float(hue[sel].mean()) <= 0.97:
        return piece
    piece = piece.copy()
    blk = piece[top:bottom + 1]
    on = blk[..., 3] > 5
    blk[on, 0], blk[on, 1], blk[on, 2] = 31, 26, 26
    blk[..., 3] = np.where(on, (blk[..., 3] * 0.35).astype(np.uint8), blk[..., 3])
    return piece


def _grid(pieces, k, cell):
    out = Image.new("RGBA", (cell[0] * 4, cell[1] * 4), (0, 0, 0, 0))
    for i, piece in enumerate(pieces[:16]):
        if piece is None:
            continue
        p = Image.fromarray(_shadow(piece))
        p = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS)
        w, h = min(p.width, cell[0]), min(p.height, cell[1] - 2)
        p = p.crop(((p.width - w) // 2, p.height - h, (p.width - w) // 2 + w, p.height))
        out.alpha_composite(p, ((i % 4) * cell[0] + (cell[0] - w) // 2, (i // 4) * cell[1] + cell[1] - h - 2))
    return out


def _save_h(piece, h, path):
    if piece.height > h:
        piece = piece.resize((max(1, round(piece.width * h / piece.height)), h), Image.LANCZOS)
    piece.save(path)


# ---------- 自动检查 ----------

def _cellimg(grid, r, c, cell=CELL):
    return np.asarray(grid.crop((c * cell[0], r * cell[1], (c + 1) * cell[0], (r + 1) * cell[1])), dtype=np.float32) / 255.0


def _sim(x, y, head=False):
    """两格的相似度（预乘颜色加透明度，1 完全一样）。head 只比头部那一段。"""
    if head:
        x, y = x[8:72], y[8:72]
    fx = np.dstack([x[..., :3] * x[..., 3:4], x[..., 3]])
    fy = np.dstack([y[..., :3] * y[..., 3:4], y[..., 3]])
    return 1.0 - float(np.abs(fx - fy).mean())


def sheet_checks(grid, ref):
    """走路、跑步图切好后的方向和动作检查（按图像相似度估，都只算“要人看”）。ref 是同一个人春装的同种图（没有就 None）。
    四行依次朝下、朝上、朝左、朝右。返回 (说明列表, 数据)。"""
    notes, m = [], {}
    c = [[_cellimg(grid, r, k) for k in range(4)] for r in range(4)]
    same, flip = _sim(c[2][0], c[3][0]), _sim(c[2][0], c[3][0][:, ::-1])
    m["lr_same_minus_flip"] = round(same - flip, 4)
    if same - flip > 0.02:
        notes.append("朝左、朝右两行像是同一个方向")
    m["front_back_sim"] = round(_sim(c[0][0], c[1][0], True), 4)
    if m["front_back_sim"] > FRONT_BACK_SAME:
        notes.append("朝下、朝上两行的头几乎一样（可能有一行朝向不对）")
    if ref is not None:
        rc = [_cellimg(ref, r, 0) for r in range(4)]
        m["left_vs_ref"] = round(_sim(c[2][0], rc[2], True) - _sim(c[2][0], rc[2][:, ::-1], True), 4)
        if m["left_vs_ref"] < 0.01:
            notes.append("朝左、朝右两行可能和春装图反了")
        m["front_vs_ref"] = round(_sim(c[0][0], rc[0], True) - _sim(c[0][0], rc[1], True), 4)
        m["back_vs_ref"] = round(_sim(c[1][0], rc[1], True) - _sim(c[1][0], rc[0], True), 4)
        if m["front_vs_ref"] + m["back_vs_ref"] < 0:  # 只有一行略低多半是换了帽子，两行加起来还更像对调的才提醒
            notes.append("朝下、朝上两行可能和春装图反了")
    still = 0
    for r in range(4):
        if max(1 - _sim(c[r][0], c[r][1]), 1 - _sim(c[r][0], c[r][3]), 1 - _sim(c[r][1], c[r][3])) < 0.006:
            still += 1
    m["still_rows"] = still
    if still >= 2:
        notes.append(f"有 {still} 行四帧几乎一样，看不出迈步")
    return notes, m


def process_raw(path, kind, ver, fid, out_dir):
    """切一张原图。返回 {issues: [[级别, 说明]], metrics: {...}}；级别 redo 要重画、look 要人看。"""
    rows, cols = {"expr": (2, 3), "seasons": (1, 6)}.get(kind, (4, 4))
    arr, bgdist, left = key(path)
    issues, m = [], {"size": [int(arr.shape[1]), int(arr.shape[0])], "bg": round(bgdist, 3), "magenta_left": left}
    if bgdist > 0.3:
        issues.append(["redo", f"底色不是纯品红（偏差 {bgdist:.2f}）"])
    if min(arr.shape[:2]) < 600:
        issues.append(["redo", f"图太小（{arr.shape[1]}×{arr.shape[0]}）"])
    if kind == "outfit":  # 单人全身：去底后按不透明范围裁出来，缩到立绘高度
        im = Image.fromarray(arr)
        box = im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        if box is None:
            issues.append(["redo", "去底后什么都没有"])
            return {"issues": issues, "metrics": m}
        if left > max(400, 0.004 * int((arr[..., 3] > 127).sum())):
            issues.append(["look", f"可能有没去掉的品红（{left} 像素）"])
        m["cells"] = 1
        out_dir.mkdir(parents=True, exist_ok=True)
        _save_h(im.crop(box), OUTFIT_H, out_dir / outputs(kind, ver)[0])
        return {"issues": issues, "metrics": m}
    pieces, boxes, dirty, seen = cells(arr, rows, cols)
    got = [b for b in boxes if b is not None]
    parts = [p for p in pieces if p is not None]
    m["cells"], m["cut_px"], m["seen"] = len(got), [d for d in dirty if d > 0], seen
    if len(got) != rows * cols:
        issues.append(["redo", f"只切出 {len(got)} 格（应该 {rows * cols} 格）"])
        return {"issues": issues, "metrics": m}
    worst = max(dirty) if dirty else 0
    if worst > 60:
        issues.append(["redo", f"相邻两格的人物连在一起，分不开（最窄处连着 {worst} 像素）"])
    elif worst > 3:  # 只碰到一两个像素（发梢擦到）不算
        issues.append(["look", f"相邻两格的人物碰在一起，从最窄处切开了（{worst} 像素）"])
    area = [(b[2] - b[0]) * (b[3] - b[1]) for b in got]
    hs = [b[3] - b[1] for b in got]
    if min(area) < 0.3 * float(np.median(area)):
        issues.append(["redo", "有一格只有碎片或特别小"])
    opaque = int((arr[..., 3] > 127).sum())
    if left > max(400, 0.004 * opaque):
        issues.append(["look", f"可能有没去掉的品红（{left} 像素）"])
    out_dir.mkdir(parents=True, exist_ok=True)
    names = outputs(kind, ver)
    if kind in ("expr", "seasons"):
        ratio = max(hs) / max(1, min(hs))
        m["h_ratio"] = round(ratio, 3)
        if ratio > (1.5 if kind == "expr" else 1.25):
            issues.append(["look", f"各格高矮差得多（最高是最矮的 {ratio:.2f} 倍）"])
        if kind == "seasons":
            parts = [p for v, p in zip(VERS, parts) if v != "hyakki"]
        for name, piece in zip(names, parts):
            _save_h(Image.fromarray(piece), PORTRAIT_H if kind == "expr" else OUTFIT_H, out_dir / name)
        return {"issues": issues, "metrics": m}
    if kind == "poses":
        k = BODY_H / (got[8][3] - got[8][1])
        _grid(parts, k, POSE_CELL).save(out_dir / names[0])
        return {"issues": issues, "metrics": m}
    k = BODY_H / sorted(hs)[8]
    ratio = max(hs) / max(1, min(hs))
    m["h_ratio"] = round(ratio, 3)
    limit = (1.2, 1.35) if kind == "walk" else (1.45, 1.7)
    if ratio > limit[1]:
        issues.append(["redo", f"各帧大小差太多（最高是最矮的 {ratio:.2f} 倍）"])
    elif ratio > limit[0]:
        issues.append(["look", f"各帧大小不太一致（最高是最矮的 {ratio:.2f} 倍）"])
    # 脚底线：同一行 4 帧底边的高低差占身高的比例（切图时每帧都贴到底，所以只在走路图差得多时提醒）
    med = float(np.median(hs))
    foot = max((max(b[3] for b in got[r * 4:r * 4 + 4]) - min(b[3] for b in got[r * 4:r * 4 + 4])) / med for r in range(4))
    m["foot_spread"] = round(foot, 3)
    if kind == "walk" and foot > 0.12:
        issues.append(["look", f"同一行脚底高低差 {foot * 100:.0f}% 身高"])
    _grid(parts, k, CELL).save(out_dir / names[0])
    return {"issues": issues, "metrics": m}


# ---------- process ----------

def load_manifest():
    return json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}


def cmd_process(args):
    raw = raw_root(args.raw)
    ppl = people()
    man = load_manifest()
    todo = [f for f in ppl if not args.only or f in args.only]
    done = skipped = missing = 0
    for fid in todo:
        out_dir = STAGE / fid
        out_dir.mkdir(parents=True, exist_ok=True)
        if args.force or not (out_dir / "outfit_spring.png").exists():
            _save_h(spring_image(fid, raw), OUTFIT_H, out_dir / "outfit_spring.png")
        for rel, kind, ver in specs(fid):
            p = raw / rel
            if not p.exists():
                missing += 1
                continue
            st = p.stat()
            sig = [st.st_size, st.st_mtime_ns]
            old = man.get(rel)
            if not args.force and old and old.get("sig") == sig and all((out_dir / n).exists() for n in old.get("outputs", [])):
                if old.get("outputs"):
                    old["outputs"] = outputs(kind, ver)  # 输出表改过（季节服装表去掉了第 6 套）
                skipped += 1
                continue
            try:
                res = process_raw(p, kind, ver, fid, out_dir)
            except Exception as e:  # 坏图不挡住后面的
                res = {"issues": [["redo", f"读不了或处理出错：{e}"]], "metrics": {}}
            ok = not any(lv == "redo" and "格" in tx and "只切出" in tx for lv, tx in res["issues"])
            man[rel] = {"sig": sig, "fid": fid, "kind": kind, "ver": ver, "outputs": outputs(kind, ver) if ok else [], **res}
            done += 1
            if done % 25 == 0:
                MANIFEST.write_text(json.dumps(man, ensure_ascii=False, indent=1), encoding="utf-8")
                print(f"已处理 {done} 张…", flush=True)
    gone = 0
    if (raw / "s4_raw").is_dir():  # 原图目录在的时候才清，免得目录没挂上把暂存全删了
        # 原图被移走、或不再用的（旧百鬼夜行）：删掉记录和它切出来、又没有别的原图在用的暂存文件
        cur = {rel for fid in todo for rel, _k, _v in specs(fid)}
        stale = [r for r in man if man[r]["fid"] in todo and (r not in cur or not (raw / r).exists())]
        keep = {(man[r]["fid"], n) for r in man if r not in stale for n in man[r].get("outputs", [])}
        for rel in stale:
            for n in man[rel].get("outputs", []):
                q = STAGE / man[rel]["fid"] / n
                if (man[rel]["fid"], n) not in keep and q.exists():
                    q.unlink()
            del man[rel]
            gone += 1
        for fid in todo:  # 季节服装表以前切出来的旧百鬼夜行全身
            q = STAGE / fid / "outfit_hyakki.png"
            if q.exists() and (fid, "outfit_hyakki.png") not in keep:
                q.unlink()
    MANIFEST.write_text(json.dumps(man, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"新处理 {done} 张，跳过没变的 {skipped} 张，还没画的 {missing} 张" + (f"，原图被移走或不再用、清掉暂存的 {gone} 张" if gone else "") + f"（原图目录 {raw}）", flush=True)


# ---------- report ----------

def verdicts():
    """每张原图的结论：{原图相对名: (级别 ok/look/redo, [说明])}，合并人工复核。"""
    man = load_manifest()
    over = json.loads(OVERRIDES.read_text(encoding="utf-8")) if OVERRIDES.exists() else {}
    out = {}
    for rel, rec in man.items():
        issues = list(rec["issues"])
        if rec["kind"] in ("walk", "run") and rec.get("outputs"):
            grid = STAGE / rec["fid"] / rec["outputs"][0]
            ref = STAGE / rec["fid"] / f"{rec['kind']}.png"
            if grid.exists():
                notes, _m = sheet_checks(Image.open(grid).convert("RGBA"), Image.open(ref).convert("RGBA") if rec["ver"] != "spring" and ref.exists() else None)
                issues += [["look", n] for n in notes]
        notes = [t for _lv, t in issues]
        level = "redo" if any(lv == "redo" for lv, _t in issues) else ("look" if issues else "ok")
        o = over.get(okey(rel))
        if o and o.get("sig") not in (None, rec["sig"]):
            o = None  # 结论是给旧图下的，这张已经重画过，要重新看
        if o:
            level = o["verdict"]
            notes = notes + ["人工复核：" + ("可以用" if level == "ok" else "要重画") + ("，" + o["note"] if o.get("note") else "")]
        out[rel] = (level, notes)
    return out


def cmd_report(_args):
    ppl = people()
    man, ver = load_manifest(), verdicts()
    REPORT.mkdir(parents=True, exist_ok=True)
    total = sum(len(specs(f)) for f in ppl)
    miss = [rel for f in ppl for rel, _k, _v in specs(f) if rel not in man]
    redo = sorted(r for r, (lv, _n) in ver.items() if lv == "redo")
    look = sorted(r for r, (lv, _n) in ver.items() if lv == "look")
    name = lambda rel: ppl[man[rel]["fid"]]["name"]
    md = ["# 村民新图切图检查结果", "",
          f"由 `tools/art/characters/npc_redesign.py report` 生成。应有 {total} 张原图（54 人 × {total // len(ppl)} 张），已切 {len(man)} 张，还没画的 {len(miss)} 张。",
          f"**要重画 {len(redo)} 张，要人看一眼 {len(look)} 张**，其余 {len(man) - len(redo) - len(look)} 张自动检查通过。", "",
          "百鬼夜行 11-11 改成每人扮不同妖怪，全身、表情表、走路都从 `hyakki_v2/` 取；`s4_raw/*_hyakki.png`（旧的秋装加纸面具）和季节服装表第 6 套作废。", "",
          "自动检查的内容：底色是不是纯品红、格数（表情 2×3、服装一排 6 套、走路跑步动作 4×4）、下刀处有没有切到人物、有没有空格或碎片、"
          "各帧大小、脚底线、没去掉的品红、走路跑步四行的朝向和有没有迈步。方向和迈步是按图像相似度估的，只算“要人看”；"
          "认不认得出是同一个人、画风一致不一致靠人眼看 `versions`、`dirs` 拼的复核图，结论记在 `review_overrides.json`。", "",
          "## 要重画", "", "| 原图 | 村民 | 问题 |", "|---|---|---|"]
    md += [f"| {okey(r)} | {name(r)} | {'；'.join(ver[r][1])} |" for r in redo] or ["| （无） | | |"]
    md += ["", "## 要人看一眼（没有人工结论的）", "", "| 原图 | 村民 | 问题 |", "|---|---|---|"]
    md += [f"| {okey(r)} | {name(r)} | {'；'.join(ver[r][1])} |" for r in look] or ["| （无） | | |"]
    kind_cn = {"expr": "表情", "walk": "走路", "run": "跑步", "outfit": "全身", "seasons": "服装表", "poses": "动作表"}
    cols = ["spring"] + VERS
    lack = {}
    for f in ppl:
        for rel, kind, v in specs(f):
            if rel not in man:
                lack.setdefault(f, {}).setdefault(v or "spring", []).append(kind_cn[kind])
    md += ["", "## 还没画的（按人、按版本）", ""]
    if lack:
        md += ["合计 " + "、".join(f"{VER_CN[v]} {sum(len(d.get(v, [])) for d in lack.values())} 张" for v in cols) + f"；缺图的 {len(lack)} 人，不缺的 {len(ppl) - len(lack)} 人。", "",
               "缺的一样的人并成一行。", "", "| 缺的 | 人数 | 村民 |", "|---|---|---|"]
        same = {}
        for f in ppl:
            if f in lack:
                same.setdefault("；".join(f"{VER_CN[v]}：{'、'.join(lack[f][v])}" for v in cols if v in lack[f]), []).append(ppl[f]["name"])
        md += [f"| {k} | {len(v)} | {'、'.join(v)} |" for k, v in same.items()]
    else:
        md += ["（全部画完）"]
    raw = raw_root(None)
    allspec = {rel for f in ppl for rel, _k, _v in specs(f)}
    extra = [f"{d}/{p.name}" for d in ("s4_raw", "hyakki_v2") if (raw / d).is_dir() for p in sorted((raw / d).glob("*.png"))
             if f"{d}/{p.name}" not in allspec and not (d == "s4_raw" and p.name.endswith("_hyakki.png")) and not p.name.startswith(KEEP_OLD)]
    if extra:
        md += ["", "## 原图目录里多出来、不认识的文件（不处理）", ""] + [f"- `{e}`" for e in extra]
    (REPORT / "检查结果.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    (REPORT / "重画清单.txt").write_text("".join(f"{okey(r)}\t{'；'.join(ver[r][1])}\n" for r in redo), encoding="utf-8")
    print(f"已切 {len(man)}/{total}，要重画 {len(redo)}，要人看 {len(look)}，还没画 {len(miss)}")


# ---------- review：有问题的原图拼成复核图 ----------

def _checker(w, h, s=16):
    yy, xx = np.mgrid[0:h, 0:w]
    v = np.where(((xx // s) + (yy // s)) % 2 == 0, 255, 226).astype(np.uint8)
    return Image.fromarray(np.dstack([v, v, v]))


def cmd_review(args):
    raw = raw_root(args.raw)
    ver = verdicts()
    man = load_manifest()
    ppl = people()
    picks = sorted(r for r, (lv, _n) in ver.items() if lv in (("redo", "look") if not args.level else (args.level,)))
    if args.kind:
        picks = [r for r in picks if man[r]["kind"] in args.kind]
    out = ROOT / ".test_runs/npc_redesign_review"
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("review_*.jpg"):
        old.unlink()
    font = ImageFont.truetype(FONT, 18)
    per, tw, th = 6, 760, 560
    for n in range(0, len(picks), per):
        sheet = Image.new("RGB", (tw * 2, (th + 46) * ((len(picks[n:n + per]) + 1) // 2)), (250, 248, 240))
        dr = ImageDraw.Draw(sheet)
        for i, rel in enumerate(picks[n:n + per]):
            arr, _bg, _left = key(raw / rel)
            im = Image.fromarray(arr)
            im.thumbnail((tw - 10, th - 6), Image.LANCZOS)
            x, y = (i % 2) * tw, (i // 2) * (th + 46)
            bg = _checker(im.width, im.height)
            bg.paste(im, (0, 0), im)
            sheet.paste(bg, (x + 5, y + 44))
            lv, notes = ver[rel]
            dr.text((x + 6, y + 2), f"{'【重画】' if lv == 'redo' else '【看】'}{okey(rel)}  {ppl[man[rel]['fid']]['name']}", fill=(0, 0, 0), font=font)
            dr.text((x + 6, y + 22), "；".join(notes)[:60], fill=(150, 30, 30), font=font)
        sheet.save(out / f"review_{n // per + 1:02d}.jpg", quality=80)
    print(f"{len(picks)} 张，复核图在 {out}")


def cmd_dirs(args):
    """朝向复核图：每人一块，上排是走路图四行的第一帧（应该依次朝下、朝上、朝左、朝右），下排是跑步图的。默认看春装，--ver 看别的版本。"""
    ppl = people()
    out = ROOT / ".test_runs/npc_redesign_review"
    out.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(FONT, 18)
    ver = args.ver or "spring"
    names = ("walk.png", "run.png") if ver == "spring" else (f"walk_{ver}.png", f"run_{ver}.png")
    ids = list(ppl)
    bw, bh = CELL[0] * 4, CELL[1] * 2 + 24
    for n in range(0, len(ids), 18):
        part = ids[n:n + 18]
        sheet = _checker(bw * 6, bh * ((len(part) + 5) // 6))
        dr = ImageDraw.Draw(sheet)
        for i, fid in enumerate(part):
            x, y = (i % 6) * bw, (i // 6) * bh
            dr.rectangle((x, y, x + bw - 1, y + 22), fill=(250, 248, 240))
            dr.text((x + 4, y), ppl[fid]["name"], fill=(0, 0, 0), font=font)
            for j, name in enumerate(names):
                im = _open(STAGE / fid / name)
                if im is None or isinstance(im, str):
                    continue
                for r in range(4):
                    cell = im.crop((0, r * CELL[1], CELL[0], (r + 1) * CELL[1]))
                    sheet.paste(cell, (x + r * CELL[0], y + 24 + j * CELL[1]), cell)
        sheet.save(out / f"dirs_{ver}_{n // 18 + 1}.jpg", quality=82)
    print(f"朝向复核图在 {out}")


def cmd_versions(_args):
    """版本一致性复核图：每人一行，7 个版本的普通表情加 7 个版本的小人正面，看是不是同一个人、衣服对不对。"""
    ppl = people()
    out = ROOT / ".test_runs/npc_redesign_review"
    out.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(FONT, 16)
    vers = ["spring"] + VERS
    ids = list(ppl)
    rh, fw, sw, left = 100, 104, 70, 96
    for n in range(0, len(ids), 18):
        part = ids[n:n + 18]
        sheet = Image.new("RGB", (left + 7 * fw + 12 + 7 * sw, 22 + rh * len(part)), (250, 248, 240))
        dr = ImageDraw.Draw(sheet)
        for i, v in enumerate(vers):
            dr.text((left + i * fw + 20, 2), VER_CN[v], fill=(90, 80, 70), font=font)
            dr.text((left + 7 * fw + 12 + i * sw + 8, 2), VER_CN[v][:2], fill=(90, 80, 70), font=font)
        for r, fid in enumerate(part):
            y = 22 + r * rh
            dr.text((2, y + 38), ppl[fid]["name"], fill=(0, 0, 0), font=font)
            for i, v in enumerate(vers):
                _put(sheet, _open(STAGE / fid / ("portrait_normal.png" if v == "spring" else f"portrait_{v}_normal.png")), left + i * fw, y + 2, fw, rh - 4)
                _put(sheet, _front(STAGE / fid / _walk_name(v), 0.7), left + 7 * fw + 12 + i * sw, y + 2, sw, rh - 4)
        sheet.save(out / f"versions_{n // 18 + 1}.jpg", quality=82)
    print(f"版本一致性复核图在 {out}")


# ---------- compare：旧形象 → 新形象 ----------

_BLOCKED = None


def blocked():
    """要重画的原图切出来的暂存文件（村民/文件名）：对比图里不显示，换图时不用。"""
    global _BLOCKED
    if _BLOCKED is None:
        man = load_manifest()
        _BLOCKED = {f"{man[rel]['fid']}/{n}" for rel, (lv, _n) in verdicts().items() if lv == "redo" for n in outputs(man[rel]["kind"], man[rel]["ver"])}
    return _BLOCKED


def _open(path):
    if path.parent.parent == STAGE and f"{path.parent.name}/{path.name}" in blocked():
        return "redo"
    return Image.open(path).convert("RGBA") if path.exists() else None


def _fit(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)


def _front(path, scale=1.0):
    """走路图第一格（朝下站立）。"""
    im = _open(path)
    if im is None or isinstance(im, str):
        return im
    im = im.crop((0, 0, CELL[0], CELL[1]))
    return im.resize((round(CELL[0] * scale), round(CELL[1] * scale)), Image.LANCZOS) if scale != 1.0 else im


def _put(sheet, im, x, y, w, h):
    """把图放进 (x, y, w, h) 的格子里，底边对齐、水平居中；没有图画一个灰框写“未画”。"""
    if im is None or isinstance(im, str):
        dr = ImageDraw.Draw(sheet)
        text, color = ("未画", (160, 155, 145)) if im is None else ("要重画", (190, 60, 50))
        dr.rectangle((x + 4, y + 4, x + w - 4, y + h - 4), outline=(190, 185, 175) if im is None else color)
        dr.text((x + w // 2 - 8 * len(text), y + h // 2 - 10), text, fill=color, font=ImageFont.truetype(FONT, 16))
        return
    if im.height > h or im.width > w:
        k = min(h / im.height, w / im.width)
        im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    sheet.paste(im, (x + (w - im.width) // 2, y + h - im.height), im)


def _walk_name(v):
    return "walk.png" if v == "spring" else f"walk_{v}.png"


def person_sheet(fid, info):
    """一个人一张：上面旧形象、下面新形象；立绘、6 种表情、各版本半身像、各版本走路正面一帧。"""
    f_big, f_mid, f_small = ImageFont.truetype(FONT, 34), ImageFont.truetype(FONT, 22), ImageFont.truetype(FONT, 16)
    old, new = ASSETS / fid, STAGE / fid
    W = 1640
    OH, PH = 300, 150          # 立绘高、表情高
    old_h = 40 + OH + 26
    new_h = 40 + OH + 26 + 30 + PH + 26 + 30 + 170 + 26
    sheet = Image.new("RGB", (W, 70 + old_h + 16 + new_h + 16), (247, 243, 233))
    dr = ImageDraw.Draw(sheet)
    dr.text((20, 14), f"{info['name']}　旧形象 → 新形象" + ("（可结婚）" if info["dating"] else ""), fill=(40, 30, 20), font=f_big)

    def band(y, h, title, color):
        dr.rectangle((10, y, W - 10, y + h), fill=color, outline=(200, 190, 170))
        dr.text((20, y + 6), title, fill=(60, 40, 20), font=f_mid)

    def label(x, y, w, text):
        tw = dr.textlength(text, font=f_small)
        dr.text((x + (w - tw) / 2, y), text, fill=(90, 80, 70), font=f_small)

    # 旧：立绘 6 套 + 春装 6 表情 + 四季走路
    y = 70
    band(y, old_h, "旧（游戏里现在的）", (238, 232, 218))
    ow = 118
    for i, v in enumerate(["spring"] + VERS[:5]):
        _put(sheet, _open(old / f"outfit_{v}.png"), 20 + i * ow, y + 40, ow, OH)
        label(20 + i * ow, y + 40 + OH + 2, ow, VER_CN[v])
    px = 20 + 6 * ow + 16
    for i, f in enumerate(FACES):
        _put(sheet, _open(old / f"portrait_{f}.png"), px + (i % 3) * 150, y + 40 + (i // 3) * 152, 150, 148)
    wx = W - 24 - 4 * 104
    for i, v in enumerate(["spring"] + VERS[:3]):
        _put(sheet, _front(old / _walk_name(v), 1.25), wx + i * 104, y + 40 + 70, 104, 160)
        label(wx + i * 104, y + 40 + 234, 104, VER_CN[v] + "小人")
    # 新：立绘 7 套 / 春装 6 表情 + 各版本普通表情 / 各版本走路
    y += old_h + 16
    band(y, new_h, "新", (232, 240, 226))
    ow = 150
    for i, v in enumerate(["spring"] + VERS):
        _put(sheet, _open(new / f"outfit_{v}.png"), 20 + i * ow, y + 40, ow, OH)
        label(20 + i * ow, y + 40 + OH + 2, ow, VER_CN[v])
    wx = 20 + 7 * ow + 20
    dr.text((wx, y + 40), "地图小人（正面一帧）", fill=(60, 40, 20), font=f_small)
    for i, v in enumerate(["spring"] + VERS):
        cx, cy = wx + (i % 4) * 130, y + 64 + (i // 4) * 168
        _put(sheet, _front(new / _walk_name(v), 1.25), cx, cy, 130, 140)
        label(cx, cy + 142, 130, VER_CN[v])
    y2 = y + 40 + OH + 26
    dr.text((20, y2 + 4), "春装 6 种表情", fill=(60, 40, 20), font=f_small)
    for i, f in enumerate(FACES):
        _put(sheet, _open(new / f"portrait_{f}.png"), 20 + i * 170, y2 + 30, 170, PH)
        label(20 + i * 170, y2 + 30 + PH + 2, 170, FACE_CN[i])
    y3 = y2 + 30 + PH + 26
    dr.text((20, y3 + 4), "各季节、节日的对话半身像（普通表情）", fill=(60, 40, 20), font=f_small)
    for i, v in enumerate(["spring"] + VERS):
        name = "portrait_normal.png" if v == "spring" else f"portrait_{v}_normal.png"
        _put(sheet, _open(new / name), 20 + i * 170, y3 + 30, 170, 170 - 4)
        label(20 + i * 170, y3 + 30 + 170, 170, VER_CN[v])
    return sheet


def overview_cell(fid, info, w, h):
    f_name, f_small = ImageFont.truetype(FONT, 24), ImageFont.truetype(FONT, 15)
    cell = Image.new("RGB", (w, h), (247, 243, 233))
    dr = ImageDraw.Draw(cell)
    dr.rectangle((2, 2, w - 3, h - 3), outline=(200, 190, 170))
    dr.text((12, 8), info["name"], fill=(40, 30, 20), font=f_name)
    old, new = ASSETS / fid, STAGE / fid
    _put(cell, _open(old / "outfit_spring.png"), 8, 44, 120, 300)
    dr.text((128, 180), "→", fill=(120, 90, 50), font=f_name)
    _put(cell, _open(new / "outfit_spring.png"), 150, 44, 130, 300)
    _put(cell, _open(old / "portrait_normal.png"), 290, 44, 130, 130)
    dr.text((422, 96), "→", fill=(120, 90, 50), font=f_name)
    _put(cell, _open(new / "portrait_normal.png"), 446, 44, 140, 130)
    for i, v in enumerate(["spring"] + VERS[:3]):
        _put(cell, _front(old / _walk_name(v), 0.72), 290 + i * 74, 184, 74, 76)
        _put(cell, _front(new / _walk_name(v), 0.72), 290 + i * 74, 262, 74, 76)
        tw = dr.textlength(VER_CN[v], font=f_small)
        dr.text((290 + i * 74 + (74 - tw) / 2, 340), VER_CN[v], fill=(90, 80, 70), font=f_small)
    dr.text((8, 346), "旧立绘", fill=(90, 80, 70), font=f_small)
    dr.text((170, 346), "新立绘", fill=(90, 80, 70), font=f_small)
    return cell


def cmd_compare(args):
    ppl = people()
    REPORT.mkdir(parents=True, exist_ok=True)
    (REPORT / "人物").mkdir(exist_ok=True)
    ids = [f for f in ppl if not args.only or f in args.only]
    for n, fid in enumerate(ids, 1):
        person_sheet(fid, ppl[fid]).save(REPORT / "人物" / f"{n:02d}_{ppl[fid]['name']}.jpg", quality=88)
    if not args.only:
        cw, ch, f_title = 600, 368, ImageFont.truetype(FONT, 26)
        allp = list(ppl)
        for k in range(0, len(allp), 9):
            part = allp[k:k + 9]
            sheet = Image.new("RGB", (cw * 3, 48 + ch * 3), (247, 243, 233))
            ImageDraw.Draw(sheet).text((14, 8), f"村民新旧形象总览 {k // 9 + 1}/{(len(allp) + 8) // 9}（每人：立绘、对话半身像、春夏秋冬地图小人，上旧下新）", fill=(40, 30, 20), font=f_title)
            for i, fid in enumerate(part):
                sheet.paste(overview_cell(fid, ppl[fid], cw, ch), ((i % 3) * cw, 48 + (i // 3) * ch))
            sheet.save(REPORT / f"总览_{k // 9 + 1}.jpg", quality=88)
    print(f"对比图 {len(ids)} 人，存 {REPORT}")


# ---------- install：换进游戏 ----------

def install_plan(include_flagged=False, only=None):
    """换进游戏的计划（不动文件）。每人：copy 要复制的文件名、remove 要删掉的旧文件名、notes 提醒；skipped 是整个人先不换的和原因。
    规则：
    - 春装全身、春版 6 张表情、春装走路和跑步是“基本一套”，有一张没画或没过检查，这个人整个先不换（免得新头像配旧小人）。
    - 季节、节日的图过了检查才换。夏秋冬的走路和跑步要成对；这一季新图不能用时，把游戏里旧形象的 walk_<季>.png、run_<季>.png 删掉，
      游戏会自动退回新春装（character_art.gd），不会一到夏天变回旧形象。
    - 节日（浴衣、新年、百鬼夜行）只有走路没有跑步，过了检查才放；游戏里现在没有节日图，没放的节日退回当季衣服。
      百鬼夜行的全身、表情、走路都取 hyakki_v2/ 的新扮相（11-11 改），旧的秋装加纸面具版不再用。
    - 动作表 poses.png 新图不能用时保留旧的并提醒；专属道具动作 props.png 这次没重画，保留旧的并提醒。"""
    ppl, ver, man = people(), verdicts(), load_manifest()
    usable = {}  # 村民 → 可用的文件名
    for rel, (lv, _n) in ver.items():
        if lv == "ok" or (lv == "look" and include_flagged):
            usable.setdefault(man[rel]["fid"], set()).update(man[rel].get("outputs", []))
    plan, skipped = {}, {}
    for fid in ppl:
        if only and fid not in only:
            continue
        src, dst = STAGE / fid, ASSETS / fid
        ok = {n for n in usable.get(fid, set()) if (src / n).exists()}
        if (src / "outfit_spring.png").exists():
            ok.add("outfit_spring.png")
        core = ["outfit_spring.png", "walk.png", "run.png"] + [f"portrait_{f}.png" for f in FACES]
        lack = [n for n in core if n not in ok]
        if lack:
            skipped[fid] = "基本一套还缺或没过检查：" + "、".join(lack)
            continue
        copy, remove, notes = set(ok), [], []
        for v in VERS[:3]:
            w, r = f"walk_{v}.png", f"run_{v}.png"
            if not (w in ok and r in ok):
                copy -= {w, r}
                remove += [n for n in (w, r) if (dst / n).exists()]
                notes.append(f"{VER_CN[v]}天的走路跑步新图还不能用，先穿新春装")
        if "poses.png" not in ok:
            notes.append("动作表还是旧形象")
        if (dst / "props.png").exists():
            notes.append("专属道具动作还是旧形象（这次没重画）")
        plan[fid] = {"copy": sorted(copy), "remove": remove, "notes": notes}
    return plan, skipped


def cmd_install(args):
    ppl = people()
    plan, skipped = install_plan(args.include_flagged, args.only)
    replace = add = removed = 0
    lines = []
    for fid, p in plan.items():
        src, dst = STAGE / fid, ASSETS / fid
        for n in p["copy"]:
            exists = (dst / n).exists()
            replace += exists
            add += not exists
            if args.apply:
                dst.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src / n, dst / n)
        for n in p["remove"]:
            removed += 1
            if args.apply:
                for q in (dst / n, dst / (n + ".import")):
                    if q.exists():
                        q.unlink()
        if p["notes"] or p["remove"]:
            lines.append(f"- {ppl[fid]['name']}：" + "；".join(p["notes"]))
    for fid, why in skipped.items():
        lines.append(f"- 【整个人先不换】{ppl[fid]['name']}：{why}")
    head = ("已" if args.apply else "将") + f"换 {len(plan)} 人：替换 {replace} 个、新增 {add} 个文件，删掉旧季节小人图 {removed} 个；先不换的 {len(skipped)} 人。"
    text = "\n".join([head] + lines)
    print(text if args.verbose or args.apply else head + "（加 --verbose 看每个人的提醒）")
    REPORT.mkdir(parents=True, exist_ok=True)
    (REPORT / ("换图记录.md" if args.apply else "换图预览.md")).write_text("# 换进游戏" + ("记录" if args.apply else "预览（还没执行）") + "\n\n" + text + "\n", encoding="utf-8")
    if args.apply:
        print("接着做：1）Godot 无界面导入一次（--headless --path . --import），用 git status 看有没有改到别处；2）跑 character_art、clear_farm_ui、story_presentation、villager_presentation 四组测试。")
    else:
        print("只是预览，没有动任何文件；加 --apply 才真的复制。")


def main():
    ap = argparse.ArgumentParser(description="村民形象重设计新图：切图、检查、对比、换进游戏")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("process"); p.add_argument("--raw"); p.add_argument("--force", action="store_true"); p.add_argument("--only", nargs="*"); p.set_defaults(fn=cmd_process)
    p = sub.add_parser("report"); p.set_defaults(fn=cmd_report)
    p = sub.add_parser("review"); p.add_argument("--raw"); p.add_argument("--level"); p.add_argument("--kind", nargs="*"); p.set_defaults(fn=cmd_review)
    p = sub.add_parser("dirs"); p.add_argument("--ver"); p.set_defaults(fn=cmd_dirs)
    p = sub.add_parser("versions"); p.set_defaults(fn=cmd_versions)
    p = sub.add_parser("compare"); p.add_argument("--only", nargs="*"); p.set_defaults(fn=cmd_compare)
    p = sub.add_parser("install"); p.add_argument("--apply", action="store_true"); p.add_argument("--only", nargs="*"); p.add_argument("--include-flagged", action="store_true"); p.add_argument("--verbose", action="store_true"); p.set_defaults(fn=cmd_install)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    args.fn(args)


if __name__ == "__main__":
    main()
