# 钓鱼水花和闪光序列帧（2026-11-11，art_work/fishing_20261111 出图 fi_fx_1～3，主管出图）：
# 每张 3 排 × 6 格，每排一个特效从出现到消失的 6 帧。照斗虫液体飞溅的切法（art_work/battle_art_20261110/process.py 的 do_splash）：
# 品红去底（底色不是纯 #FF00FF，按实际品红度去），每排六格按同一个外框裁（帧在格子里的位置保留，动作连贯），缩一半，横排成一条，
# 存 assets/minigames/fishing/fx/<编号>.png，帧大小和锚点写 fx.json（ui/components/fishing_fx.gd 读）。
# 锚点（帧内像素）：落水、咬钩、出水是第 1 帧那一圈水面的重心（浮漂所在的水面）；涟漪、试探涟漪、两种闪光是外框中心；
# 挣扎溅水、水珠甩落是第 1 帧最左端的中间（水从这里往右甩出去，游戏里按方向左右翻）。
# 用法：uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/fishing/process_fx.py [原图目录]
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
RAW = os.path.join(ROOT, "art_work", "fishing_20261111", "raw")
OUT = os.path.join(ROOT, "assets", "minigames", "fishing", "fx")
SCALE = 0.5
SHEETS = {"fi_fx_1.png": ["plop", "ripple", "nibble"], "fi_fx_2.png": ["bite", "thrash", "burst"], "fi_fx_3.png": ["sparkle", "sparkle_rare", "drops"]}
WATER_LINE = ["plop", "bite", "burst"]
CENTER = ["ripple", "nibble", "sparkle", "sparkle_rare"]
FLING = ["thrash", "drops"]


def key_magenta(rgb, full=255.0):
    """品红底 → RGBA（同 art_work/battle_art_20261110/process.py）。"""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    m = np.minimum(r, b) - g
    hard = m > 150
    near = ndimage.binary_dilation(hard, iterations=3)
    bg = np.clip((m - 48.0) / (full - 48.0), 0.0, 1.0)
    alpha = np.where(near, 1.0 - bg, 1.0)
    alpha[alpha < 0.06] = 0.0
    alpha[alpha > 0.94] = 1.0
    out = np.zeros(rgb.shape[:2] + (4,), dtype=np.float32)
    a = np.maximum(alpha, 1e-3)[..., None]
    mag = np.array([255.0, 0.0, 255.0], dtype=np.float32)
    edge = (alpha > 0) & (alpha < 1)
    col = rgb.copy()
    col[edge] = np.clip((rgb[edge] - (1.0 - a[edge]) * mag) / a[edge], 0, 255)
    ex = np.minimum(col[..., 0], col[..., 2]) - col[..., 1]
    fix = edge & (ex > 8)
    col[fix, 0] -= ex[fix]
    col[fix, 2] -= ex[fix]
    out[..., :3] = col
    out[..., 3] = alpha * 255.0
    return out


def bbox(alpha):
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def resize(rgba, w, h):
    # 预乘透明再缩，边上不发黑
    a = rgba[..., 3:4] / 255.0
    pre = np.concatenate([rgba[..., :3] * a, rgba[..., 3:4]], axis=-1)
    im = Image.fromarray(np.clip(pre, 0, 255).astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS)
    arr = np.asarray(im).astype(np.float32)
    al = np.maximum(arr[..., 3:4] / 255.0, 1e-3)
    arr[..., :3] = np.where(arr[..., 3:4] > 0, np.clip(arr[..., :3] / al, 0, 255), 0)
    return arr


def do_sheet(path, rows, meta):
    rgb = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
    m = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]
    full = float(np.percentile(m[m > 150], 40))
    rgba = key_magenta(rgb, full)
    solid = rgba[..., 3] > 100
    rgba[~ndimage.binary_dilation(solid, iterations=4), 3] = 0.0
    h, w = rgba.shape[:2]
    cw, ch = w / 6.0, h / 3.0
    for r, name in enumerate(rows):
        cells = [rgba[int(round(r * ch)):int(round((r + 1) * ch)), int(round(c * cw)):int(round((c + 1) * cw))] for c in range(6)]
        boxes = [bbox(c[..., 3]) for c in cells]
        if any(b is None for b in boxes):
            print("  %s 第 %d 排有空格，跳过" % (os.path.basename(path), r + 1))
            continue
        x0 = max(0, min(b[0] for b in boxes) - 4)
        y0 = max(0, min(b[1] for b in boxes) - 4)
        x1 = max(b[2] for b in boxes) + 4
        y1 = max(b[3] for b in boxes) + 4
        frames = [np.pad(c, ((0, max(0, y1 - c.shape[0])), (0, max(0, x1 - c.shape[1])), (0, 0)))[y0:y1, x0:x1] for c in cells]
        if name in WATER_LINE:
            a = cells[0][..., 3]
            ys, xs = np.nonzero(a > 16)
            wt = a[ys, xs]
            anchor = (float((xs * wt).sum() / wt.sum()) - x0, float((ys * wt).sum() / wt.sum()) - y0)
        elif name in FLING:
            b = boxes[0]
            anchor = (b[0] - x0, (b[1] + b[3]) / 2.0 - y0)
        else:
            anchor = ((x1 - x0) / 2.0, (y1 - y0) / 2.0)
        fh, fw = frames[0].shape[:2]
        sw, sh = int(round(fw * SCALE)), int(round(fh * SCALE))
        strip = np.concatenate([resize(fr, sw, sh) for fr in frames], axis=1)
        os.makedirs(OUT, exist_ok=True)
        Image.fromarray(np.clip(strip, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
        meta[name] = {"frames": 6, "size": [sw, sh], "anchor": [round(anchor[0] * SCALE, 1), round(anchor[1] * SCALE, 1)]}
        print("  %s：每帧 %d×%d，锚点 %s" % (name, sw, sh, meta[name]["anchor"]))


def main():
    raw = sys.argv[1] if len(sys.argv) > 1 else RAW
    path = os.path.join(OUT, "fx.json")
    meta = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}
    for f, rows in SHEETS.items():
        p = os.path.join(raw, f)
        if not os.path.exists(p):
            print("没有 " + p)
            continue
        print(f)
        do_sheet(p, rows, meta)
    with open(path, "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=1)


main()
