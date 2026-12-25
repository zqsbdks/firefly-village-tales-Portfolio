# 灯光共用的光斑贴图（2026-11-17，用户：路灯的光一圈一圈、由深变浅看得出断层；灯笼光被裁成长方形）。
# 256×256、白色、透明度按距离 (1-d²)² 平滑衰减，边缘淡到 0；加 ±0.5 级的随机抖动，放大和叠加后不出色带。
# 用法（项目根目录）：uv run --with numpy --with pillow python tools/art/house_motion/make_soft_glow.py
from pathlib import Path

import numpy as np
from PIL import Image

import sys

N = int(sys.argv[1]) if len(sys.argv) > 1 else 256   # 点光源用 128 的那张：python make_soft_glow.py 128
y, x = np.mgrid[0:N, 0:N] + 0.5
d = np.hypot(x - N / 2, y - N / 2) / (N / 2)
a = np.clip(1.0 - d * d, 0.0, 1.0) ** 2
rng = np.random.default_rng(20261117)
a = np.where(a > 0, np.clip(a * 255.0 + rng.random((N, N)) - 0.5, 0, 255), 0).round().astype(np.uint8)
img = np.dstack([np.full((N, N), 255, np.uint8)] * 3 + [a])
out = Path(__file__).resolve().parents[3] / "assets" / "map_world" / "ambience" / ("soft_glow.png" if N == 256 else "soft_glow_%d.png" % N)
Image.fromarray(img, "RGBA").save(out)
print(out)
