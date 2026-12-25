# 通用石岸 16 态件（2026-11-22 北阶试做第三关，主管：北池石岸抽成通用的 16 态件）。
# 拼法和地面水岸完全一样（tools/art/map_format/make_shore_tiles.py）：显示格错半格，块号 = 左上×8＋右上×4＋左下×2＋右下（1 = 水），
# 岸线从格边正中穿过、和边垂直，凸角、凹角是半格半径的四分之一圆——所以任意两块相邻，岸线位置、方向都一样。
# 材质全部取自 ChatGPT 网页画的北池石岸（raw/so_t4_north_pond_spring.png）北岸直的那一段：盖石（陆地一侧）、石砌岸面、浅水带（含水花线），
# 各切成一条横带、做成 64 像素一圈的循环（同一张图、一道最小差切口），再沿每块里的岸线铺开：
#   横向坐标 = 沿岸线走的长度（每块从一个格边中点走到另一个格边中点正好一圈，走向统一“陆地在左手边”），所以块与块在格边上接得上；
#   纵向坐标 = 离岸线的距离：陆地一侧铺盖石；水一侧先铺岸面（水在南边时露得最多，朝东西只露一线，水在北边时不露），再铺浅水带。
# 只做切框、缩放、沿线铺（重采样），不画新东西。输出 assets/map_shop_street/spring/stone_bank_edge.png（每块 64，可直接替换地面的 stone_water_edge）。
# 斜岸（第三关 t07 河弯：河是斜着走的一格一阶，凸角、凹角的四分之一圆交替排成一串波浪）：另出 8 块“斜岸件”，
# 一个水角、一个陆角的块改成从格边中点到格边中点的直线（45°），一串台阶就连成一条直的斜岸；整张图 4×6，前 4 行是原 16 态，
# 第 5 行是一个水角（水在左上、右上、左下、右下），第 6 行是一个陆角（陆在左上、右上、左下、右下）。地面只认前 16 块，照旧能用。
# 什么时候换斜岸件：这一块岸线穿出去的两条格边，只要有一边接的是“对角的搭档”（一个水角⇄对角方向一个陆角），说明是斜着的台阶，就换；
# 长方形池子的凸角、L 形的凹角两边接的是直岸，不换，照旧圆角。水面遮罩同样多出 8 块直线的（water_mask_ext.png）。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/samples/stone_bank_tiles.py [试拼输出目录]
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "art_work/shop_street_outdoor_20261122"))
sys.path.insert(0, str(Path(__file__).parent))
from cut import unmagenta  # noqa: E402
from seam_tools import min_cut_join  # noqa: E402

T = 64
R = T / 2
# 两套：石岸（池塘，北池母版 t4）和泥岸（河，泥岸母版 t6）。每套：母版、北岸直段的列范围、盖石／岸面／浅水带的行范围、
# 盖石宽、北岸岸面高、侧岸岸面高、浅水带宽（源像素）、盖石外沿要不要淡出（泥岸的草皮边外沿融进草地）、输出名。
SETS = {
    "stone": dict(src="so_t4_north_pond_spring.png", x=(600, 960), cop=(180, 223), face=(223, 271), band=(271, 297),
                  WC=16.0, HMAX=19.0, HSIDE=4.0, WB=8.0, fade=False, out="stone_bank_edge.png"),
    "mud": dict(src="so_t6_mud_bank_spring.png", x=(600, 960), cop=(202, 227), face=(227, 268), band=(268, 300),
                WC=9.0, HMAX=19.0, HSIDE=4.0, WB=10.0, fade=True, out="mud_bank_edge.png"),
}
SEASONS = ("spring", "summer", "autumn", "winter")
SEASON = next((a for a in sys.argv[1:] if a in SEASONS), "spring")     # 季节版：读 raw/so_t4_..._<季节>.png（season_masters.py 对齐好的），出到 <季节>/
# 季节版各层的行号（season_masters.py 对齐后的季节母版坐标，放大两倍逐张量的；网页画的各层高低和春天不完全一样）。
# 石岸夏、秋不出：石头没有季节变化，网页画的夏天岸面变高、秋天盖石上落了片叶子（循环会重复），照用春天的。
SEASON_ROWS = {
    ("stone", "winter"): dict(cop=(152, 200), face=(200, 247), band=(247, 285)),
    ("mud", "summer"): dict(cop=(181, 206), face=(206, 260), band=(260, 295)),
    ("mud", "autumn"): dict(cop=(179, 204), face=(204, 259), band=(259, 295)),
    ("mud", "winter"): dict(cop=(205, 232), face=(232, 296), band=(296, 330)),
}
WHICH = [a for a in sys.argv[1:] if a in SETS] or list(SETS)
if SEASON != "spring":
    WHICH = [w for w in WHICH if (w, SEASON) in SEASON_ROWS]
TEST_DIR = next((a for a in sys.argv[1:] if a not in SETS and a not in SEASONS), None)
K = 0.4                                          # 横向缩放（石块保持比例）


def strip(src, x0, x1, y0, y1, h, flip=False):
    a = src[y0:y1, x0:x1]
    if flip: a = a[::-1]
    im = Image.fromarray(a).resize((int(round((x1 - x0) * K)), int(round(h))), Image.LANCZOS)
    return np.array(im)


def loop64(s):
    """同一张图里的一圈：本体 64 列，最后几列换成接到本体开头之前的那几列（挑切口代价最小的带宽）。"""
    best = None
    for B in (10, 14, 18, 22):
        b0 = B + 2
        out = min_cut_join(s[:, b0:b0 + T], s[:, b0 - B:b0], B)[:, :T]
        if best is None or min_cut_join.last_cost < best[0]:
            best = (min_cut_join.last_cost, out)
    return best[1].astype(np.float32)



CORNER = {"tl": (0.0, 0.0), "tr": (T, 0.0), "bl": (0.0, T), "br": (T, T)}


def corners(i):
    return {"tl": (i >> 3) & 1, "tr": (i >> 2) & 1, "bl": (i >> 1) & 1, "br": i & 1}


DIAG = [8, 4, 2, 1, 7, 11, 13, 14]               # 斜岸件对应的块号（第 5 行一个水角，第 6 行一个陆角）
PARTNER = {8: 14, 14: 8, 4: 13, 13: 4, 2: 11, 11: 2, 1: 7, 7: 1}
CORNER_OF = {8: "tl", 4: "tr", 2: "bl", 1: "br", 7: "tl", 11: "tr", 13: "bl", 14: "br"}
EXITS = {"tl": [(0, -1), (-1, 0)], "tr": [(0, -1), (1, 0)], "bl": [(0, 1), (-1, 0)], "br": [(0, 1), (1, 0)]}


def use_diag(idx, cx, cy):
    """idx(cx, cy) 给出显示格的块号；返回这一格要不要换斜岸件。"""
    i = idx(cx, cy)
    if i not in PARTNER:
        return False
    return any(idx(cx + dx, cy + dy) == PARTNER[i] for dx, dy in EXITS[CORNER_OF[i]])


def curves(i, diag=False):
    """块里的岸线（点列），同 make_shore_tiles.py；diag：一个角的块换成直线。"""
    c = corners(i)
    water = [k for k in c if c[k]]
    land = [k for k in c if not c[k]]
    if not water or not land:
        return []
    if diag and len(water) in (1, 3):
        k = water[0] if len(water) == 1 else land[0]
        cx, cy = CORNER[k]
        a = (R, cy)                                   # 上（下）边正中
        b = (cx, R)                                   # 左（右）边正中
        return [[(a[0] + (b[0] - a[0]) * t / 96, a[1] + (b[1] - a[1]) * t / 96) for t in range(97)]]
    def arc(center, a0, a1, n=96):
        cx, cy = CORNER[center]
        return [(cx + R * math.cos(a0 + (a1 - a0) * t / n), cy + R * math.sin(a0 + (a1 - a0) * t / n)) for t in range(n + 1)]
    span = {"tl": (0.0, math.pi / 2), "tr": (math.pi / 2, math.pi), "bl": (-math.pi / 2, 0.0), "br": (math.pi, 1.5 * math.pi)}
    if len(water) == 1:
        return [arc(water[0], *span[water[0]])]
    if len(water) == 3:
        return [arc(land[0], *span[land[0]])]
    s = set(water)
    if s in ({"tl", "tr"}, {"bl", "br"}):
        return [[(T * t / 96, R) for t in range(97)]]
    if s in ({"tl", "bl"}, {"tr", "br"}):
        return [[(R, T * t / 96) for t in range(97)]]
    return [arc(k, *span[k]) for k in water]


def sd(i, x, y, diag=False):
    """带符号距离：>0 陆地，<0 水（同 make_shore_tiles.py）。"""
    c = corners(i)
    water = [k for k in c if c[k]]
    land = [k for k in c if not c[k]]
    if not water: return np.full_like(x, 99.0)
    if not land: return np.full_like(x, -99.0)
    if diag and len(water) in (1, 3):
        k = water[0] if len(water) == 1 else land[0]
        cx, cy = CORNER[k]
        v = (np.abs(x - cx) + np.abs(y - cy) - R) / math.sqrt(2)
        return v if len(water) == 1 else -v
    if len(water) == 1:
        cx, cy = CORNER[water[0]]
        return np.hypot(x - cx, y - cy) - R
    if len(water) == 3:
        cx, cy = CORNER[land[0]]
        return R - np.hypot(x - cx, y - cy)
    s = set(water)
    if s == {"tl", "tr"}: return y - R
    if s == {"bl", "br"}: return R - y
    if s == {"tl", "bl"}: return x - R
    if s == {"tr", "br"}: return R - x
    return np.minimum(*[np.hypot(x - CORNER[k][0], y - CORNER[k][1]) for k in water]) - R


def sample(tex, u, v):
    """tex：H×64 循环横带；u 横向（循环），v 纵向（0..H-1，出界透明）。"""
    H = tex.shape[0]
    out = np.zeros(u.shape + (4,), np.float32)
    ok = (v >= 0) & (v <= H - 1)
    uu = np.mod(u, T)
    for c in range(4):
        out[..., c] = ndimage.map_coordinates(np.concatenate([tex[..., c], tex[:, :1, c]], axis=1), [np.clip(v, 0, H - 1), uu], order=1, mode="nearest")
    out[~ok] = 0
    return out


def over(dst, src):
    a = src[..., 3:4] / 255.0
    b = dst[..., 3:4] / 255.0
    oa = a + b * (1 - a)
    rgb = (src[..., :3] * a + dst[..., :3] * b * (1 - a)) / np.maximum(oa, 1e-4)
    return np.concatenate([rgb, oa * 255.0], axis=-1)


def tile(i, coping, face, band, WC, HMAX, HSIDE, WB, diag=False):
    cs = curves(i, diag)
    img = np.zeros((T, T, 4), np.float32)
    if not cs:
        return img
    yy, xx = np.mgrid[0:T, 0:T].astype(np.float32) + 0.5
    d = sd(i, xx, yy, diag)
    e = 0.5
    gy = (sd(i, xx, yy + e, diag) - sd(i, xx, yy - e, diag)) / (2 * e)
    gx = (sd(i, xx + e, yy, diag) - sd(i, xx - e, yy, diag)) / (2 * e)
    gn = np.maximum(np.hypot(gx, gy), 1e-6)
    ny = -gy / gn                                     # 从陆地指向水的方向的 y 分量（>0：水在南边）
    # 每条岸线按“陆地在左手边”定走向，算每个像素最近点的弧长参数（0..64）
    best_dist = np.full((T, T), np.inf, np.float32)
    u = np.zeros((T, T), np.float32)
    for pts in cs:
        pts = np.array(pts, np.float32)
        mid = len(pts) // 2
        tx, ty = pts[mid + 1] - pts[mid]
        mx, my = pts[mid]
        land_x = (sd(i, np.array([mx + e]), np.array([my]), diag)[0] - sd(i, np.array([mx - e]), np.array([my]), diag)[0])
        land_y = (sd(i, np.array([mx]), np.array([my + e]), diag)[0] - sd(i, np.array([mx]), np.array([my - e]), diag)[0])
        if land_x * ty + land_y * (-tx) < 0:          # 屏幕坐标里走向的左手边是 (ty, -tx)
            pts = pts[::-1]
        seg = np.hypot(*np.diff(pts, axis=0).T)
        acc = np.concatenate([[0.0], np.cumsum(seg)])
        acc = acc / acc[-1] * T
        dist = np.hypot(xx[..., None] - pts[:, 0], yy[..., None] - pts[:, 1])
        k = np.argmin(dist, axis=-1)
        dm = np.take_along_axis(dist, k[..., None], axis=-1)[..., 0]
        sel = dm < best_dist
        best_dist = np.where(sel, dm, best_dist)
        u = np.where(sel, acc[k], u)
    land = d >= 0
    # 陆地一侧：盖石
    cop = sample(coping, u, d / WC * (coping.shape[0] - 1))
    cop[~land | (d > WC)] = 0
    # 水一侧：岸面（高度随朝向）、浅水带
    t = -d
    H = HMAX * np.clip(ny, 0, 1) + HSIDE * (1 - np.abs(ny))
    fac = sample(face, u, t / np.maximum(H, 1e-3) * (face.shape[0] - 1))
    fac[land | (t >= H) | (H < 0.8)] = 0
    bnd = sample(band, u, (t - H) / WB * (band.shape[0] - 1))
    bnd[land | (t < H) | (t >= H + WB)] = 0
    img = over(img, bnd)
    img = over(img, fac)
    img = over(img, cop)
    return img


def make_set(name):
    c = dict(SETS[name], **SEASON_ROWS.get((name, SEASON), {}))
    src = unmagenta(np.array(Image.open(ROOT / "art_work/shop_street_outdoor_20261122/raw" / c["src"].replace("_spring", "_" + SEASON)).convert("RGB")))
    x0, x1 = c["x"]
    coping = loop64(strip(src, x0, x1, *c["cop"], c["WC"], flip=True))   # 第 0 行贴岸线，往上是陆地外沿
    if c["fade"]:                                                         # 草皮边外沿融进地面草地，不留一圈亮边
        ramp = np.clip(np.linspace(1.6, 0.0, coping.shape[0]), 0, 1)[:, None]
        coping[..., 3] *= ramp
    face = loop64(strip(src, x0, x1, *c["face"], c["HMAX"]))           # 第 0 行在盖石下面
    band = loop64(strip(src, x0, x1, *c["band"], c["WB"]))             # 浅水带（含水花线）
    band[..., 3] *= 0.85                                                 # 浅水带略透一点，底下的水波还看得见
    args = (coping, face, band, c["WC"], c["HMAX"], c["HSIDE"], c["WB"])
    tiles = [tile(i, *args) for i in range(16)] + [tile(i, *args, diag=True) for i in DIAG]
    sheet = np.zeros((6 * T, 4 * T, 4), np.uint8)
    for i, t_ in enumerate(tiles):
        sheet[(i // 4) * T:(i // 4 + 1) * T, (i % 4) * T:(i % 4 + 1) * T] = t_.clip(0, 255).astype(np.uint8)
    out = ROOT / "assets/map_shop_street" / SEASON / c["out"]
    Image.fromarray(sheet).save(out)
    print(name, SEASON, "16 态＋8 块斜岸好了", out.name)
    return tiles


def make_mask():
    """水面遮罩 4×6：前 16 块照抄地面的（四分之一圆），后 8 块是斜岸件的直线版。"""
    src = np.array(Image.open(ROOT / "assets/map_village_c/spring/stone_water_mask.png").convert("RGBA"))
    sheet = np.zeros((6 * T, 4 * T, 4), np.uint8)
    sheet[:4 * T] = src
    yy, xx = np.mgrid[0:T, 0:T].astype(np.float32) + 0.5
    for n, i in enumerate(DIAG):
        r, col = 4 + n // 4, n % 4
        m = sd(i, xx, yy, True) < 0
        sheet[r * T:(r + 1) * T, col * T:(col + 1) * T] = np.where(m[..., None], 255, 0).astype(np.uint8)
    if SEASON == "spring":                                               # 遮罩不分季节，只存春天一份
        out = ROOT / "assets/map_shop_street/spring/water_mask_ext.png"
        Image.fromarray(sheet).save(out)
        print("水面遮罩 4×6 好了", out.name)
    return sheet


def main():
    mask_ext = make_mask()
    for which in WHICH:
        tiles = make_set(which)
        if TEST_DIR is None:
            continue
        od = Path(TEST_DIR) / which
        od.mkdir(parents=True, exist_ok=True)
        mask_sheet = mask_ext
        grass = np.array(Image.open(ROOT / "assets/map_village_c/spring/ground_lawn.png").convert("RGBA")).astype(np.float32)
        water_col = np.array([70, 150, 200, 255], np.float32)
        shapes = {
            "圆角长方": ["........", ".WWWWWW.", ".WWWWWW.", ".WWWWWW.", "........"],
            "新北池": ["..........", "....WWWW..", "...WWWWWW.", "..WWWWWWW.", "..WWWWWWW.", "...WWW....", ".........."],
            "L形和凹角": ["........", ".WWW....", ".WWW....", ".WWWWWW.", ".WWWWWW.", "........"],
            "对角相接": [".......", ".WW....", ".WW....", "...WW..", "...WW..", "......."],
            "一格小池": [".....", ".....", "..W..", ".....", "....."],
            "河弯": ["..WWW.....", "..WWW.....", "...WWW....", "....WWW...", "....WWWW..", ".....WWW..", ".....WWW.."],
            "斜河": ["WWW..........", ".WWW.........", "..WWW........", "...WWWW......", "....WWWW.....", ".....WWWW....", "......WWW....", ".......WWW...", "........WWW.."],
        }
        for name, rows in shapes.items():
            Hc, Wc_ = len(rows), len(rows[0])
            W_ = np.array([[c == "W" for c in r] for r in rows])
            canvas = np.zeros((Hc * T, Wc_ * T, 4), np.float32)
            for y in range(0, Hc * T, grass.shape[0]):
                for x in range(0, Wc_ * T, grass.shape[1]):
                    h_ = min(grass.shape[0], Hc * T - y); w_ = min(grass.shape[1], Wc_ * T - x)
                    canvas[y:y + h_, x:x + w_] = grass[:h_, :w_]
            def wat(a, b):
                return bool(W_[b, a]) if 0 <= a < Wc_ and 0 <= b < Hc else False
            def idx(cx, cy):
                return wat(cx, cy) * 8 + wat(cx + 1, cy) * 4 + wat(cx, cy + 1) * 2 + wat(cx + 1, cy + 1)
            for cy in range(-1, Hc):
                for cx in range(-1, Wc_):
                    i = idx(cx, cy)
                    if i == 0: continue
                    slot = 16 + DIAG.index(i) if use_diag(idx, cx, cy) else i
                    px, py = cx * T + T // 2, cy * T + T // 2
                    m = mask_sheet[(slot // 4) * T:(slot // 4 + 1) * T, (slot % 4) * T:(slot % 4 + 1) * T, 3:4] / 255.0
                    e_ = tiles[slot]
                    x0, y0 = max(px, 0), max(py, 0)
                    x1, y1 = min(px + T, Wc_ * T), min(py + T, Hc * T)
                    if x1 <= x0 or y1 <= y0: continue
                    sx, sy = x0 - px, y0 - py
                    reg = canvas[y0:y1, x0:x1]
                    mm = m[sy:sy + y1 - y0, sx:sx + x1 - x0]
                    reg[:] = reg * (1 - mm) + water_col * mm
                    reg[:] = over(reg, e_[sy:sy + y1 - y0, sx:sx + x1 - x0])
            Image.fromarray(canvas.clip(0, 255).astype(np.uint8)).save(od / f"试拼_{name}.png")
        print("试拼好了", od)


if __name__ == "__main__":
    main()
