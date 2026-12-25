# 北阶试做第二关：北池石岸的布局参考图（2026-11-22）。商店街北池的水格（布局 x51～58、y13～17，pond/river 两种都算水），
# 按地面图块的拼法（显示格错半格，岸线从格边正中穿过，凸角是半格半径的四分之一圆）画成蓝色水面；台下地面是品红。
# 画布 1536×1024，每格 128 像素，画 x49～60、y11～19（12×8 格），左上角对齐画布 (0,0)。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/samples/pond_guide.py <输出.png>
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[4]
d = json.loads((ROOT / "tools/art/map_grid/layouts/shop_street.json").read_text(encoding="utf-8"))
X0, Y0, NX, NY = 49, 11, 12, 8
G = 128
water = np.zeros((NY, NX), bool)
for y in range(NY):
    for x in range(NX):
        c = d["rows"][Y0 + y][X0 + x]
        water[y, x] = d["codes"][c]["ground"] in ("pond", "river")
# 水面：显示格（四个角是四个数据格的格心）按四角的水/陆画——直边过格边正中、凸角四分之一圆（同 make_shore_tiles.py 的几何）
H, W = NY * G, NX * G
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
cx, cy = xx / G - 0.5, yy / G - 0.5                     # 以格心为整数点
ix, iy = np.floor(cx).astype(int), np.floor(cy).astype(int)
fx, fy = cx - ix, cy - iy
def wat(i, j):
    i = np.clip(i, 0, NX - 1); j = np.clip(j, 0, NY - 1)
    return water[j, i]
tl, tr, bl, br = wat(ix, iy), wat(ix + 1, iy), wat(ix, iy + 1), wat(ix + 1, iy + 1)
n = tl.astype(int) + tr + bl + br
inside = np.zeros((H, W), bool)
R = 0.5
for name, cxx, cyy, m in [("tl", 0, 0, tl), ("tr", 1, 0, tr), ("bl", 0, 1, bl), ("br", 1, 1, br)]:
    dist = np.hypot(fx - cxx, fy - cyy)
    inside |= (n == 1) & m & (dist < R)
    inside |= (n == 3) & ~m & (dist >= R)               # 三个角是水：陆地是那个角的四分之一圆
inside |= n == 4
two = n == 2
horiz = two & (tl == tr)                                # 上两个或下两个是水：直边在中线
vert = two & (tl == bl)
inside |= horiz & ((tl & (fy < 0.5)) | (bl & (fy >= 0.5)))
inside |= vert & ((tl & (fx < 0.5)) | (tr & (fx >= 0.5)))
diag = two & ~horiz & ~vert                             # 对角两个水：两段四分之一圆
for cxx, cyy, m in [(0, 0, tl), (1, 0, tr), (0, 1, bl), (1, 1, br)]:
    inside |= diag & m & (np.hypot(fx - cxx, fy - cyy) < R)
img = np.zeros((1024, 1536, 3), np.uint8)
img[...] = (255, 0, 255)
sub = img[:H, :W]
sub[inside] = (70, 150, 210)
im = Image.fromarray(img)
dr = ImageDraw.Draw(im)
for x in range(0, W + 1, G):
    dr.line([x, 0, x, H], fill=(60, 60, 60), width=2)
for y in range(0, H + 1, G):
    dr.line([0, y, W, y], fill=(60, 60, 60), width=2)
out = Path(sys.argv[1] if len(sys.argv) > 1 else "pond_guide.png")
im.save(out)
np.save(out.with_suffix(".npy"), inside)
print("北池参考图好了", out, "水格", int(water.sum()))
