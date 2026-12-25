# 木工坊屋顶三花猫的动作帧（2026-11-16）：从 Codex 出的帧表（art_work/house_motion_20261116/raw/cat_sheet_1.png，4 列 × 3 行、品红底）
# 抠掉品红、缩到房子原图的比例（睡着时身长约 83 源像素，和木工坊图上那只一样），每帧同一画布、脚底对齐同一行，
# 存 assets/map_world/ambience/cat_01.png～cat_12.png。帧顺序见 tools/art/map_format/house_motion.gd 的 CAT_FRAMES。
# 用法：uv run --with numpy --with pillow python tools/art/house_motion/cut_cat.py
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "art_work" / "house_motion_20261116" / "raw" / "cat_sheet_1.png"
OUT = ROOT / "assets" / "map_world" / "ambience"
SLEEP_WIDTH = 83.0   # 木工坊图上睡着的猫身长（源像素）
CANVAS = (128, 104)  # 每帧画布（源像素），脚底在 BASE 行
BASE = 98

a = np.array(Image.open(SRC).convert("RGBA")).astype(np.float32)
rgb = a[..., :3]
# 离品红多远：品红 (255,0,255)；绿通道高、红蓝低就是猫
dist = np.sqrt(((rgb - np.array([255.0, 0.0, 255.0])) ** 2).sum(-1))
alpha = np.clip((dist - 60.0) / 80.0, 0.0, 1.0)
# 去品红溢色：半透明边上把红蓝里多出来的品红扣掉
spill = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]
fix = np.clip(spill, 0, None) * (1.0 - alpha)
rgb[..., 0] -= fix
rgb[..., 2] -= fix
H, W = a.shape[:2]
cw, ch = W / 4.0, H / 3.0
cells = []
for r in range(3):
    for c in range(4):
        x0, y0 = int(c * cw), int(r * ch)
        x1, y1 = int((c + 1) * cw), int((r + 1) * ch)
        cells.append((x0, y0, x1, y1))
# 比例按第 1 帧（趴着睡）的身长定
x0, y0, x1, y1 = cells[0]
cols = np.nonzero(alpha[y0:y1, x0:x1].max(0) > 0.5)[0]
scale = SLEEP_WIDTH / float(cols.max() - cols.min() + 1)
OUT.mkdir(parents=True, exist_ok=True)
for i, (x0, y0, x1, y1) in enumerate(cells):
    al = alpha[y0:y1, x0:x1]
    rows = np.nonzero(al.max(1) > 0.5)[0]
    cs = np.nonzero(al.max(0) > 0.5)[0]
    sub = np.dstack([rgb[y0:y1, x0:x1] * al[..., None], al * 255.0])  # 预乘后缩放，边缘不发品红
    img = Image.fromarray(np.clip(sub, 0, 255).astype(np.uint8), "RGBA")
    img = img.crop((0, 0, x1 - x0, rows.max() + 1))
    nw, nh = round(img.width * scale), round(img.height * scale)
    img = img.resize((nw, nh), Image.LANCZOS)
    p = np.array(img).astype(np.float32)
    al2 = p[..., 3:4] / 255.0
    p[..., :3] = np.where(al2 > 0, p[..., :3] / np.maximum(al2, 1e-4), 0)
    img = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8), "RGBA")
    canvas = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    # 格子中线对画布中线，脚底对 BASE
    canvas.alpha_composite(img, (round(CANVAS[0] / 2 - nw / 2), BASE - nh))
    canvas.save(OUT / ("cat_%02d.png" % (i + 1)))
print("scale", round(scale, 4))
