# 北阶试做第二关：把 ChatGPT 画的北池石岸（so_t4_north_pond_spring.png）对到北池的实际水格上（2026-11-22）。
# 网页画的池子比参考图大、形状更圆，不能直接用：按极坐标逐个方向对齐——以池心为原点，每个方向上把画里石岸的外沿
# 对到“参考图水面边往外 0.25 格”（盖石在陆地一侧、岸面和浅水带在水里），沿径向保持石岸厚度。只做几何对齐和切图，不画新东西。
# 对齐后按每格 64 像素存 assets/map_shop_street/spring/north_pond_bank.png（覆盖格 x49～60、y11～18，左上角是格 (49,11)），
# 这是北池专用的一套（只在原位置成立），通用的 16 态石岸件以后从这张里抽。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/samples/pond_bank_fit.py <参考图.npy>
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "art_work/shop_street_outdoor_20261122"))
from cut import unmagenta  # noqa: E402

G = 128                                     # 参考图每格像素
inside = np.load(sys.argv[1])               # 参考图的水面（H×W，格 x49～60、y11～18）
H, W = inside.shape
draw = unmagenta(np.array(Image.open(ROOT / "art_work/shop_street_outdoor_20261122/raw/so_t4_north_pond_spring.png").convert("RGB")))
ring = draw[..., 3] > 128
# 画里的池心：石岸围起来的品红内部（含画面中心的那块）
lab, n = ndimage.label(~ring)
mid = lab[draw.shape[0] // 2, draw.shape[1] // 2]
interior = lab == mid
dcy, dcx = ndimage.center_of_mass(interior)
gcy, gcx = ndimage.center_of_mass(inside)
N = 2048
th = np.linspace(0, 2 * np.pi, N, endpoint=False)


def ray_profile(mask, cy, cx, last=True, maxr=900):
    """每个方向上 mask 为真的最远（last）或最近（not last）半径。"""
    rs = np.arange(0, maxr, 0.5)
    out = np.zeros(N)
    for i, t in enumerate(th):
        ys = cy + rs * np.sin(t)
        xs = cx + rs * np.cos(t)
        ok = (ys >= 0) & (ys < mask.shape[0] - 1) & (xs >= 0) & (xs < mask.shape[1] - 1)
        v = np.zeros_like(rs, bool)
        v[ok] = mask[ys[ok].astype(int), xs[ok].astype(int)]
        idx = np.where(v)[0]
        out[i] = rs[idx[-1]] if len(idx) and last else (rs[idx[0]] if len(idx) else 0)
    return ndimage.median_filter(out, size=9, mode="wrap")


r_out_draw = ray_profile(ring, dcy, dcx, last=True)          # 画里石岸外沿
r_water = ray_profile(inside, gcy, gcx, last=True)           # 参考图水面边
COPING = 0.25 * G
S = 0.9                                                      # 画里 1 像素 = 输出 1/S 像素（画的池子比参考图大一圈）
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
dy, dx = yy - gcy, xx - gcx
r = np.hypot(dx, dy)
t = np.mod(np.arctan2(dy, dx), 2 * np.pi)
k = (t / (2 * np.pi) * N).astype(int) % N
target_out = r_water[k] + COPING
rd = r_out_draw[k] - (target_out - r) / S                     # 对应画里的半径
sy = dcy + rd * np.sin(t)
sx = dcx + rd * np.cos(t)
out = np.zeros((H, W, 4), np.float32)
for c in range(4):
    out[..., c] = ndimage.map_coordinates(draw[..., c].astype(np.float32), [sy, sx], order=1, mode="constant", cval=0)
out[r > target_out + 1] = 0
img = Image.fromarray(out.clip(0, 255).astype(np.uint8))
img = img.resize((W // 2, H // 2), Image.LANCZOS)            # 每格 64
dst = ROOT / "assets/map_shop_street/spring/north_pond_bank.png"
img.save(dst)
# 自查：水面边上有没有漏（参考图水面边那一圈，对齐后都应该被石岸盖住）
edge = inside & ~ndimage.binary_erosion(inside, iterations=3)
covered = (out[..., 3] > 128)[edge].mean()
grass_inside = (inside & ~ndimage.binary_dilation(out[..., 3] > 128, iterations=0))
print(f"北池石岸对好了 {dst.name} {img.size}；水面边被石岸盖住 {covered*100:.1f}%")
