# -*- coding: utf-8 -*-
"""姿势表和斜物体重画的切图（2026-11-12，美术会话）。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/slice_pose_oblique_1112.py [oblique pose]

oblique：art_work/oblique_fix_20261112/raw/ 的 7 张 → 替换原文件。原画布大小、锚点都不变（锚点都在底边正中），
  新图等比缩到放得进原画布、底边居中；储物箱、加工机器的背包图标也从新图缩（128×128，主体 112）。
pose：art_work/sit_onsen_20261112/raw/ 的 4 张姿势表（2 行 × 4 格）→ 每人一张 pose.png（768×128，8 格每格 96×128，顺序
  坐椅子朝下、坐椅子朝上、坐椅子朝右、躺着、跪坐朝下、跪坐朝上、泡汤、空），主角按标记色拆成 pose_body/top/bottom/shoes 四层。
  比例：按头宽和这个人走路图站立帧的头宽对齐；坐、跪的格脚底对齐走路图的脚底线；躺着的头放在格子正中；泡汤的水面线在 y=112。
  对位点写进 assets/characters/pose_anchors.json（格子内坐标，像素）：
    seat 坐椅子屁股底边（三格同一个高度，从朝右那格量）；feet 脚底线；ground 跪坐着地线；head 躺着的头中心；water 泡汤水面线。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_audit_art as A  # noqa: E402

ROOT = Path(A.ROOT)
FW, FH = 96, 128


# ---------- 公用 ----------
def runs(mask_1d, min_gap):
    """一维不透明投影里的连续段（间隔小于 min_gap 的连在一起）。"""
    idx = np.nonzero(mask_1d)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] <= min_gap:
            out[-1][1] = i
        else:
            out.append([i, i])
    return out


def split_row(im, n):
    """一行里从左到右切出 n 件：按列投影分段，段太多就把间隔最小的相邻两段并起来。"""
    a = np.asarray(im)[..., 3] > 20
    segs = runs(a.any(0), 6)
    segs = [s for s in segs if a[:, s[0]:s[1] + 1].sum() > 300]
    while len(segs) > n:
        gaps = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
        i = int(np.argmin(gaps))
        segs[i:i + 2] = [[segs[i][0], segs[i + 1][1]]]
    assert len(segs) == n, (len(segs), n)
    out = []
    for x0, x1 in segs:
        piece = im.crop((x0, 0, x1 + 1, im.height))
        out.append(piece.crop(piece.getchannel("A").getbbox()))
    return out


def split_rows(im, rows):
    a = np.asarray(im)[..., 3] > 20
    segs = runs(a.any(1), 20)
    segs = [s for s in segs if s[1] - s[0] > 40]
    assert len(segs) == rows, segs
    return [im.crop((0, y0, im.width, y1 + 1)) for y0, y1 in segs]


def fit(piece, size, inner=None):
    """等比缩进 size（或 inner 那么大的框），底边居中。"""
    w, h = inner or size
    k = min(w / piece.width, h / piece.height)
    q = A.scale(piece, k)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(q, ((size[0] - q.width) // 2, size[1] - q.height - (size[1] - h) // 2 if inner else size[1] - q.height))
    return canvas


def icon(piece):
    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    k = min(112 / piece.width, 112 / piece.height)
    q = A.scale(piece, k)
    canvas.alpha_composite(q, ((128 - q.width) // 2, (128 - q.height) // 2))
    return canvas


def replace(piece, rel):
    size = Image.open(ROOT / rel).size
    A.save(fit(piece, size), rel)


# ---------- 斜物体 ----------
def oblique():
    raw = ROOT / "art_work/oblique_fix_20261112/raw"
    sheets = json.loads((ROOT / "art_work/oblique_fix_20261112/sheets.json").read_text(encoding="utf-8"))
    where = {}
    for d in ("assets/map_interior/npc", "assets/map_world/spring", "assets/map_village_c/spring"):
        for p in (ROOT / d).glob("*.png"):
            where[p.stem] = p.relative_to(ROOT).as_posix()
    for file, entries in sheets.items():
        im = A.keyed(raw / file)
        if file == "of_machine.png":
            pieces = [p for row in split_rows(im, 2) for p in split_row(row, 3)]
        else:
            pieces = split_row(im, len(entries))
        for e, piece in zip(entries, pieces):
            old = e["old"]
            if old.startswith("equip_"):
                replace(piece, "assets/items/placed/%s_map.png" % old)
                A.save(icon(piece), "assets/items/placed/%s_icon.png" % old)
            elif old.startswith("machine_"):
                replace(piece, "assets/items/machine/%s.png" % old)
                if old.endswith("_1_map_empty"):
                    A.save(icon(piece), "assets/items/machine/%s_icon.png" % old[:-len("_map_empty")])
            else:
                replace(piece, where[old])


# ---------- 姿势表 ----------
SLOTS = ["chair_down", "chair_up", "chair_side", "lie", "kneel_down", "kneel_up", "bath", "empty"]
WHO = {"so_pose_hero_m.png": "protagonist", "so_pose_hero_f.png": "protagonist_female",
       "so_pose_hanai.png": "hanai_shogo", "so_pose_suzu.png": "kashiwagi_suzu"}
MARK = {"top": 192.0, "bottom": 255.0, "shoes": 224.0}  # 标记色（#00C040、#0050FF、#E00000）最亮那个通道


def head_width(im):
    a = np.asarray(im)[..., 3] > 40
    ys = np.nonzero(a.any(1))[0]
    h = ys[-1] - ys[0]
    # 头顶往下 8%～25% 这一段的平均宽度（只量到头，不会量到肩膀）
    band = a[ys[0] + int(h * 0.08):ys[0] + max(int(h * 0.08) + 1, int(h * 0.25))]
    return float(band.sum(1).mean())


def walk_frame(who):
    d = ROOT / "assets/characters" / who
    if (d / "walk_body.png").exists():
        f = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        for layer in ("body", "bottom", "shoes", "top"):
            f.alpha_composite(Image.open(d / ("walk_%s.png" % layer)).convert("RGBA").crop((0, 0, FW, FH)))
    else:
        f = Image.open(d / "walk.png").convert("RGBA").crop((0, 0, FW, FH))
    x0, y0, x1, y1 = f.getchannel("A").getbbox()
    return head_width(f), y1, (x0 + x1) / 2


def clean_bath(im):
    """泡汤格去掉多画的粉色热气和水面（水面由游戏画）。"""
    a = np.asarray(im).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    pink = (r > 200) & (b > 200) & (g < 215) & (b - g > 25)
    water = (b > 190) & (g > 170) & (r < 200) & (b > r + 25)
    a[..., 3] = np.where(pink | water, 0, a[..., 3])
    # 只留最大的一块（人）：去掉热气剩下的描边圈和水面碎线
    keep = largest(a[..., 3] > 40)
    a[..., 3] = np.where(keep, a[..., 3], 0)
    # 在浴巾下沿截平：最下面一行“白色占这一行一半以上”的地方
    # 只在身体下半部找（头顶也搭着白毛巾）
    ys = np.nonzero(keep.any(1))[0]
    mid = int(ys[0] + (ys[-1] - ys[0]) * 0.55)
    white = (r > 225) & (g > 225) & (b > 225) & keep
    rows = [y for y in range(mid, ys[-1] + 1) if white[y].sum() > max(1, keep[y].sum()) * 0.5]
    if rows:
        a[rows[-1] + 1:, :, 3] = 0
    # 肩膀以下只留肩宽以内，去掉两边的水面碎线
    xs = np.nonzero(keep[mid])[0]
    if len(xs):
        a[mid:, :xs[0], 3] = 0
        a[mid:, xs[-1] + 1:, 3] = 0
    out = Image.fromarray(a.astype(np.uint8), "RGBA")
    return out.crop(out.getchannel("A").getbbox())


def largest(mask):
    """四连通里最大的一块。"""
    h, w = mask.shape
    lab = np.zeros(mask.shape, np.int32)
    best, best_n, cur = 0, 0, 0
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        cur += 1
        stack, n = [(y0, x0)], 0
        lab[y0, x0] = cur
        while stack:
            y, x = stack.pop()
            n += 1
            for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = cur
                    stack.append((yy, xx))
        if n > best_n:
            best, best_n = cur, n
    return lab == best


def cells(im):
    w, h = im.width // 4, im.height // 2
    out = []
    for r in range(2):
        for c in range(4):
            cell = im.crop((c * w, r * h, (c + 1) * w, (r + 1) * h))
            box = cell.getchannel("A").getbbox()
            out.append(cell.crop(box) if box else None)
    return out


def split_layers(frame):
    """主角标记色拆层：绿上衣、蓝裤子、红鞋（只在下三分之一）；标记色层转成灰度，其余进 body。"""
    a = np.asarray(frame).astype(np.float64)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    ys = np.nonzero(al.any(1))[0] if al.any() else np.array([0, FH])
    lower = np.zeros_like(al, bool)
    if len(ys):
        lower[int(ys[0] + (ys[-1] - ys[0]) * 0.62):] = True
    masks = {"top": (g > r + 30) & (g > b + 20),
             "bottom": (b > r + 40) & (b > g + 20),
             "shoes": (r > g + 80) & (r > b + 80) & lower}
    layers = {}
    taken = np.zeros_like(al, bool)
    for name, m in masks.items():
        m = m & (al > 0) & ~taken
        taken |= m
        v = np.clip(np.maximum(np.maximum(r, g), b) / MARK[name] * 235.0, 0, 255)
        layer = np.zeros_like(a)
        layer[..., 0] = layer[..., 1] = layer[..., 2] = v
        layer[..., 3] = np.where(m, al, 0)
        layers[name] = layer
    body = a.copy()
    body[..., 3] = np.where(taken, 0, al)
    layers["body"] = body
    return {k: Image.fromarray(v.round().astype(np.uint8), "RGBA") for k, v in layers.items()}


def pose():
    raw = ROOT / "art_work/sit_onsen_20261112/raw"
    anchors_path = ROOT / "assets/characters/pose_anchors.json"
    anchors = json.loads(anchors_path.read_text(encoding="utf-8")) if anchors_path.exists() else {}
    for file, who in WHO.items():
        im = A.keyed(raw / file)
        cs = cells(im)
        if cs[6] is not None:
            cs[6] = clean_bath(cs[6])
        walk_head, feet_y, cx = walk_frame(who)
        ks = [walk_head / head_width(c) for c in cs if c is not None]
        k_body = float(np.median([walk_head / head_width(cs[i]) for i in (0, 1, 2, 4, 5)]))
        sheet = Image.new("RGBA", (FW * 8, FH), (0, 0, 0, 0))
        info = {}
        seat_drop = None
        for i, (slot, c) in enumerate(zip(SLOTS, cs)):
            if c is None or slot == "empty":
                continue
            k = k_body
            if slot in ("lie", "bath"):
                k = float(np.clip(walk_head / head_width(c), k_body * 0.85, k_body * 1.15))
            q = A.scale(c, k)
            if slot == "lie":
                x, y = round(FW / 2 - q.width / 2), round(FH / 2 - q.height / 2)
                info[slot] = {"head": [FW // 2, FH // 2]}
            elif slot == "bath":
                x, y = round(FW / 2 - q.width / 2), 112 - q.height
                info[slot] = {"water": 112}
            else:
                x, y = round(cx - q.width / 2), feet_y - q.height
                info[slot] = {"feet": feet_y} if slot.startswith("chair") else {"ground": feet_y}
                if slot == "chair_side":
                    # 脚在哪边就朝哪边（画的时候有的朝左有的朝右，记下来，另一边由游戏翻转）；屁股在背后那一侧，
                    # 背后 40% 列里最低的不透明点就是屁股底边
                    al = np.asarray(q)[..., 3] > 60
                    ys = np.nonzero(al.any(1))[0]
                    foot_x = np.nonzero(al[ys[-1] - max(2, len(ys) // 12):ys[-1] + 1].any(0))[0].mean()
                    faces = "right" if foot_x > q.width / 2 else "left"
                    n = max(1, int(q.width * 0.4))
                    back = al[:, :n] if faces == "right" else al[:, q.width - n:]
                    seat_drop = q.height - 1 - int(np.nonzero(back.any(1))[0][-1])
                    info[slot]["faces"] = faces
            sheet.alpha_composite(q, (i * FW + max(0, x), max(0, y)))
        for slot in ("chair_down", "chair_up", "chair_side"):
            if slot in info and seat_drop is not None:
                info[slot]["seat"] = [FW // 2, feet_y - seat_drop]
        anchors[who] = {"slots": SLOTS, "frame": [FW, FH], **info}
        d = "assets/characters/%s/" % who
        if who.startswith("protagonist"):
            layers = {n: Image.new("RGBA", sheet.size, (0, 0, 0, 0)) for n in ("body", "top", "bottom", "shoes")}
            for i in range(8):
                frame = sheet.crop((i * FW, 0, (i + 1) * FW, FH))
                for n, layer in split_layers(frame).items():
                    layers[n].alpha_composite(layer, (i * FW, 0))
            for n, layer in layers.items():
                A.save(layer, d + "pose_%s.png" % n)
        else:
            A.save(sheet, d + "pose.png")
        print(who, "比例 %.3f" % k_body, info)
    anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


GROUPS = {"oblique": oblique, "pose": pose}
if __name__ == "__main__":
    for name in (sys.argv[1:] or list(GROUPS)):
        GROUPS[name]()
