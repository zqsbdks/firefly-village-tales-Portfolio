# 流萤商店街地面过渡遮罩（2026-11-22 主管验收：土路、沙岸、广场、河岸的边是一格一格的直角阶梯）。
# 读布局 JSON 的每格地面，写两张图给 ground_smooth.gdshader：
#   ground_raw.png    每格一像素：R = 路面（土路、沙、菜地、石板），G = 石板，B = 水，A = 不画（桥和桥头一圈）；
#                     着色器按格心双线性取，正好等于地面图块按四角插值画出来的形状（用来判断底下现在画的是什么）
#   ground_smooth.png 每格 4 像素：同样三种地面先放大再高斯模糊（sigma 0.45 格），着色器取 0.5 等高线就是圆滑的有机曲线
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/shop_street_smooth.py [图编号]
#       不给图编号是 shop_street；别的图（户外改版，见 docs/gameplay/户外改版做法.md）出到 assets/map_<图编号>/
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
MAP = sys.argv[1] if len(sys.argv) > 1 else "shop_street"
d = json.loads((ROOT / f"tools/art/map_grid/layouts/{MAP}.json").read_text(encoding="utf-8"))
W, H = d["size"]
codes = d["codes"]
road = np.zeros((H, W), np.float32); stone = np.zeros_like(road); water = np.zeros_like(road); skip = np.zeros_like(road)
for y, row in enumerate(d["rows"]):
    for x, c in enumerate(row):
        g = codes[c]["ground"]
        if g in ("dirt", "soil", "stone"): road[y, x] = 1
        if g == "stone": stone[y, x] = 1
        if g in ("river", "pond", "sea"): water[y, x] = 1
        if c == "B": skip[y, x] = 1
skip[:] = 0   # 2026-11-22 第四轮：过渡层画在地面节点里、在桥下面，不会盖住桥；原来排除桥和桥边一圈，桥头露出一格一格的台阶和直岸
out = ROOT / f"assets/map_{MAP}"
out.mkdir(parents=True, exist_ok=True)
raw = np.dstack([road, stone, water, skip]) * 255
Image.fromarray(raw.astype(np.uint8), "RGBA").save(out / "ground_raw.png")
K = 4
big = [np.kron(a, np.ones((K, K), np.float32)) for a in (road, stone, water)]
# 宽的地方模糊得开一点（sigma 0.8 格，斜着一格一格的台阶边能消成顺滑曲线）；一格宽的细条（2×2 开运算去不掉的部分）
# 只用 sigma 0.4，免得模糊后低于 0.5 整条消失。两者取大。（2026-11-22 第三轮：主管指出土路上沿、桥头沙地还是台阶形）
def smooth(a, b):
    wide = ndimage.binary_opening(a > 0.5, structure=np.ones((2, 2))).astype(np.float32)
    thin = np.clip(a - wide, 0, 1)
    wb = np.kron(wide, np.ones((K, K), np.float32))
    tb = np.kron(thin, np.ones((K, K), np.float32))
    return np.maximum(ndimage.gaussian_filter(wb, sigma=0.8 * K, mode="nearest"), ndimage.gaussian_filter(np.maximum(tb, wb), sigma=0.4 * K, mode="nearest") * (ndimage.gaussian_filter(tb, sigma=0.6 * K) > 0.05))
sm = [smooth(a, b) for a, b in zip((road, stone, water), big)]
Image.fromarray((np.dstack(sm) * 255).clip(0, 255).astype(np.uint8), "RGB").save(out / "ground_smooth.png")
print("遮罩", W, H)
