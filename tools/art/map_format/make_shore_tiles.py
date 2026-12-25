"""水岸图块（2026-11-12，“地图与世界”会话）：重新生成 assets/map_village_c/spring/ 的四张 4×4 水岸图块
water_mask.png、stone_water_mask.png（水面形状）、water_edge.png（泥岸）、stone_water_edge.png（卵石岸）。

为什么重做：原来的 16 块是从生成图里切出来的，每块岸线在图块边上的位置不一样（直边在 0.45～0.62 之间，拐角块又是另一个高度），
拼起来卵石一段段断开、拐角挤成一团、上下错一截（用户 2026-11-12 试玩截图）。

拼法（map_ground.gd）：显示格比数据格错半格，每块的四个角是四个数据格，块号 = 左上×8 + 右上×4 + 左下×2 + 右下（1 = 水）。
这里所有块用同一套几何：岸线一律从图块边的正中穿过、和边垂直——
  直边：一条直线（块的中线）；一个角是水：以那个角为圆心、半径半块的四分之一圆；三个角是水：陆地是那个角的四分之一圆；
  对角两个水：两段四分之一圆。
这样任意两块相邻，岸线在交界处位置、方向都一样，接得上。
卵石按原图的画法（米色底、深色描边、左上高光、下面暗一圈、投影）逐颗画，交界点正中放同一颗“接缝卵石”，两边各画一半，拼起来是完整一颗。
水在南边（岸线朝下）时，岸下面露出一截岸壁（卵石岸是灰石砌、泥岸是褐色土壁），朝上、朝两边时没有。

用法：uv run --offline --with pillow python tools/art/map_format/make_shore_tiles.py [--out <目录>]
"""
import argparse
import math
import pathlib
import random

from PIL import Image

T = 64            # 每块 64 源像素（16 世界单位）
R = T / 2         # 拐角圆弧半径：半块，正好从边的正中穿过
OUT = pathlib.Path("assets/map_village_c/spring")

# 颜色（从原图取的）
PEBBLE = {"out": (118, 100, 84), "base": (206, 182, 156), "low": (178, 154, 130), "hi": (232, 212, 188), "spot": (246, 232, 212)}
SHADOW = (40, 34, 26, 110)
LEDGE = [(150, 146, 134), (136, 134, 122), (122, 120, 108), (104, 102, 92)]
LEDGE_LINE = (84, 78, 66)
MUD = [(228, 180, 84), (236, 186, 90), (224, 170, 82), (240, 192, 98)]
MUD_LIP = (246, 210, 128)
MUD_EDGE = (150, 102, 56)
FACE = [(166, 112, 62), (150, 102, 58), (136, 92, 52), (120, 84, 48)]
FACE_LINE = (96, 66, 40)

CORNER = {"tl": (0.0, 0.0), "tr": (T, 0.0), "bl": (0.0, T), "br": (T, T)}


def corners(i):
    return {"tl": (i >> 3) & 1, "tr": (i >> 2) & 1, "bl": (i >> 1) & 1, "br": i & 1}


def sd(i, x, y):
    """带符号距离：>0 是陆地，<0 是水。"""
    c = corners(i)
    water = [k for k in c if c[k]]
    land = [k for k in c if not c[k]]
    if not water:
        return 99.0
    if not land:
        return -99.0
    if len(water) == 1:
        cx, cy = CORNER[water[0]]
        return math.hypot(x - cx, y - cy) - R
    if len(water) == 3:
        cx, cy = CORNER[land[0]]
        return R - math.hypot(x - cx, y - cy)
    s = set(water)
    if s == {"tl", "tr"}:
        return y - R
    if s == {"bl", "br"}:
        return R - y
    if s == {"tl", "bl"}:
        return x - R
    if s == {"tr", "br"}:
        return R - x
    # 对角：两个四分之一圆
    return min(math.hypot(x - CORNER[k][0], y - CORNER[k][1]) for k in water) - R


def normal_down(i, x, y):
    """从陆地指向水的方向的向下分量（0～1）：水在南边时岸壁露出来。"""
    e = 0.5
    gy = (sd(i, x, y + e) - sd(i, x, y - e)) / (2 * e)
    gx = (sd(i, x + e, y) - sd(i, x - e, y)) / (2 * e)
    n = math.hypot(gx, gy) or 1.0
    return max(0.0, -gy / n)


def curves(i):
    """块里的岸线：[(点列表)]，每条从一个交界点到另一个交界点。"""
    c = corners(i)
    water = [k for k in c if c[k]]
    land = [k for k in c if not c[k]]
    if not water or not land:
        return []
    def arc(center, a0, a1, n=48):
        cx, cy = CORNER[center]
        return [(cx + R * math.cos(a0 + (a1 - a0) * t / n), cy + R * math.sin(a0 + (a1 - a0) * t / n)) for t in range(n + 1)]
    # 各角的四分之一圆从哪个角度到哪个角度（屏幕坐标，y 向下）
    span = {"tl": (0.0, math.pi / 2), "tr": (math.pi / 2, math.pi), "bl": (-math.pi / 2, 0.0), "br": (math.pi, 1.5 * math.pi)}
    if len(water) == 1:
        return [arc(water[0], *span[water[0]])]
    if len(water) == 3:
        return [arc(land[0], *span[land[0]])]
    s = set(water)
    if s in ({"tl", "tr"}, {"bl", "br"}):
        return [[(T * t / 48, R) for t in range(49)]]
    if s in ({"tl", "bl"}, {"tr", "br"}):
        return [[(R, T * t / 48) for t in range(49)]]
    return [arc(k, *span[k]) for k in water]


def resample(pts, step=0.5):
    """按弧长取点：[(x, y, 弧长)]。"""
    out = [(pts[0][0], pts[0][1], 0.0)]
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        acc += math.hypot(b[0] - a[0], b[1] - a[1])
        out.append((b[0], b[1], acc))
    return out


def at_length(rs, s):
    for (x0, y0, s0), (x1, y1, s1) in zip(rs, rs[1:]):
        if s1 >= s:
            t = 0.0 if s1 == s0 else (s - s0) / (s1 - s0)
            return x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
    return rs[-1][0], rs[-1][1]


def put(img, x, y, rgba):
    if 0 <= x < T and 0 <= y < T:
        if len(rgba) == 3 or rgba[3] == 255:
            img[x, y] = tuple(rgba[:3]) + (255,)
        else:
            r, g, b, a = img[x, y]
            k = rgba[3] / 255.0
            if a == 0:
                img[x, y] = rgba
            else:
                img[x, y] = (int(r * (1 - k) + rgba[0] * k), int(g * (1 - k) + rgba[1] * k), int(b * (1 - k) + rgba[2] * k), max(a, rgba[3]))


def pebble(img, cx, cy, rx, ry, shadow_only=False):
    """一颗卵石（原图画法）：投影、深色描边、米色底、下面暗一圈、左上高光和一个亮点。"""
    x0, x1 = int(math.floor(cx - rx - 2)), int(math.ceil(cx + rx + 2))
    y0, y1 = int(math.floor(cy - ry - 2)), int(math.ceil(cy + ry + 3))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px, py = x + 0.5, y + 0.5
            if shadow_only:
                u, v = (px - cx - 0.6) / (rx + 0.4), (py - cy - 1.6) / (ry + 0.3)
                if u * u + v * v <= 1.0:
                    put(img, x, y, SHADOW)
                continue
            u, v = (px - cx) / rx, (py - cy) / ry
            r2 = u * u + v * v
            if r2 > 1.0:
                continue
            edge = 1.0 - 1.15 / min(rx, ry)
            if r2 > edge * edge:
                col = PEBBLE["out"]
            elif v > 0.42:
                col = PEBBLE["low"]
            elif -0.62 * u - 0.78 * v > 0.5:
                col = PEBBLE["hi"]
            else:
                col = PEBBLE["base"]
            if -0.62 * u - 0.78 * v > 0.78 and r2 < 0.5:
                col = PEBBLE["spot"]
            put(img, x, y, col)


def border_fade(x, y):
    """离块边越近越平（岸线粗细的起伏在块边上归零，两块接得上）。"""
    return min(1.0, min(x, y, T - x, T - y) / 10.0)


def wobble(i, x, y, amp):
    return amp * border_fade(x, y) * math.sin(x * 0.37 + i * 1.7) * math.cos(y * 0.29 - i * 0.9)


def junctions(i):
    """交界点：边的正中（两边角不一样的边）。左右边上的接缝卵石横着长，上下边上的竖着长。"""
    c = corners(i)
    out = []
    if c["tl"] != c["tr"]:
        out.append((R, 0.0, "v"))
    if c["bl"] != c["br"]:
        out.append((R, float(T), "v"))
    if c["tl"] != c["bl"]:
        out.append((0.0, R, "h"))
    if c["tr"] != c["br"]:
        out.append((float(T), R, "h"))
    return out


JUNCTION = {"h": (5.2, 4.0), "v": (4.2, 4.8)}


def pebble_list(i):
    """这一块要画的卵石：[(x, y, rx, ry)]，接缝卵石在最后（画在最上面）。"""
    rng = random.Random(1000 + i)
    out = []
    for ci, pts in enumerate(curves(i)):
        rs = resample(pts)
        length = rs[-1][2]
        jr = 5.2
        # 两头留出接缝卵石的位置，中间按大小排一串，挨着但不出块边
        sizes = []
        room = length - 2 * jr - 1.0
        while True:
            r = rng.choice([3.8, 4.4, 5.2, 6.0, 6.8, 7.6, 8.4])
            need = sum(2 * s * 0.86 for s in sizes) + 2 * r * 0.86
            if need > room:
                break
            sizes.append(r)
        if not sizes:
            continue
        used = sum(2 * s * 0.86 for s in sizes)
        gap = (room - used) / (len(sizes) + 1)
        s = jr + 0.5 + gap
        for r in sizes:
            s += r * 0.86
            x, y = at_length(rs, s)
            # 稍微往陆地那边、上下错一点
            off = rng.uniform(-0.8, 1.0)
            e = 0.5
            gx = (sd(i, x + e, y) - sd(i, x - e, y)) / (2 * e)
            gy = (sd(i, x, y + e) - sd(i, x, y - e)) / (2 * e)
            n = math.hypot(gx, gy) or 1.0
            # 横着排的卵石扁一些，竖着排的圆一些（不然像一摞硬币）
            vert = abs(gx) / n
            out.append((x + gx / n * off, y + gy / n * off, r * (1.0 - 0.14 * vert), r * (rng.uniform(0.66, 0.8) + 0.2 * vert)))
            s += r * 0.86 + gap
    for x, y, kind in junctions(i):
        rx, ry = JUNCTION[kind]
        out.append((x, y, rx, ry))
    return out


def mask_tile(i):
    im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = im.load()
    for y in range(T):
        for x in range(T):
            if sd(i, x + 0.5, y + 0.5) < 0:
                px[x, y] = (255, 255, 255, 255)
    return im


def stone_tile(i):
    im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = im.load()
    if not curves(i):
        return im
    # 岸壁：水在南边时，卵石下面一截灰石砌（按朝下的程度变厚，朝两边、朝上没有）
    for y in range(T):
        for x in range(T):
            d = sd(i, x + 0.5, y + 0.5)
            nd = normal_down(i, x + 0.5, y + 0.5)
            depth = 7.5 * nd
            if depth > 1.0 and -2.0 - depth <= d < -1.0:
                k = (-1.0 - d) / max(depth, 1.0)
                col = LEDGE[min(3, int(k * 4))]
                # 石缝：横着一道、竖着隔几颗
                if abs(d + 1.0 + depth * 0.5) < 0.5 or ((x // 6 + int(-d) // 4) % 3 == 0 and (x % 6) == 0):
                    col = LEDGE_LINE
                put(px, x, y, col)
            elif depth > 1.0 and -3.0 - depth <= d < -2.0 - depth:
                put(px, x, y, LEDGE_LINE)
    peb = pebble_list(i)
    for p in peb:
        pebble(px, *p, shadow_only=True)
    for p in peb:
        pebble(px, *p)
    return im


MUD_PAL = {"band": MUD, "lip": MUD_LIP, "edge": MUD_EDGE, "face": FACE, "line": FACE_LINE, "face_px": 8.0}
# 云隐温泉（2026-11-12）：泉池边的钙华边（白、奶黄，岸壁浅灰白）和硫磺沉积的边（淡黄硬壳，没有岸壁）
SINTER_PAL = {"band": [(244, 238, 222), (236, 228, 206), (248, 244, 232), (230, 220, 196)], "lip": (252, 250, 242), "edge": (176, 164, 140),
              "face": [(222, 214, 196), (206, 198, 180), (190, 182, 164), (172, 164, 148)], "line": (150, 140, 122), "face_px": 6.0}
CRUST_PAL = {"band": [(236, 222, 150), (228, 212, 136), (242, 232, 168), (222, 204, 128)], "lip": (246, 238, 186), "edge": (168, 150, 104),
             "face": [(200, 186, 132)] * 4, "line": (168, 150, 104), "face_px": 0.0}


def mud_tile(i, pal=None, pebbles=True):
    pal = pal or MUD_PAL
    im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = im.load()
    if not curves(i):
        return im
    rng = random.Random(500 + i)
    for y in range(T):
        for x in range(T):
            cx, cy = x + 0.5, y + 0.5
            d = sd(i, cx, cy) + wobble(i, cx, cy, 1.2)
            nd = normal_down(i, cx, cy)
            depth = pal["face_px"] * nd
            if -2.5 <= d <= 3.5:
                col = pal["band"][(x * 7 + y * 13 + i) % 4] if (x + y * 3) % 5 else pal["band"][0]
                if d > 2.5:
                    col = pal["lip"]
                put(px, x, y, col)
            elif depth > 1.0 and -2.5 - depth <= d < -2.5:
                k = (-2.5 - d) / depth
                col = pal["face"][min(3, int(k * 4))]
                if (x + int(-d) * 2) % 7 == 0:
                    col = pal["line"]
                put(px, x, y, col)
            elif -3.5 - depth <= d < -2.5 - depth:
                put(px, x, y, pal["edge"] if depth <= 1.0 else pal["line"])
    if not pebbles:
        return im
    # 泥岸上零星几颗卵石（不出块边）
    for pts in curves(i):
        rs = resample(pts)
        length = rs[-1][2]
        for s in (length * 0.3, length * 0.72):
            if rng.random() < 0.7:
                x, y = at_length(rs, s)
                r = rng.choice([2.4, 3.0, 3.6, 4.4])
                pebble(px, x, y - 0.5, r, r * 0.72, shadow_only=True)
                pebble(px, x, y - 0.5, r, r * 0.72)
    return im


def sheet(make):
    out = Image.new("RGBA", (T * 4, T * 4), (0, 0, 0, 0))
    for i in range(16):
        out.alpha_composite(make(i), ((i % 4) * T, (i // 4) * T))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(OUT))
    ap.add_argument("--onsen", action="store_true", help="只出云隐温泉的钙华池边、硫磺沉积边（assets/map_world/spring/onsen/）")
    a = ap.parse_args()
    if a.onsen:
        o = pathlib.Path("assets/map_world/spring/onsen")
        sheet(lambda i: mud_tile(i, SINTER_PAL, False)).save(o / "onsen_rim_edge.png")
        sheet(lambda i: mud_tile(i, CRUST_PAL, False)).save(o / "onsen_crust_edge.png")
        print("ok", o)
        return
    out = pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    m = sheet(mask_tile)
    m.save(out / "water_mask.png")
    m.save(out / "stone_water_mask.png")
    sheet(stone_tile).save(out / "stone_water_edge.png")
    sheet(mud_tile).save(out / "water_edge.png")
    # 自查：相邻两块交界处的列、行像素必须一样（岸线、卵石接得上）
    bad = 0
    for name in ["water_mask.png", "stone_water_edge.png", "water_edge.png"]:
        im = Image.open(out / name).convert("RGBA")
        tiles = [im.crop(((i % 4) * T, (i // 4) * T, (i % 4) * T + T, (i // 4) * T + T)).load() for i in range(16)]
        for a_ in range(16):
            for b_ in range(16):
                ca, cb = corners(a_), corners(b_)
                if ca["tr"] == cb["tl"] and ca["br"] == cb["bl"]:
                    # a 在左、b 在右：a 最右一列和 b 最左一列的不透明程度要接得上
                    diff = sum(1 for y in range(T) if (tiles[a_][T - 1, y][3] > 0) != (tiles[b_][0, y][3] > 0))
                    if diff > 2:
                        bad += 1
                if ca["bl"] == cb["tl"] and ca["br"] == cb["tr"]:
                    diff = sum(1 for x in range(T) if (tiles[a_][x, T - 1][3] > 0) != (tiles[b_][x, 0][3] > 0))
                    if diff > 2:
                        bad += 1
        print(name, "接不上的组合", bad)
        bad = 0
    print("ok", out)


if __name__ == "__main__":
    main()
