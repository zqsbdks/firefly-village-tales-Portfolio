# -*- coding: utf-8 -*-
"""主角动作加帧切图拼层（2026-11-12，美术会话；原图 art_work/hero_motion_20261112/raw/，说明见那里的 README）。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/characters/slice_hero_motion.py
之后再跑 tools/art/characters/split_tool_metal.gd 把工具金属拆成 metal 层。

- 切帧：每张原图按不透明像素的行投影分行、列投影分帧（帧数不对就按等宽切）。
- 比例：头发（深棕色）宽度和现在走路图同方向的站立帧对齐，一张原图用一个比例（各帧中位数）。
- 对位：每行脚底（红鞋最低点）的最低处对到脚底线，各帧相对高度保留（跑步腾空的帧还是离地）；
  横向按上衣（绿色）中心对到格子中线，走路、跑步时身体不会左右晃。
- 拆层：上衣绿、裤子蓝、鞋红（只认人下半部分的红）转成灰度放进 top、bottom、shoes 层，其余进 body（工具也在 body，之后拆 metal）。
- 朝左：由朝右整格左右翻转。
- 输出：work_<工具>_<层>.png 4 行（下、上、左、右）× 8 列、每格 224，脚底线 196；walk/run_<层>.png 4 行 × 8 列、
  carry_<层>.png 4 行 × 6 列，每格 96×128，脚底线和中线照现在的走路图；
  anchors.json 的 walk、run、carry、work_<工具> 重量（每帧头顶，举物是手的最高点），新增 work_<工具>_hit（第 4 帧打中点，下、上、左、右）；
  特效 assets/characters/fx/hit_<工具>.png，1 行 6 帧、每格 96，打中点在 (48,64)。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audit"))
import slice_audit_art as A  # noqa: E402

ROOT = Path(A.ROOT)
RAW = ROOT / "art_work/hero_motion_20261112/raw"
TOOLS = ["hoe", "axe", "pickaxe", "watering_can", "scythe", "net", "rod"]
HEROES = {"m": "protagonist", "f": "protagonist_female"}
ROW_OF = {"down": 0, "up": 1, "left": 2, "right": 3}
MARK = {"top": 192.0, "bottom": 255.0, "shoes": 224.0}


# ---------- 颜色分类 ----------
def masks(a):
    r, g, b, al = (a[..., i].astype(np.int32) for i in range(4))
    op = al > 60
    green = op & (g > r + 30) & (g > b + 20)
    blue = op & (b > r + 40) & (b > g + 20)
    red = op & (r > g + 80) & (r > b + 80)
    hair = op & (r < 175) & (g < 125) & (b < 95) & (r > g + 12) & (g > b) & (r > 60)
    skin = op & (r > 200) & (g > 140) & (b > 100) & (r > g) & (g > b)
    return {"op": op, "green": green, "blue": blue, "red": red, "hair": hair, "skin": skin}


def hair_width(a):
    m = masks(a)["hair"]
    xs = np.nonzero(m.any(0))[0]
    return float(xs[-1] - xs[0] + 1) if len(xs) > 3 else None


# ---------- 现在走路图的基准 ----------
def walk_ref(folder, base=None):
    """base：取基准用的人物图目录（默认现在的 assets/characters/；吃喝动作单独切时用原来 4 帧走路图的备份，站立帧才是站直的）。"""
    d = (base or ROOT / "assets/characters") / folder
    layers = {n: np.asarray(Image.open(d / ("walk_%s.png" % n)).convert("RGBA")) for n in ("body", "top", "bottom", "shoes")}
    ref = {}
    for dname, row in ROW_OF.items():
        cut = lambda a: a[row * 128:(row + 1) * 128, 0:96]
        body = cut(layers["body"])
        shoes = cut(layers["shoes"])[..., 3] > 60
        top = cut(layers["top"])[..., 3] > 60
        ys = np.nonzero(shoes.any(1))[0]
        xs = np.nonzero(top)[1]
        hy = np.nonzero(masks(body)["hair"].any(1))[0]
        ref[dname] = {"hair": hair_width(body), "foot": int(ys[-1]) if len(ys) else 124, "cx": float(xs.mean()) if len(xs) else 48.0,
                      "height": float(ys[-1] - hy[0]) if len(ys) and len(hy) else 110.0,
                      "head": float(np.nonzero(top.any(1))[0][0] - hy[0]) if len(hy) and top.any() else 50.0}
    return ref


# ---------- 切帧 ----------
def runs(v, gap):
    idx = np.nonzero(v)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] <= gap:
            out[-1][1] = i
        else:
            out.append([i, i])
    return out


def split(im, nrows, ncols):
    """返回 [[(帧图, 帧在行里的 x0, y0)…]…]；行图从这一行最上面的不透明像素算起。"""
    a = np.asarray(im)
    op = a[..., 3] > 30
    rs = [r for r in runs(op.any(1), 12) if r[1] - r[0] > 20]
    while len(rs) > nrows:
        gaps = [rs[i + 1][0] - rs[i][1] for i in range(len(rs) - 1)]
        i = int(np.argmin(gaps)); rs[i:i + 2] = [[rs[i][0], rs[i + 1][1]]]
    if len(rs) != nrows:
        h = im.height // nrows
        rs = [[i * h, (i + 1) * h - 1] for i in range(nrows)]
    rows = []
    for y0, y1 in rs:
        row = op[y0:y1 + 1]
        cs = [c for c in runs(row.any(0), 4) if row[:, c[0]:c[1] + 1].sum() > 200]
        while len(cs) > ncols:
            gaps = [cs[i + 1][0] - cs[i][1] for i in range(len(cs) - 1)]
            i = int(np.argmin(gaps)); cs[i:i + 2] = [[cs[i][0], cs[i + 1][1]]]
        if len(cs) != ncols:
            w = im.width // ncols
            cs = [[i * w, (i + 1) * w - 1] for i in range(ncols)]
        frames = []
        for x0, x1 in cs:
            crop = im.crop((x0, y0, x1 + 1, y1 + 1))
            box = crop.getchannel("A").getbbox() or (0, 0, 1, 1)
            frames.append((crop.crop(box), box[0], box[1]))
        rows.append(frames)
    return rows


def place(frames, ref, cell, foot, cx_to, scale=None):
    """一行帧按同一个比例缩、脚底和上衣中心对位，返回每帧 cell 大小的图。"""
    if scale is None:
        ws = [hair_width(np.asarray(f)) for f, _, _ in frames]
        ws = [w for w in ws if w]
        scale = ref["hair"] / float(np.median(ws))
    shoe_bottom = []
    for f, _, y0 in frames:
        red = masks(np.asarray(f))["red"]
        ys = np.nonzero(red.any(1))[0]
        shoe_bottom.append(y0 + (ys[-1] if len(ys) else f.height - 1))
    base = max(shoe_bottom)
    out = []
    for (f, _, y0) in frames:
        q = A.scale(f, scale)
        m = masks(np.asarray(q))
        xs = np.nonzero(m["green"])[1]
        cx = float(xs.mean()) if len(xs) else q.width / 2
        x = round(cx_to - cx)
        y = round(foot - (base - y0) * scale)
        canvas = Image.new("RGBA", cell, (0, 0, 0, 0))
        paste(canvas, q, x, y)
        out.append(canvas)
    return out, scale


def paste(canvas, q, x, y):
    """把 q 贴到 canvas 的 (x, y)，超出画布的部分裁掉。"""
    sx, sy = max(0, -x), max(0, -y)
    w, h = min(q.width - sx, canvas.width - max(0, x)), min(q.height - sy, canvas.height - max(0, y))
    if w > 0 and h > 0:
        canvas.alpha_composite(q.crop((sx, sy, sx + w, sy + h)), (max(0, x), max(0, y)))


def stand_height(f):
    """头顶（头发最高点）到鞋底的高度。"""
    m = masks(np.asarray(f))
    hy, sy = np.nonzero(m["hair"].any(1))[0], np.nonzero(m["red"].any(1))[0]
    return float(sy[-1] - hy[0]) if len(hy) and len(sy) else None


def head_height(f):
    m = masks(np.asarray(f))
    hy, gy = np.nonzero(m["hair"].any(1))[0], np.nonzero(m["green"].any(1))[0]
    return float(gy[0] - hy[0]) if len(hy) and len(gy) and gy[0] > hy[0] else None


def two_rows(rows, ref, cell, foot, cx, standing=False, head=False):
    """原图 2 行 × 4 帧：整张用一个比例，每行各自对脚底（两行原图的行顶不一样高）。
    standing：工具动作第 8 帧“站稳”是站直的，用它头顶到鞋底的高度对走路站立帧（头发宽度会把棕色木柄、竿子算进去）。"""
    h = stand_height(rows[-1][-1][0]) if standing else None
    if h:
        scale = ref["height"] / h
    elif head:
        # 跑步：马尾往两边甩，头发宽度不准；侧跑手臂挡住上衣，头高也不准。用 8 帧里最高那帧（头顶到鞋底）对走路站立高度的 96%
        hs = [stand_height(f) for row in rows for f, _, _ in row]
        scale = ref["height"] * 0.96 / float(max(x for x in hs if x))
    else:
        ws = [hair_width(np.asarray(f)) for row in rows for f, _, _ in row]
        scale = ref["hair"] / float(np.median([w for w in ws if w]))
    out = []
    for row in rows:
        out += place(row, ref, cell, foot, cx, scale)[0]
    return out


def split_layers(frame):
    a = np.asarray(frame).astype(np.float64)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    ys = np.nonzero((al > 0).any(1))[0]
    lower = np.zeros(al.shape, bool)
    if len(ys):
        # 鞋只在最下面三成里找，而且要很纯的红：侧面远侧手臂画暗一档后，暗的皮肤会被当成红鞋
        lower[int(ys[0] + (ys[-1] - ys[0]) * 0.55):] = True
    # 去底残留的品红点
    al = np.where((r > 150) & (b > 150) & (g < 110), 0, al)
    # 原图人物背后偶尔有一圈比品红浅的粉色光晕（皮肤 g 高、白色 g 高，不会误删）
    al = np.where((r > 175) & (b > 175) & (g < 205) & (np.abs(r - b) < 70) & (b > g + 15), 0, al)
    ms = {"top": (g > r + 30) & (g > b + 20), "bottom": (b > r + 40) & (b > g + 20), "shoes": (r > 90) & (r > g * 2.5 + 10) & (r > b * 2.5 + 10) & lower}
    out, taken = {}, np.zeros(al.shape, bool)
    for name, m in ms.items():
        m = m & (al > 0) & ~taken
        taken |= m
        v = np.clip(np.maximum(np.maximum(r, g), b) / MARK[name] * 235.0, 0, 255)
        layer = np.zeros_like(a)
        layer[..., 0] = layer[..., 1] = layer[..., 2] = v
        layer[..., 3] = np.where(m, al, 0)
        out[name] = layer
    body = a.copy()
    body[..., 3] = np.where(taken, 0, al)
    out["body"] = body
    return {k: Image.fromarray(v.round().astype(np.uint8), "RGBA") for k, v in out.items()}


def head_top(frame):
    m = masks(np.asarray(frame))["hair"]
    ys = np.nonzero(m.any(1))[0]
    if not len(ys):
        return [frame.width / 2, 0.0]
    return [float(np.nonzero(m[ys[0]])[0].mean().round()), float(ys[0])]


def top_point(frame):
    op = np.asarray(frame)[..., 3] > 60
    ys = np.nonzero(op.any(1))[0]
    return [float(np.nonzero(op[ys[0]])[0].mean().round()), float(ys[0])]


def tool_point(frame, d, cell, foot):
    m = masks(np.asarray(frame))
    tool = m["op"] & ~(m["green"] | m["blue"] | m["red"] | m["hair"] | m["skin"])
    # 去掉描边细线：要求周围也是工具
    ys, xs = np.nonzero(tool)
    if len(xs) < 20:
        return {"down": [cell[0] / 2, foot + 14], "up": [cell[0] / 2, foot - 40], "right": [cell[0] / 2 + 36, foot - 6]}[d]
    if d == "down":
        i = np.argmax(ys)
    elif d == "right":
        i = np.argmax(xs)
    else:
        return [cell[0] / 2, foot - 40]
    return [float(xs[i]), float(ys[i])]


# ---------- 拼整张 ----------
def mirror_fix(frames):
    """8 帧走跑的朝下、朝上：第 i+4 帧应该是第 i 帧换另一条腿（左右镜像）。原图后 4 帧更像“原样”（同一条腿迈两遍）时，
    用前 4 帧脖子以下左右翻转、头照原样拼成后 4 帧（头发刘海、马尾不跟着翻）。返回 (帧, 是否改了)。"""
    if len(frames) != 8:
        return frames, False
    def legs(f):
        a = np.asarray(f).astype(np.float64)
        m = masks(a.astype(np.uint8))
        return (m["blue"] | m["red"]).astype(np.float64)
    same = mirror = 0.0
    for i in range(4):
        x, y = legs(frames[i]), legs(frames[i + 4])
        same += np.abs(x - y).mean()
        mirror += np.abs(x[:, ::-1] - y).mean()
    if mirror <= same:
        return frames, False
    out = frames[:4]
    for i in range(4):
        f = frames[i]
        g = masks(np.asarray(f))["green"]
        gy = np.nonzero(g.any(1))[0]
        neck = int(gy[0]) if len(gy) else f.height // 3
        flipped = f.transpose(Image.FLIP_LEFT_RIGHT)
        new = Image.new("RGBA", f.size, (0, 0, 0, 0))
        new.alpha_composite(flipped.crop((0, neck, f.width, f.height)), (0, neck))
        new.alpha_composite(f.crop((0, 0, f.width, neck)), (0, 0))
        out.append(new)
    return out, True


def save_sheet(folder, name, rows, cell, mirror=True):
    """rows: {方向: [帧图…]}，补朝左，拆层存盘，返回 4 行帧图。mirror=False 不做朝下朝上的镜像修正（原图腿已经交替对了时用；
    镜像修正把脖子以下翻过去，女主角的马尾会被翻到另一边、横着戳出来，2026-11-14 第四版走路看到）。"""
    rows = dict(rows)
    if name in ("walk", "run") and mirror:
        for d in ("down", "up"):
            rows[d], fixed = mirror_fix(rows[d])
            if fixed:
                print("  %s %s %s：后 4 帧和前 4 帧是同一条腿，改成前 4 帧镜像" % (folder, name, d))
    rows["left"] = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in rows["right"]]
    n = len(rows["down"])
    sheets = {k: Image.new("RGBA", (cell[0] * n, cell[1] * 4), (0, 0, 0, 0)) for k in ("body", "top", "bottom", "shoes")}
    order = []
    for d in ("down", "up", "left", "right"):
        for i, f in enumerate(rows[d]):
            for k, layer in split_layers(f).items():
                sheets[k].alpha_composite(layer, (i * cell[0], ROW_OF[d] * cell[1]))
        order.append(rows[d])
    for k, im in sheets.items():
        A.save(im, "assets/characters/%s/%s_%s.png" % (folder, name, k))
    return order


def fx():
    im = A.keyed(RAW / "hm_fx.png")
    a = np.asarray(im).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    pink = (r > 180) & (b > 150) & (b - g > 20) & (r - g > 40)
    a[..., 3] = np.where(pink, 0, a[..., 3])
    im = Image.fromarray(a.astype(np.uint8), "RGBA")
    op = a[..., 3] > 30
    rs = [x for x in runs(op.any(1), 10) if x[1] - x[0] > 8]
    while len(rs) > 5:
        gaps = [rs[i + 1][0] - rs[i][1] for i in range(len(rs) - 1)]
        i = int(np.argmin(gaps)); rs[i:i + 2] = [[rs[i][0], rs[i + 1][1]]]
    assert len(rs) == 5, rs
    w = im.width / 6
    for tool, (y0, y1) in zip(["hoe", "axe", "pickaxe", "watering_can", "scythe"], rs):
        cells = [im.crop((round(i * w), y0, round((i + 1) * w), y1 + 1)) for i in range(6)]
        # 打中点：第 1 帧最下面的不透明点那一行、格子中线
        first = np.asarray(cells[0])[..., 3] > 30
        ys = np.nonzero(first.any(1))[0]
        ay = float(ys[-1]) if len(ys) else (y1 - y0) * 0.7
        ax = w / 2
        k = 10.0
        for c in cells:
            o = np.asarray(c)[..., 3] > 30
            yy, xx = np.nonzero(o)
            if len(xx):
                k = min(k, 44 / max(1, np.abs(xx - ax).max()), 60 / max(1, ay - yy.min()), 30 / max(1, yy.max() - ay))
        strip = Image.new("RGBA", (96 * 6, 96), (0, 0, 0, 0))
        for i, c in enumerate(cells):
            q = A.scale(c, k)
            cell = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
            paste(cell, q, round(48 - ax * k), round(64 - ay * k))
            strip.alpha_composite(cell, (i * 96, 0))
        A.save(strip, "assets/characters/fx/hit_%s.png" % tool)


def main():
    for g, folder in HEROES.items():
        ref = walk_ref(folder)
        anchors_path = ROOT / "assets/characters" / folder / "anchors.json"
        anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
        wcell, wfoot, wcx = (96, 128), ref["down"]["foot"], ref["down"]["cx"]
        for name in ("walk", "run"):
            rows = {}
            for d in ("down", "right", "up"):
                # 重画的（hm_<walk|run>2_<男女>_<方向>.png）到了就用重画的
                # 第三轮（hm_<walk|run>3_*）> 第二轮（*2_*）> 第一版
                cands = [RAW / ("hm_%s%s_%s_%s.png" % (name, v, g, d)) for v in ("3", "2", "")]
                src = next((p for p in cands if p.exists()), cands[-1])
                rows[d] = two_rows(split(A.keyed(src), 2, 4), ref[d], wcell, wfoot, wcx, head=name == "run")
            order = save_sheet(folder, name, rows, wcell)
            anchors[name] = [head_top(f) for row in order for f in row]
        carry = split(A.keyed(RAW / ("hm_carry_%s.png" % g)), 3, 6)
        rows = {}
        for d, frames in zip(("down", "right", "up"), carry):
            rows[d], _ = place(frames, ref[d], wcell, wfoot, wcx)
        order = save_sheet(folder, "carry", rows, wcell)
        anchors["carry"] = [top_point(f) for row in order for f in row]
        for tool in TOOLS:
            rows = {}
            for d in ("down", "right", "up"):
                rows[d] = two_rows(split(A.keyed(RAW / ("hm_%s_%s_%s.png" % (tool, g, d))), 2, 4), ref[d], (224, 224), 196, 112, standing=True)
            hit = {d: tool_point(rows[d][4], d, (224, 224), 196) for d in ("down", "right", "up")}
            order = save_sheet(folder, "work_" + tool, rows, (224, 224))
            anchors["work_" + tool] = [head_top(f) for row in order for f in row]
            anchors["work_%s_hit" % tool] = [hit["down"], hit["up"], [224 - hit["right"][0], hit["right"][1]], hit["right"]]
        anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(folder, "done")
    fx()


# ---------- 吃、喝（2026-11-13） ----------
def cyan_mask(img):
    a = np.asarray(img).astype(np.int32)
    return (a[..., 3] > 60) & (a[..., 1] > 170) & (a[..., 2] > 170) & (a[..., 0] < 140)


def fill_cyan(img, m):
    """青色记号点用周围一圈不是青色的不透明像素的平均色补上（手的肤色），游戏会在这里画食物。"""
    a = np.asarray(img).astype(np.float64).copy()
    ys, xs = np.nonzero(m)
    if not len(xs):
        return img
    y0, y1, x0, x1 = max(0, ys.min() - 4), min(a.shape[0], ys.max() + 5), max(0, xs.min() - 4), min(a.shape[1], xs.max() + 5)
    ring = np.zeros(m.shape, bool)
    ring[y0:y1, x0:x1] = True
    ring &= ~m & (a[..., 3] > 200)
    if ring.any():
        a[m, :3] = a[ring, :3].mean(0)
    else:
        a[m, 3] = 0
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def eat_drink(base=ROOT / ".test_runs/hero_backup"):
    """hm_<eat|drink>_<男女>.png（2 行 × 4 帧，只画朝下）→ work_<eat|drink>_<层>.png（每格 224，4 行都放这一行），
    anchors.json 的 work_<eat|drink>（每帧头顶）和 work_<eat|drink>_hand（每帧青色记号点的中心，没有点的帧是空数组）。
    比例按第 1 帧（站直、拿着东西）的头顶到鞋底对原来 4 帧走路图的站立帧，和工具动作一样。"""
    for g, folder in HEROES.items():
        ref = walk_ref(folder, base)["down"]
        anchors_path = ROOT / "assets/characters" / folder / "anchors.json"
        anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
        for kind in ("eat", "drink"):
            src = RAW / ("hm_%s_%s.png" % (kind, g))
            if not src.exists():
                continue
            frames = two_rows(split(A.keyed(src), 2, 4), ref, (224, 224), 196, 112, standing=True)
            hands, clean = [], []
            for f in frames:
                m = cyan_mask(f)
                if m.sum() >= 6:
                    ys, xs = np.nonzero(m)
                    hands.append([round(float(xs.mean()), 1), round(float(ys.mean()), 1)])
                    f = fill_cyan(f, m)
                else:
                    hands.append([])
                clean.append(f)
            rows = {"down": clean, "up": clean, "right": clean}
            order = save_sheet(folder, "work_" + kind, rows, (224, 224))
            anchors["work_" + kind] = [head_top(f) for row in order for f in row]
            anchors["work_%s_hand" % kind] = hands
            print(folder, kind, "手的位置", hands)
        anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


## “走”重画（2026-11-14，用户：走路像在跑步；原图 art_work/hero_walk4_20261114/raw/hw4_walk_<男女>_<方向>.png）：
## 只重切 walk_<层>.png 和 anchors.json 的 walk，跑、举物、工具动作都不动。用法：... slice_hero_motion.py walk4
def walk4():
    raw4 = ROOT / "art_work/hero_walk4_20261114/raw"
    for g, folder in HEROES.items():
        ref = walk_ref(folder)
        anchors_path = ROOT / "assets/characters" / folder / "anchors.json"
        anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
        wcell, wfoot, wcx = (96, 128), ref["down"]["foot"], ref["down"]["cx"]
        rows = {}
        for d in ("down", "right", "up"):
            rows[d] = two_rows(split(A.keyed(raw4 / ("hw4_walk_%s_%s.png" % (g, d))), 2, 4), ref[d], wcell, wfoot, wcx)
        order = save_sheet(folder, "walk", rows, wcell, mirror=False)  # 这版原图腿已交替对了，不做镜像修正（会把马尾翻到另一边）
        anchors["walk"] = [head_top(f) for row in order for f in row]
        anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(folder, "walk4 done")


## 走路第五版、镰刀重做（2026-11-14，用户：走路照 NPC 的走；镰刀割草挥舞的动作要重做；原图 art_work/hero_motion_20261114/raw/）：
## 只重切 walk_<层>.png 和 work_scythe_<层>.png，更新 anchors 的 walk、work_scythe、work_scythe_hit。
## 之后要跑 split_tool_metal.gd -- scythe 把镰刀刀刃拆进 metal 层。用法：... slice_hero_motion.py hm5
def hm5():
    raw5 = ROOT / "art_work/hero_motion_20261114/raw"
    for g, folder in HEROES.items():
        ref = walk_ref(folder)
        anchors_path = ROOT / "assets/characters" / folder / "anchors.json"
        anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
        wcell, wfoot, wcx = (96, 128), ref["down"]["foot"], ref["down"]["cx"]
        rows = {}
        for d in ("down", "right", "up"):
            rows[d] = two_rows(split(A.keyed(raw5 / ("hm5_walk_%s_%s.png" % (g, d))), 2, 4), ref[d], wcell, wfoot, wcx)
        # 男主角朝下的原图前后两半迈的是同一条腿，用镜像修正（头发左右差不多）；女主角原图腿已交替对了，不修（会把马尾翻到另一边）
        order = save_sheet(folder, "walk", rows, wcell, mirror=(g == "m"))
        anchors["walk"] = [head_top(f) for row in order for f in row]
        rows = {}
        for d in ("down", "right", "up"):
            rows[d] = two_rows(split(A.keyed(raw5 / ("hm5_scythe_%s_%s.png" % (g, d))), 2, 4), ref[d], (224, 224), 196, 112, standing=True)
        hit = {d: tool_point(rows[d][4], d, (224, 224), 196) for d in ("down", "right", "up")}
        order = save_sheet(folder, "work_scythe", rows, (224, 224))
        anchors["work_scythe"] = [head_top(f) for row in order for f in row]
        anchors["work_scythe_hit"] = [hit["down"], hit["up"], [224 - hit["right"][0], hit["right"][1]], hit["right"]]
        anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(folder, "hm5 done", "镰刀打中点", anchors["work_scythe_hit"])


## 镰刀第三版（2026-11-14，用户：像星露谷那样快速往前一划；原图 art_work/hero_scythe_20261114/raw/hs6_scythe_<男女>_<方向>.png）：
## 只重切 work_scythe_<层>.png 和 anchors 的 work_scythe、work_scythe_hit。之后跑 split_tool_metal.gd -- scythe。用法：... slice_hero_motion.py hs6
def hs6(batch: str = "hero_scythe_20261114", prefix: str = "hs6"):
    raw6 = ROOT / "art_work" / batch / "raw"
    for g, folder in HEROES.items():
        ref = walk_ref(folder)
        anchors_path = ROOT / "assets/characters" / folder / "anchors.json"
        anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
        rows = {}
        for d in ("down", "right", "up"):
            rows[d] = two_rows(split(A.keyed(raw6 / ("%s_scythe_%s_%s.png" % (prefix, g, d))), 2, 4), ref[d], (224, 224), 196, 112, standing=True)
        hit = {d: tool_point(rows[d][4], d, (224, 224), 196) for d in ("down", "right", "up")}
        order = save_sheet(folder, "work_scythe", rows, (224, 224))
        anchors["work_scythe"] = [head_top(f) for row in order for f in row]
        anchors["work_scythe_hit"] = [hit["down"], hit["up"], [224 - hit["right"][0], hit["right"][1]], hit["right"]]
        anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(folder, prefix, "done", "镰刀打中点", anchors["work_scythe_hit"])


if __name__ == "__main__":
    if "hs7" in sys.argv[1:]:
        # 镰刀第四版（2026-11-14，用户：镰刀太小像小刀，改单手大弯刀）：切法同 hs6，原图 art_work/hero_scythe2_20261114/raw/
        # 第一轮 hs7 镰刀只大了一点，同一对话再要“整把放大约 1.6 倍”的 hs7b 才换上（默认切 hs7b）。
        hs6("hero_scythe2_20261114", "hs7" if "first" in sys.argv[1:] else "hs7b")
    elif "hs6" in sys.argv[1:]:
        hs6()
    elif "hm5" in sys.argv[1:]:
        hm5()
    elif "walk4" in sys.argv[1:]:
        walk4()
    elif "eat" in sys.argv[1:]:
        eat_drink()
    else:
        main()
