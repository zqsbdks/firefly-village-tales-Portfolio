# 海浪泡沫图处理（2026-11-16）：Codex 画的品红底泡沫图（art_work/sea_foam_20261116/raw/）→ assets/map_world/sea/。
# 去品红底；和自己错开半张交叉混合成四方连续；形状边缘做成渐变（alpha 是“泡沫浓度”，海面着色器 sea_surface.gdshader
# 按阈值截出浪头花边：阈值高只剩泡沫团中心，阈值低连成一片）；颜色往外扩一圈，免得截边时露品红。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_format/prepare_sea_foam.py
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "art_work/sea_foam_20261116/raw"
OUT = ROOT / "assets/map_world/sea"
# 源图 → 成品、成品边长（游戏里一张铺多少世界单位见着色器：密泡沫 64、花边和小泡 96，都是每单位 4 像素）、边缘渐变半径
JOBS = [("foam_dense_2.png", "foam_dense.png", 256, 5.0), ("foam_lace_2.png", "foam_lace.png", 384, 2.5),
        ("foam_bubbles_1.png", "foam_bubbles.png", 384, 1.5)]


def key(im):
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # 品红：红蓝高、绿低。泡沫是白到浅青，绿通道高。
    alpha = np.clip((g - 0.25) / 0.35, 0.0, 1.0)
    return a, alpha


def seamless(arr):
    h, w = arr.shape[:2]
    shifted = np.roll(np.roll(arr, h // 2, axis=0), w // 2, axis=1)
    yy, xx = np.mgrid[0:h, 0:w]
    ex = np.minimum(xx, w - 1 - xx) / (w / 2)
    ey = np.minimum(yy, h - 1 - yy) / (h / 2)
    wedge = np.clip(1.0 - np.minimum(ex, ey) / 0.35, 0.0, 1.0)  # 边上一圈用错开的那张
    wedge = wedge * wedge * (3 - 2 * wedge)
    if arr.ndim == 3:
        wedge = wedge[..., None]
    return arr * (1 - wedge) + shifted * wedge


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for src, dst, size, soft in JOBS:
        rgb, alpha = key(Image.open(RAW / src))
        alpha = seamless(alpha)
        rgb = seamless(rgb)
        # 只取实心泡沫（alpha>0.9）的颜色，边上和品红混过的像素一律用周围实心泡沫的颜色补（不然截边时露粉边）
        solid = (alpha > 0.9).astype(np.float32)
        prem = rgb * solid[..., None]
        blur = lambda x: np.asarray(Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(12))).astype(np.float32) / 255.0
        fill = np.stack([blur(prem[..., i]) for i in range(3)], -1) / np.maximum(blur(solid)[..., None], 1e-3)
        fill = np.where(blur(solid)[..., None] > 0.01, fill, 1.0)
        rgb = np.where(solid[..., None] > 0.5, rgb, np.clip(fill, 0, 1))
        # 缩到成品大小，再把形状边缘做成渐变（平铺着模糊：先拼 3×3）
        a_img = Image.fromarray((alpha * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
        tiled = Image.new("L", (size * 3, size * 3))
        for i in range(3):
            for j in range(3):
                tiled.paste(a_img, (i * size, j * size))
        a_soft = np.asarray(tiled.filter(ImageFilter.GaussianBlur(soft)).crop((size, size, size * 2, size * 2))).astype(np.float32) / 255.0
        # 渐变拉开：原来是泡沫的地方 0.5 以上，越往中心越接近 1
        a_out = np.clip(a_soft * 1.15, 0, 1)
        c = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
        out = np.dstack([np.asarray(c), (a_out * 255).astype(np.uint8)])
        Image.fromarray(out, "RGBA").save(OUT / dst)
        print(dst, size, "覆盖", round(float((a_out > 0.5).mean()), 3))


main()
