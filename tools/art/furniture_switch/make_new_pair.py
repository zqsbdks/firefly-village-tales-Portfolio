"""新摆设的“点着／熄着”一对（2026-11-16 火把、篝火）：两张 GPT 原图（同画布）去品红底，按两张合起来的包围盒切成同画布母版，
再缩成地图版（每格 64 源像素）和背包图标（128×128，用点着那张）。
用法：uv run --offline --with pillow --with numpy python tools/art/furniture_switch/make_new_pair.py <点着原图> <熄着原图> <输出前缀> <地图版宽或高: w64 / h96>
输出：<前缀>_master.png、<前缀>_master_off.png、<前缀>_map.png、<前缀>_map_off.png、<前缀>_icon.png
"""
import sys
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit("/", 1)[0].rsplit("\\", 1)[0])
from make_switch_art import unmagenta, bbox, premul_resize


def save(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(path)


on_raw, off_raw, prefix, spec = sys.argv[1:5]
on = unmagenta(Image.open(on_raw)); off = unmagenta(Image.open(off_raw))
a = bbox(on[..., 3], 0.1); b = bbox(off[..., 3], 0.1)
x0, y0, x1, y1 = max(0, min(a[0], b[0]) - 4), max(0, min(a[1], b[1]) - 4), max(a[2], b[2]) + 4, max(a[3], b[3]) + 4
on, off = on[y0:y1, x0:x1], off[y0:y1, x0:x1]
on[..., 3] = np.where(on[..., 3] < 0.04, 0, on[..., 3]); off[..., 3] = np.where(off[..., 3] < 0.04, 0, off[..., 3])
save(on, prefix + "_master.png"); save(off, prefix + "_master_off.png")
w, h = on.shape[1], on.shape[0]
if spec.startswith("w"): size = (int(spec[1:]), round(h * int(spec[1:]) / w))
else: size = (round(w * int(spec[1:]) / h), int(spec[1:]))
save(premul_resize(on, size), prefix + "_map.png"); save(premul_resize(off, size), prefix + "_map_off.png")
k = 116 / max(w, h)
ic = premul_resize(on, (max(1, round(w * k)), max(1, round(h * k))))
icon = np.zeros((128, 128, 4), np.float32)
oy, ox = (128 - ic.shape[0]) // 2, (128 - ic.shape[1]) // 2
icon[oy:oy + ic.shape[0], ox:ox + ic.shape[1]] = ic
save(icon, prefix + "_icon.png")
print("ok", prefix, "map", size)
