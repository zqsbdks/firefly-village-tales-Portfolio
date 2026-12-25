"""工具七级外形（2026-11-16 用户：七个等级要拉开，不光换颜色）。档案 §11 顺序：普通、铜、锡、铁、银、金、铂。
一套规则，四把工具（和以后的水壶、捕虫网、钓竿）的图标、所有挥动角度图都按它从 1 级图生成：

  金属颜色：每级一条明暗色阶（下面 METAL），按亮度排名把金属像素换过去；
  柄上装饰：沿木柄中轴（主成分方向，靠工具头的一端为 0、柄尾为 1）在固定位置给木柄像素换色：
    铜  铆钉换铜色
    锡  柄中间一道锡箍
    铁  握手处缠深色皮条（斜纹）
    银  柄换深色木、柄尾包银帽
    金  柄上暗红漆、两道金箍、柄尾金帽
    铂  深色木、柄尾铂帽镶青色宝石、工具头和柄相接处一颗宝石
  木柄、描边、斧头红漆以外的颜色都不动；1 级原样。

用法：uv run --offline --with pillow python tools/art/characters/tier_style.py <1级图> <输出前缀> [--icon]
  输出 <前缀>_t2.png … _t7.png（--icon：输出名按物品图标规则，前缀是 tool_XX，写 tool_XX_<级>_icon.png）
"""
import colorsys
import math
import sys
from pathlib import Path

from PIL import Image

# 每级金属色阶：暗 → 亮（四个色标，中间插值）
METAL = {
    2: [(70, 30, 18), (150, 70, 40), (214, 124, 78), (250, 196, 150)],     # 铜
    3: [(62, 70, 84), (122, 136, 152), (176, 190, 204), (226, 236, 244)],  # 锡：灰蓝浅色
    4: [(22, 22, 26), (52, 54, 60), (92, 96, 104), (160, 164, 172)],       # 铁：深铁黑
    5: [(96, 100, 108), (176, 182, 190), (222, 226, 232), (255, 255, 255)],  # 银：亮银
    6: [(110, 66, 10), (200, 140, 30), (244, 198, 64), (255, 240, 170)],   # 金
    7: [(90, 110, 124), (176, 206, 220), (220, 240, 248), (250, 255, 255)],  # 铂：白带淡青
}
GEM = [(20, 90, 110), (40, 200, 220), (180, 250, 255)]
LEATHER = [(58, 34, 22), (96, 58, 36)]
DARK_WOOD = [(46, 26, 16), (92, 54, 30), (138, 86, 48)]
LACQUER = [(60, 14, 12), (120, 30, 24), (170, 60, 46)]


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]


def ramp(stops, u):
    u = max(0.0, min(1.0, u)) * (len(stops) - 1)
    i = min(int(u), len(stops) - 2)
    f = u - i
    return tuple(round(stops[i][k] + (stops[i + 1][k] - stops[i][k]) * f) for k in range(3))


def is_metal(p):
    if p[3] < 160:
        return False
    h, s, v = hsv(p)
    return s < 0.2 and v > 0.3


def is_wood(p):
    if p[3] < 160:
        return False
    h, s, v = hsv(p)
    return 0.04 <= h <= 0.12 and s > 0.45 and v > 0.45


def is_rivet(p):
    if p[3] < 160:
        return False
    h, s, v = hsv(p)
    return 0.12 < h <= 0.17 and s > 0.5 and v > 0.7


def style(im, tier):
    im = im.convert("RGBA")
    if tier == 1:
        return im
    W, H = im.size
    px = im.load()
    pts = [(x, y) for y in range(H) for x in range(W)]
    metal = [q for q in pts if is_metal(px[q])]
    wood = [q for q in pts if is_wood(px[q])]
    out = im.copy()
    o = out.load()
    # 金属换色（按这张图里金属像素的亮度排名）
    order = sorted(metal, key=lambda q: lum(px[q]))
    for k, q in enumerate(order):
        c = ramp(METAL[tier], k / max(1, len(order) - 1))
        o[q] = c + (px[q][3],)
    if tier == 2:
        for q in pts:
            if is_rivet(px[q]):
                v = hsv(px[q])[2]
                o[q] = ramp(METAL[2], v) + (px[q][3],)
    if len(wood) < 10:
        return out
    # 木柄中轴：主成分方向；靠金属重心的一端是 0
    mx = sum(x for x, _ in wood) / len(wood)
    my = sum(y for _, y in wood) / len(wood)
    sxx = sum((x - mx) ** 2 for x, _ in wood)
    syy = sum((y - my) ** 2 for _, y in wood)
    sxy = sum((x - mx) * (y - my) for x, y in wood)
    ang = 0.5 * math.atan2(2 * sxy, sxx - syy)
    ax, ay = math.cos(ang), math.sin(ang)
    proj = [(x - mx) * ax + (y - my) * ay for x, y in wood]
    lo, hi = min(proj), max(proj)
    if metal:
        cx = sum(x for x, _ in metal) / len(metal)
        cy = sum(y for _, y in metal) / len(metal)
        head_hi = (cx - mx) * ax + (cy - my) * ay > 0
    else:
        head_hi = True
    L = max(1.0, hi - lo)

    def s_of(x, y):
        t = ((x - mx) * ax + (y - my) * ay - lo) / L
        return 1 - t if head_hi else t

    def perp(x, y):
        return -(x - mx) * ay + (y - my) * ax

    wv = [hsv(px[q])[2] for q in wood]
    vlo, vhi = min(wv), max(wv)

    def shade(q):
        return (hsv(px[q])[2] - vlo) / max(0.01, vhi - vlo)

    band_w = 0.06
    for q in wood:
        s = s_of(*q)
        u = shade(q)
        c = None
        if tier in (5, 7):
            c = ramp(DARK_WOOD, u)
        if tier == 6:
            c = ramp(LACQUER, u)
        edge = 0.016  # 箍两头的深色边线，缩小后也看得出是一道箍
        if tier == 3 and abs(s - 0.5) < band_w:
            c = (40, 44, 52) if abs(s - 0.5) > band_w - edge else ramp(METAL[3], 0.15 + 0.6 * u)
        if tier == 4 and 0.66 < s < 0.9:
            stripe = int((s * L + perp(*q) * 0.8) / 3.0) % 2
            c = ramp(LEATHER, 0.3 + 0.7 * u) if stripe else ramp(LEATHER, 0.1 * u)
        for b in ((0.4, 0.56) if tier == 6 else ()):
            if abs(s - b) < band_w * 0.8:
                c = (70, 40, 6) if abs(s - b) > band_w * 0.8 - edge else ramp(METAL[6], 0.35 + 0.6 * u)
        if tier >= 5 and s > 0.92:
            c = (30, 32, 36) if s < 0.92 + edge else ramp(METAL[tier], 0.3 + 0.7 * u)
        if c is not None:
            o[q] = c + (px[q][3],)
    if tier == 7:
        # 两颗宝石：柄尾帽中间、工具头和柄相接处
        r = max(1.6, L * 0.035)
        for s0 in (0.965, 0.03):
            cands = [q for q in wood if abs(s_of(*q) - s0) < 0.03]
            if not cands:
                continue
            gx = sum(x for x, _ in cands) / len(cands)
            gy = sum(y for _, y in cands) / len(cands)
            for y in range(int(gy - r - 1), int(gy + r + 2)):
                for x in range(int(gx - r - 1), int(gx + r + 2)):
                    if 0 <= x < W and 0 <= y < H and px[x, y][3] > 160:
                        d = math.hypot(x - gx, y - gy)
                        if d <= r:
                            o[x, y] = ramp(GEM, 1 - d / r * 0.8) + (255,)
                        elif d <= r + 0.9:
                            o[x, y] = (30, 40, 44, 255)
    return out


def main():
    src, prefix = Path(sys.argv[1]), sys.argv[2]
    icon = "--icon" in sys.argv
    im = Image.open(src)
    for t in range(2, 8):
        out = style(im, t)
        path = f"{prefix}_{t}_icon.png" if icon else f"{prefix}_t{t}.png"
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        out.save(path)


if __name__ == "__main__":
    main()
