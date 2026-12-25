"""工具五级外形（2026-11-16 用户定五级：普通、铜、铁、金、铂，要一级比一级华丽、游戏大小下一眼分清）。
一套规则，从 1 级图生成 2～5 级；图里只画实体，铂的光晕和闪光拖尾由游戏里程序叠加。

  1 普通：原样（素铁、原木柄）。
  2 铜  ：铜色金属，铆钉铜色，柄中间一道铜箍。
  3 铁  ：深钢色，铁件往外加厚 1～2 像素，刃口（离木柄最远的一圈金属边）一道亮刃线，握手处缠深色斜纹皮条。
  4 金  ：金色金属带波浪浮雕纹、细小白色闪点，木柄刷暗红漆，两道金箍、柄尾金帽。
  5 铂  ：白铂带淡青，金属上刻发光的青色细纹，深色木柄，柄尾铂帽镶青宝石、接柄处一颗青宝石。
斧头的红漆保留（不是金属、不是木头的颜色都不动）。

用法：uv run --offline --with pillow python tools/art/characters/tier5.py <1级图> <输出前缀> [--icon]
  输出 <前缀>_t2.png … _t5.png；--icon 时输出 <前缀>_<级>_icon.png
"""
import colorsys
import math
import sys
from pathlib import Path

from PIL import Image

METAL = {
    2: [(70, 30, 18), (150, 70, 40), (214, 124, 78), (250, 196, 150)],      # 铜
    3: [(18, 20, 26), (44, 48, 58), (80, 86, 98), (140, 148, 162)],         # 铁：深钢
    4: [(110, 66, 10), (200, 140, 30), (244, 198, 64), (255, 240, 170)],    # 金
    5: [(120, 150, 165), (196, 226, 236), (232, 248, 252), (255, 255, 255)],  # 铂
}
GEM = [(20, 90, 110), (40, 200, 220), (190, 252, 255)]
LEATHER = [(50, 30, 20), (98, 60, 38)]
DARK_WOOD = [(46, 26, 16), (92, 54, 30), (138, 86, 48)]
LACQUER = [(60, 14, 12), (118, 28, 22), (168, 58, 44)]
OUTLINE = (34, 30, 30)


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


def neighbors(x, y):
    return ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))


def style(im, tier):
    im = im.convert("RGBA")
    if tier == 1:
        return im
    W, H = im.size
    k = max(1.0, max(W, H) / 128.0)  # 按图大小放大花纹、加厚的尺寸
    px = im.load()
    pts = [(x, y) for y in range(H) for x in range(W)]
    metal = {q for q in pts if is_metal(px[q])}
    wood = [q for q in pts if is_wood(px[q])]
    out = im.copy()
    o = out.load()

    # 木柄中轴（主成分），靠金属一端 s=0
    axis = None
    if len(wood) >= 10:
        mx = sum(x for x, _ in wood) / len(wood)
        my = sum(y for _, y in wood) / len(wood)
        sxx = sum((x - mx) ** 2 for x, _ in wood)
        syy = sum((y - my) ** 2 for _, y in wood)
        sxy = sum((x - mx) * (y - my) for x, y in wood)
        a = 0.5 * math.atan2(2 * sxy, sxx - syy)
        ax, ay = math.cos(a), math.sin(a)
        proj = [(x - mx) * ax + (y - my) * ay for x, y in wood]
        lo, hi = min(proj), max(proj)
        if metal:
            cx = sum(x for x, _ in metal) / len(metal)
            cy = sum(y for _, y in metal) / len(metal)
            head_hi = (cx - mx) * ax + (cy - my) * ay > 0
        else:
            head_hi = True
        axis = (mx, my, ax, ay, lo, max(1.0, hi - lo), head_hi)

    def s_of(x, y):
        mx, my, ax, ay, lo, L, head_hi = axis
        t = ((x - mx) * ax + (y - my) * ay - lo) / L
        return 1 - t if head_hi else t

    def perp(x, y):
        mx, my, ax, ay, lo, L, head_hi = axis
        return -(x - mx) * ay + (y - my) * ax

    def dist_axis(x, y):
        return abs(perp(x, y)) if axis else 0

    # 铁：铁件往外加厚（在透明处和描边处长出一圈深钢，外面再补描边）
    if tier == 3 and metal:
        grow = set()
        frontier = set(metal)
        for _ in range(max(1, round(1.5 * k / 1.25))):
            nxt = set()
            for (x, y) in frontier:
                for q in neighbors(x, y):
                    if 0 <= q[0] < W and 0 <= q[1] < H and q not in metal and q not in grow and not is_wood(px[q]) and (px[q][3] < 160 or lum(px[q]) < 70):
                        nxt.add(q)
            grow |= nxt
            frontier = nxt
        for q in grow:
            o[q] = METAL[3][0] + (255,)
        for (x, y) in list(grow):
            for q in neighbors(x, y):
                if 0 <= q[0] < W and 0 <= q[1] < H and q not in metal and q not in grow and px[q][3] < 160:
                    o[q] = OUTLINE + (255,)
        metal_all = metal | grow
    else:
        metal_all = metal

    # 金属换色（按亮度排名）
    order = sorted(metal, key=lambda q: lum(px[q]))
    for i, q in enumerate(order):
        o[q] = ramp(METAL[tier], i / max(1, len(order) - 1)) + (px[q][3],)

    # 金属的边：挨着透明或描边的金属像素
    def edge(q):
        return any(not (0 <= n[0] < W and 0 <= n[1] < H) or n not in metal_all for n in neighbors(*q))

    if tier == 3 and metal and axis is not None:  # 没有木柄（水壶）不画刃线
        # 刃口亮线：离木柄中轴最远的那一圈金属边
        far = sorted(metal_all, key=lambda q: dist_axis(*q))
        cut = dist_axis(*far[int(len(far) * 0.7)]) if far else 0
        for q in metal_all:
            if edge(q) and dist_axis(*q) >= cut:
                o[q] = (236, 244, 252, 255)
    if tier in (4, 5) and metal:
        # 浮雕波浪纹（金：深一档的金线；铂：发光青线），只在离边 2 像素以里
        for (x, y) in metal:
            if edge((x, y)):
                continue
            v = math.sin(x / (3.2 * k) + 1.6 * math.sin(y / (5.0 * k))) + math.sin(y / (4.0 * k)) * 0.6
            if abs(v) < 0.22:
                o[x, y] = ((150, 96, 16) if tier == 4 else (60, 220, 240)) + (255,)
        if tier == 4:
            # 细小闪点：亮处几个十字星
            bright = sorted(metal, key=lambda q: -lum(px[q]))[: max(1, len(metal) // 9)]
            step = max(1, len(bright) // 4)
            for (x, y) in bright[::step][:4]:
                for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                    q = (x + dx, y + dy)
                    if q in metal:
                        o[q] = (255, 255, 236, 255)
    if tier == 2:
        for q in pts:
            if is_rivet(px[q]):
                o[q] = ramp(METAL[2], hsv(px[q])[2]) + (px[q][3],)

    if axis is None:
        return out
    wv = [hsv(px[q])[2] for q in wood]
    vlo, vhi = min(wv), max(wv)
    edge_w = 0.018

    def band(q, s, center, w, stops):
        d = abs(s - center)
        if d >= w:
            return None
        u = (hsv(px[q])[2] - vlo) / max(0.01, vhi - vlo)
        return OUTLINE if d > w - edge_w else ramp(stops, 0.35 + 0.6 * u)

    for q in wood:
        s = s_of(*q)
        u = (hsv(px[q])[2] - vlo) / max(0.01, vhi - vlo)
        c = None
        if tier == 4:
            c = ramp(LACQUER, u)
        if tier == 5:
            c = ramp(DARK_WOOD, u)
        if tier == 2:
            c = band(q, s, 0.5, 0.06, METAL[2]) or c
        if tier == 3 and 0.66 < s < 0.9:
            stripe = int((s * axis[5] + perp(*q) * 0.8) / (3.0 * k)) % 2
            c = ramp(LEATHER, 0.3 + 0.7 * u) if stripe else ramp(LEATHER, 0.1 * u)
        if tier == 4:
            c = band(q, s, 0.4, 0.05, METAL[4]) or band(q, s, 0.56, 0.05, METAL[4]) or c
        if tier >= 4 and s > 0.92:
            c = OUTLINE if s < 0.92 + edge_w else ramp(METAL[tier], 0.3 + 0.7 * u)
        if c is not None:
            o[q] = c + (px[q][3],)
    if tier == 5:
        r = max(1.6, axis[5] * 0.035)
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
    for t in range(2, 6):
        path = f"{prefix}_{t}_icon.png" if icon else f"{prefix}_t{t}.png"
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        style(im, t).save(path)


if __name__ == "__main__":
    main()
