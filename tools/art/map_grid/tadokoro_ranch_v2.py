# 田所牧场第二版（2026-11-24 照效果图重做，走通用户外地图第二版 outdoor_v2.py + build_outdoor_v2.gd）。
# 效果图：F:/gg_api/验收证据/20261123_户外地图效果图/田所牧场/效果图.png
# 不动的：80×64、西口 (0,30..32) 去农场、南口 (49..51,63) 去潮音滩、新河走向、三栋房子与门、主路走向。
# 1. 三块水田（水田平铺 + 草顶泥边土埂），东田边稻草人、开敞农具棚、稻荷小祠；
# 2. 放牧草场：方正白漆牧场栅栏（fence_ranch_white_*，2026-11-24 新画）围起，北边留口接直売小屋小路，里面饮水槽、饲料槽、一垛干草卷，栅栏南边一排绿篱；
# 3. 河西岸水车房 + 水车轮（轮子是动件，先静止），旁边木桶、踏脚石、花；
# 4. 主屋门前一对花盆、一张条凳，东边晾衣竿；西边日和的斗虫角（虫箱木架）；直売小屋前蔬菜筐和价目小黑板；
# 5. 南口一对石门柱（画牛的木牌在画，到了挂在两柱中间），主路两对路灯；
# 6. 四边成片椎树林（只种椎树），北林缘一排绣球、杜鹃和大石；空草地成组放树团、灌木、花、芒草。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/tadokoro_ranch_v2.py
import random
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import grid_layout as GL  # noqa: E402
import outdoor_v2 as OV2  # noqa: E402

V2 = OV2.V2_ASSETS
SS = OV2.SS_ASSETS
WLD = OV2.WORLD_ASSETS
VC = "res://assets/map_village_c/spring/"
_, BY_ART = OV2.load_rules()

W, H = 80, 64

# 不能被挡住的既有点位（采集、翻石、草丛、捕虫草地、村民点位），格坐标
KEEP_FREE = [
    (40, 32), (75, 59), (5, 7),      # forage_tadokoro_ranch_1..3
    (74, 7), (8, 56),                # stone_tadokoro_ranch_1..2
    (44, 60), (34, 6),               # bush_tadokoro_ranch_1..2
    (62, 9), (48, 34),               # meadow_20、meadow_21
    (42, 41), (53, 20), (36, 26),    # 田里、畜舍门口、牧场柜台
]


def _in_poly(x, y, pts):
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def _near_keep(x, y, r=1):
    return any(abs(x - fx) <= r and abs(y - fy) <= r for fx, fy in KEEP_FREE)


def edge_forest(g, polys):
    """四边成片椎树林：只种椎树（大小两号、左右镜像），交错排、行距 1.6～2.0 格，树冠叠一半。"""
    rng = random.Random(2026112406)
    mask = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if g.g[y][x] == "g" and any(_in_poly(x + 0.5, y + 0.5, p) for p in polys) and not _near_keep(x, y):
                mask[y, x] = True
    items = []
    idx = 0
    row = 0
    y = 0.6
    while y <= H + 0.5:
        x = 1.0 + (1.5 if row % 2 else 0.0) + rng.uniform(-0.4, 0.4)
        while x <= W - 0.5:
            jx = x + rng.uniform(-0.45, 0.45)
            cx, cy = int(jx), min(H - 1, int(round(y)))
            if 0 <= cx < W and mask[min(H - 1, cy), cx]:
                inner = not all(
                    mask[yy, xx] for yy in range(max(0, cy - 2), min(H, cy + 3)) for xx in range(max(0, cx - 2), min(W, cx + 3))
                )
                big = rng.random() < (0.45 if inner else 0.7)
                items.append(dict(
                    name=f"林子树_{idx}",
                    file=SS + ("forest_shii_big.png" if big else "forest_shii_small.png"),
                    x=round(jx, 2), y=float(round(y)), kind="forest", node="林子",
                    flip_h=rng.random() < 0.45,
                ))
                idx += 1
            x += 2.6 + rng.uniform(-0.3, 0.5)
        y += 1.6 + rng.uniform(0.0, 0.4)
        row += 1
    # 最下面补一排树脚落在地图下沿的，盖住最后一行（不然林子后面露出一条能走的草）
    x = 1.2
    while x <= W - 0.5:
        if mask[H - 1, int(x)]:
            items.append(dict(name=f"林子树_{idx}", file=SS + "forest_shii_big.png", x=round(x, 2), y=float(H),
                              kind="forest", node="林子", flip_h=rng.random() < 0.5))
            idx += 1
        x += 2.4 + rng.uniform(0.0, 0.5)
    return mask, items


def _rect(it):
    """摆件在地图上大致占的框（格）：左、上、右、下；树冠收窄一成。"""
    w, h = OV2.size_cells(it["file"])
    k = float(it.get("scale", 0.25)) / 0.25
    w, h = w * k, h * k
    if it.get("kind") in ("forest", "tree", "wild_tree"):
        w *= 1.0
    if it.get("span"):
        return None
    return (it["x"] - w / 2, it["y"] - h, it["x"] + w / 2, it["y"])


def protect(forest_items, others):
    """边上林子让开手摆的东西：树冠框和摆件框相交就不种这棵（贴地的、灌木花丛不算）。"""
    boxes = []
    for o in others:
        if o.get("layer") == "贴地" or o.get("kind") == "flat" or o.get("node") in ("灌木", "小草"):
            continue
        r = _rect(o)
        if r:
            boxes.append(r)
    out = []
    for t in forest_items:
        a = _rect(t)
        if any(min(a[2], b[2]) - max(a[0], b[0]) > 0.0 and min(a[3], b[3]) - max(a[1], b[1]) > 0.0 for b in boxes):
            continue
        out.append(t)
    return out


def paddy(g, blocks_rect, name):
    """水田：按 2×2 块铺（每块 n 格 + 一张 paddy_tile），外面一圈格子铺土埂（2026-11-24 新画的 paddy_ridge 一套）。
    blocks_rect: [(x0, y0, 块列数, 块行数), ...] 拼成一块田；外圈田埂格必须是草地，碰到水、路、林子的块不铺。"""
    blocks = []
    for x0, y0, nx, ny in blocks_rect:
        for by in range(ny):
            for bx in range(nx):
                blocks.append((x0 + bx * 2, y0 + by * 2))

    def cells_of(bl):
        return {(cx + dx, cy + dy) for cx, cy in bl for dx in (0, 1) for dy in (0, 1)}

    while True:
        cells = cells_of(blocks)
        bad = []
        for cx, cy in blocks:
            for xx in range(cx - 1, cx + 3):
                for yy in range(cy - 1, cy + 3):
                    if (xx, yy) not in cells and not (0 <= xx < W and 0 <= yy < H and g.g[yy][xx] == "g"):
                        bad.append((cx, cy))
        if not bad:
            break
        blocks = [bk for bk in blocks if bk not in bad]
    cells = cells_of(blocks)
    tiles = []
    for cx, cy in blocks:
        for xx, yy in cells_of([(cx, cy)]):
            g.g[yy][xx] = "n"
        tiles.append(dict(name=f"{name}水田_{cx}_{cy}", file=WLD + "paddy_tile.png", x=cx + 1.0, y=cy + 2.0,
                          kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))
    # 田埂格：按水田在它哪边定件（直段 n/s/w/e = 田埂在水田的哪一边；in = 凹角；out = 凸角外）
    kind = {}
    ring = {(x + dx, y + dy) for x, y in cells for dx in (-1, 0, 1) for dy in (-1, 0, 1)} - cells
    for x, y in ring:
        S_, N_, E_, W_ = (x, y + 1) in cells, (x, y - 1) in cells, (x + 1, y) in cells, (x - 1, y) in cells
        if S_ and E_:
            k = "in_nw"
        elif S_ and W_:
            k = "in_ne"
        elif N_ and E_:
            k = "in_sw"
        elif N_ and W_:
            k = "in_se"
        elif S_:
            k = "n"
        elif N_:
            k = "s"
        elif E_:
            k = "w"
        elif W_:
            k = "e"
        elif (x + 1, y + 1) in cells:
            k = "out_nw"
        elif (x - 1, y + 1) in cells:
            k = "out_ne"
        elif (x + 1, y - 1) in cells:
            k = "out_sw"
        else:
            k = "out_se"
        kind[(x, y)] = k
        g.g[y][x] = "n"
    ridges = []

    def put(k, x, y):
        ridges.append(dict(name=f"{name}田埂", file=WLD + f"paddy_ridge_{k}.png", x=x, y=y,
                           kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    done = set()
    for (x, y), k in sorted(kind.items(), key=lambda t: (t[0][1], t[0][0])):
        if (x, y) in done:
            continue
        if k.startswith(("in_", "out_")):
            put(k, x + 0.5, y + 1.0)
            done.add((x, y))
            continue
        horiz = k in ("n", "s")
        run = [(x, y)]
        while True:
            nx_, ny_ = (run[-1][0] + 1, y) if horiz else (x, run[-1][1] + 1)
            if kind.get((nx_, ny_)) == k:
                run.append((nx_, ny_))
            else:
                break
        done.update(run)
        starts = list(range(0, len(run) - 1, 2))
        if len(run) % 2:
            starts.append(len(run) - 2) if len(run) >= 2 else None
        for i in starts:
            cx, cy = run[i]
            put(k, cx + 1.0, cy + 1.0) if horiz else put(k, cx + 0.5, cy + 2.0)
        if len(run) == 1:
            cx, cy = run[0]
            put(k, cx + 1.0, cy + 1.0) if horiz else put(k, cx + 0.5, cy + 2.0)
    return tiles + ridges


FENCE_STEP = 150.0 / 64.0   # 白栅栏横段两头立柱中心距（像素 14 和 164），相邻两节错这么多就共用一根柱


def picket_run(name, post0, n, yb):
    """一段横栅栏：第一根立柱中心在 post0，往右接 n 节，相邻两节共用接头那根柱（不出双柱）。"""
    return [dict(name=name, file=WLD + "fence_ranch_white_h.png", x=round(post0 + FENCE_STEP * (i + 0.5), 3), y=yb,
                 kind="fence", node="围栏", snap=False) for i in range(n)]


def main():
    g = GL.Grid("tadokoro_ranch", "田所牧场", W, H, area="field")

    # 1. 新河（走向不动），两岸一格浅水
    g.river([(18, 0), (17, 10), (16, 20), (19, 32), (24, 44), (27, 54), (30, 64)], 3)

    # 2. 路（走向同旧版）：西口土路 → 木桥 → 东西主路 → 南北主路到南口；畜舍、主屋、直売小屋各一条小路
    g.line("d", [(0, 31), (16, 31)], 2.2, only=set("g"))
    g.line("d", [(20.5, 31), (23.0, 29.6), (26.0, 28.0), (36.0, 28.0), (50.0, 28.0)], 2.0, only=set("g"))
    g.line("d", [(52.5, 19.0), (52.5, 24.5), (51.9, 27.0), (51.0, 30.0), (50.5, 33.0), (50.5, 64.0)], 2.4, only=set("g"))
    g.rect("d", 35, 25, 3, 2)                       # 主屋门前小路
    g.rect("d", 64, 16, 3, 1)                       # 直売小屋门前 → 往东挪一格接草场北口（北口让开栅栏立柱）
    g.rect("d", 65, 17, 2, 6)
    bridge_row = 30
    bridge_xs = [x for x in range(10, 26) if g.g[bridge_row][x] in "wh"]
    for x in bridge_xs:
        g.g[bridge_row][x] = "B"

    # 3. 房子（位置、门不动）
    g.building("S", 30, 15, 12, 10, "牧场主屋", "田所一家", (36, 24))
    g.building("K", 47, 10, 12, 9, "大畜舍", None, (53, 18))
    g.building("K", 61, 10, 6, 6, "干草棚", None, (64, 15))
    houses = [
        dict(name="牧场主屋", file=WLD + "house_牧场主屋.png", x=36.0, y=25.0, kind="house", rect=(30, 15, 12, 10)),
        dict(name="大畜舍", file=WLD + "house_大畜舍.png", x=53.0, y=19.0, kind="house", rect=(47, 10, 12, 9)),
        dict(name="干草棚", file=WLD + "house_干草棚.png", x=64.0, y=16.0, kind="house", rect=(61, 10, 6, 6)),
    ]

    # 4. 出口（同旧版）
    for fx, fy in ((36, 25), (53, 19), (64, 16)):   # 门前格在路上：铺成土路（同样能走、不能放），免得路中间露一块草
        g.g[fy][fx] = "d"
    g.exit([(0, 30), (0, 31), (0, 32)], "farm_formal", "农场", [2, 31])
    g.exit([(49, 63), (50, 63), (51, 63)], "shionone_beach", "潮音滩", [50, 61])

    items = []

    # 5. 水田三块（2×2 块拼）
    items += paddy(g, [(5, 37, 4, 9)], "西田")                                   # x5..12, y37..54
    items += paddy(g, [(26, 39, 9, 3), (28, 45, 8, 3), (30, 51, 7, 3)], "中田")   # 顺着河往东退
    items += paddy(g, [(58, 42, 7, 5)], "东田")                                  # x58..71, y42..51

    # 6. 放牧草场：立柱按固定间距排（西角柱 55.5，每节 2.34 格，8 节到东角柱 74.25），相邻两节共用一根柱；
    #    四角各一根短柱封口；北边空一节（立柱 64.88～67.22，格 65、66）接直売小屋小路
    xl = 55.5
    xr = round(xl + FENCE_STEP * 8, 3)
    fences = []
    fences += picket_run("草场栅栏", xl, 4, 22.9)
    fences += picket_run("草场栅栏", xl + FENCE_STEP * 5, 3, 22.9)
    fences += picket_run("草场栅栏", xl, 8, 37.9)
    for cx in (xl, xr):
        for cy in (22.9, 37.9):
            fences.append(dict(name="草场栅栏", file=WLD + "fence_ranch_white_post.png", x=cx, y=cy, kind="fence", node="围栏", snap=False))
    for xx in (xl, xr):
        y = 22.7                                    # 竖段顶头压进横段下沿，角上不留缝
        while y + 3.0 <= 37.9:
            fences.append(dict(name="草场栅栏", file=WLD + "fence_ranch_white_v.png", x=xx, y=y + 3.0, kind="fence", node="围栏", snap=False))
            y += 3.0
    items += fences
    for x in (65, 66):
        g.g[22][x] = "g"
    for xx in (55, 74):                             # 竖栅栏按规则只挡脚下一格，整段涂成设施格（同商店街院子）
        for yy in range(23, 38):
            if g.g[yy][xx] in "gd":
                g.g[yy][xx] = "p"
    items += [
        dict(name="饮水槽", file=SS + "stone_trough.png", x=59.8, y=26.0, kind="prop", node="设施"),
        dict(name="饲料槽", file=WLD + "feed_trough.png", x=68.8, y=26.0, kind="prop", node="设施", snap=False, scale=0.242),
        # 干草卷两堆（前排两个、后排一两个，前后紧挨着看着像垒成堆）；饲料槽美术在画，(68.8, 26) 先空着
        dict(name="干草卷_1", file=WLD + "hay_roll.png", x=66.8, y=33.0, kind="prop", node="设施", snap=False),
        dict(name="干草卷_2", file=WLD + "hay_roll.png", x=68.0, y=33.0, kind="prop", node="设施", snap=False),
        dict(name="干草卷_3", file=WLD + "hay_roll.png", x=67.4, y=32.05, kind="prop", node="设施", snap=False),
        dict(name="干草卷_4", file=WLD + "hay_roll.png", x=70.0, y=34.0, kind="prop", node="设施", snap=False),
        dict(name="干草卷_5", file=WLD + "hay_roll.png", x=71.2, y=34.0, kind="prop", node="设施", snap=False),
        dict(name="干草卷_6", file=WLD + "hay_roll.png", x=69.4, y=33.05, kind="prop", node="设施", snap=False),
        dict(name="干草卷_7", file=WLD + "hay_roll.png", x=70.6, y=33.05, kind="prop", node="设施", snap=False),
        dict(name="草场南绿篱_1", file=SS + "hedge_h_l6.png", x=63.0, y=40.0, kind="prop", node="灌木", snap=False),
        dict(name="草场南绿篱_2", file=SS + "hedge_h_l6.png", x=69.0, y=40.0, kind="prop", node="灌木", snap=False),
    ]

    # 7. 水车房 + 水车轮（河西岸，轮子挂在侧墙木轴上、伸到浅水上；动件先静止）
    # 2026-11-24 新图 3.34×3 格：对位点 art_work/ranch_parts_20261124/anchors.json（房子 base 底边中点、attach 轴头；轮子 pivot 轮心）
    wy = 22
    first_h = min(x for x in range(W) if g.g[wy][x] in "hw")
    hx = first_h + 1.4 - (209.0 - 107.0) / 64.0    # 轮心落在浅水里，房子贴着河岸
    items.append(dict(name="水车房", file=WLD + "watermill_house.png", x=round(hx, 2), y=wy + 1.0, kind="prop", node="设施",
                      snap=False, anchor=[107.0, 192.0], parts=[["watermill_wheel", [209.0, 83.6], [79.5, 79.0], 0.0]]))
    items += [
        dict(name="水车房木桶", file=SS + "barrel.png", x=round(hx - 2.3, 2), y=wy + 1.0, kind="prop", node="设施", snap=False),
        dict(name="水车房踏脚石", file=SS + "stepping_stones.png", x=round(hx, 2), y=wy + 2.2, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False),
        dict(name="水车房花丛", file=VC + "shrub_azalea_h132.png", x=round(hx - 6.6, 2), y=wy + 2.0, kind="prop", node="灌木"),
    ]

    # 8. 主屋门前、晾衣竿、斗虫角、直売小屋、畜舍门边
    items += [
        dict(name="主屋花盆左", file=V2 + "flower_pot.png", x=34.3, y=26.0, kind="prop", node="设施", snap=False),
        dict(name="主屋花盆右", file=V2 + "flower_pot.png", x=38.7, y=26.0, kind="prop", node="设施", snap=False),
        dict(name="主屋条凳", file=SS + "bench_log.png", x=31.8, y=26.3, kind="prop", node="设施", snap=False),
        dict(name="晾衣竿", file=SS + "clothesline_a.png", x=44.6, y=24.4, kind="prop", node="设施", snap=False, scale=0.241),
        dict(name="晾衣竿提篮", file=SS + "bucket_pail.png", x=46.4, y=24.6, kind="prop", node="设施", snap=False, scale=0.381),
        dict(name="日和的虫箱架", file=SS + "cage_rack.png", x=26.6, y=25.2, kind="prop", node="设施", snap=False, scale=0.274),
        dict(name="直売蔬菜筐_1", file=SS + "veg_crates.png", x=61.7, y=17.8, kind="prop", node="设施", snap=False),
        dict(name="直売蔬菜筐_2", file=SS + "veg_crates.png", x=62.95, y=17.8, kind="prop", node="设施", snap=False),
        dict(name="直売蔬菜筐_3", file=SS + "veg_crates.png", x=67.75, y=17.8, kind="prop", node="设施", snap=False),
        dict(name="直売价目板", file=SS + "menu_board_pic.png", x=60.4, y=17.8, kind="prop", node="设施", snap=False, scale=0.225),
        dict(name="畜舍双木桶", file=SS + "barrel_pair.png", x=48.3, y=20.2, kind="prop", node="设施", snap=False),
        dict(name="畜舍麻袋", file=SS + "sack_pile.png", x=58.6, y=19.6, kind="prop", node="设施", snap=False, scale=0.182),
    ]

    # 9. 东田边：稻草人、农具小屋（配木桶、麻袋、柴堆）、稻荷小祠
    items += [
        dict(name="稻草人", file=SS + "scarecrow.png", x=60.5, y=51.0, kind="prop", node="设施", snap=False),
        dict(name="农具棚", file=WLD + "tool_shed_open.png", x=68.4, y=56.0, kind="prop", node="设施", snap=False),
        dict(name="稻荷小祠", file=WLD + "prop_稻荷小祠.png", x=73.0, y=57.0, kind="prop", node="设施", snap=False),
    ]

    # 10. 南口石门柱一对（画牛的木牌美术在画，到了挂两柱中间），主路两对路灯
    items += [
        dict(name="牧场门柱左", file=WLD + "gate_post_stone.png", x=48.5, y=55.0, kind="prop", node="设施", snap=False),
        dict(name="牧场门柱右", file=WLD + "gate_post_stone.png", x=52.5, y=55.0, kind="prop", node="设施", snap=False),
        # 门楣横梁两头平段搭在门柱顶（柱高 122 像素），排序点放在柱脚稍下，画在门柱前面；挂式门牌挂在横梁铁环下（动件位）
        dict(name="牧场门楣", file=WLD + "ranch_gate_beam.png", x=50.5, y=55.05, kind="prop", node="设施", snap=False, shadow=False,
             anchor=[147.0, 60.0 + 122.0 + 3.2], parts=[["ranch_sign_hanging", [147.0, 52.0], [63.7, 0.0], 0.0]]),
    ]
    for i, (lx, ly) in enumerate([(48.2, 31.0), (52.8, 31.0), (48.2, 50.5), (52.8, 50.5)]):
        items.append(dict(name=f"主路路灯_{i+1}", file=V2 + "iron_lamp.png", x=lx, y=ly, kind="prop", node="设施", snap=False))

    # 11. 木桥 + 桥头四根石矮柱
    bx_mid = (bridge_xs[0] + bridge_xs[-1] + 1) / 2.0
    items.append(dict(name="新河木桥", file=SS + "bridge_wood.png", x=bx_mid, y=bridge_row + 0.5 - 56 / 64 + 128 / 64,
                      span=len(bridge_xs) + 1, kind="flat", layer="桥码头", node="木桥"))
    for i, (px, py) in enumerate([(bridge_xs[0] + 0.5, bridge_row - 0.4), (bridge_xs[0] + 0.5, bridge_row + 2.4),
                                  (bridge_xs[-1] + 0.5, bridge_row - 0.4), (bridge_xs[-1] + 0.5, bridge_row + 2.4)]):
        items.append(dict(name=f"桥头石柱_{i+1}", file=WLD + "gate_post_stone.png", x=px, y=py, kind="prop", node="设施", snap=False))

    # 12. 四边成片椎树林（北、西两段、西南、南中、东南、东）
    polys = [
        [(0, 0), (80, 0), (80, 6.4), (76.5, 6.6), (74, 5.4), (71.5, 6.6), (68, 8.2), (64.5, 7.6), (62, 7.0), (59, 7.4), (56, 8.0),
         (48, 8.6), (40, 7.8), (36.5, 6.6), (34, 5.4), (31.5, 6.6), (28, 8.0), (22, 8.8), (14, 7.6), (9, 8.4), (6.5, 6.4), (5, 5.6), (3, 6.4), (0, 7.0)],
        [(0, 5), (4.2, 6.5), (3.6, 14), (4.6, 21), (3.0, 27.4), (0, 27.6)],
        [(0, 34.2), (3.4, 35.5), (4.2, 44), (3.4, 52), (0, 54)],
        [(0, 54), (5, 56.6), (12, 58.2), (19, 58.8), (25.5, 58.2), (26.5, 64), (0, 64)],
        [(31.5, 64), (32, 59.2), (38, 58.6), (46.5, 59.6), (47.2, 64)],
        [(53.6, 64), (54, 60.4), (60, 59.6), (68, 60.2), (80, 58.2), (80, 64)],
        [(80, 5), (75.6, 6.5), (76.6, 16), (75.4, 28), (76.8, 40), (75.8, 50), (77.4, 58.4), (80, 58.4)],
    ]
    fmask, forest_items = edge_forest(g, polys)

    # 13. 能砍的树（栗、榉，和装饰树、林子不同品种）
    wild = [(15, 43, "zelkova"), (16, 48, "chestnut"), (16, 53, "chestnut"), (44, 32, "chestnut"), (49, 25, "chestnut"),
            (55, 44, "zelkova"), (55, 50, "chestnut"), (56, 55, "chestnut"), (71, 19, "zelkova"), (5, 16, "chestnut")]
    g.wood = {}
    for wx, wy2, sp in wild:
        g.g[wy2][wx] = "c"
        g.wood[f"{wx},{wy2}"] = sp
        items.append(dict(name=f"能砍的树_{wx}_{wy2}", file=WLD + f"wildtree_{sp}.png", x=wx + 0.5, y=wy2 + 1.0 - 2.0 / 16.0,
                          kind="wild_tree", node="能砍的树", item_id=f"wild_tree_{sp}", sway=3.0, fade=True, snap=False))

    # 14. 装饰树团（圆冠树 a、b 穿插镜像，2～3 棵一团）
    deco_trees = [
        (24.0, 22, "a", False), (27.6, 23, "b", True),                       # 主屋西、斗虫角后
        (26.2, 34, "a", True), (31.6, 34, "b", False),                       # 主路南
        (8.6, 22, "b", False),                                               # 水车房西
        (46.6, 46, "a", False),                                              # 中田东、主路西
        (21.6, 13, "a", False), (25.6, 14, "b", True),                       # 北草地西团
        (40.6, 12, "b", True), (44.6, 13, "a", False),                       # 北草地中团
        (11.0, 30, "b", True),                                               # 西口路北
        (59.6, 56, "b", False),                                              # 东田南
        (38.8, 34, "a", False),                                              # 主路南东
    ]
    grove_items = []
    for i, (tx, ty, v, fl) in enumerate(deco_trees):
        grove_items.append(dict(name=f"树团_{i+1}", file=SS + f"tree_round_{v}.png", x=tx, y=float(ty), kind="forest", node="林子", flip_h=fl))

    # 15. 北林缘一排绣球、杜鹃、大石（成组）；空草地灌木、花、芒草成组
    HY, AZ = VC + "shrub_hydrangea_h143.png", VC + "shrub_azalea_h132.png"
    SB, SM = V2 + "shrub_big.png", V2 + "shrub_small.png"
    BB, BM = SS + "boulder_big.png", SS + "boulder_mid.png"
    SU = SS + "meadow_susuki.png"
    decor = [
        # 北林缘
        (7.0, 10, HY), (9.6, 10, BM), (12.0, 10, AZ), (29.0, 10, HY), (31.6, 10, BB), (36.6, 10, AZ),
        (50.0, 9, HY), (52.6, 9, BM), (56.0, 9, AZ), (68.4, 10, HY), (71.0, 10, BM),
        # 西林缘、东林缘
        (6.0, 26, AZ), (6.4, 36, BM),  (74.0, 44, HY), (73.6, 52, BM),
        # 河边芒草（成组）
        (13.2, 13, SU), (13.0, 15, SU), (20.6, 16, SU), (21.5, 17, SU), (20.5, 25, SU), (12.8, 37, SU), (14.6, 38, SU),
        (20.4, 45, SU), (19.6, 47, SU),
        # 主路南树团下灌木花丛
        (29.0, 35, SB), (34.4, 35, SM), (24.0, 35, SM),
        # 主屋西、斗虫角旁
        (22.4, 25, SM), (28.8, 26, SB),
        # 北草地团间
        (30.6, 13, HY), (33.2, 13, SM),
        (10.6, 17, SB), (7.6, 30, SM),
        # 草场与东林间、东田西
        # 南北主路两侧（成对对齐）
        (47.5, 38, SB), (53.5, 38, SB), (47.5, 58, SM), (53.5, 58, SM),
        # 中田北、东
        (36.0, 37, SM), (44.6, 51, SB), (45.0, 41, SM),
        # 西田北、南
        (8.0, 35, SB), (12.6, 56, SM),
        # 东北、东田周边
        (67.6, 20, SB), (57.0, 39, SM), (66.0, 54, SM), (72.6, 41, SB),
        # 第二轮补空草地：西北、东北、主屋与畜舍之间、河西岸、家南边
        (9.6, 15, SB), (11.6, 16, SM),
        (68.5, 13, SB), (71.5, 14, HY), (73.6, 12, SM),
        (44.4, 18, HY), (44.2, 21, SM),
        (19.0, 51, SB), (21.2, 50, SU), (21.9, 52, SU), (18.6, 55, SM),
        (35.4, 31, SM), (30.6, 38, SM), (23.0, 31, SM), (42.6, 37, SB),
    ]
    # 河边芦苇（长在两岸浅水格上，成组）
    reed_n = 0
    for ry, side in ((7, "w"), (10, "w"), (18, "e"), (21, "e"), (35, "w"), (38, "w"), (47, "e"), (54, "w"), (57, "w")):
        hs = [x for x in range(W) if g.g[ry][x] == "h"]
        if not hs:
            continue
        hx2 = (min(hs) if side == "w" else max(hs)) + 0.5
        items.append(dict(name=f"河边芦苇_{reed_n}", file=SS + "reed_clump.png", x=hx2, y=ry + 1.0, kind="prop", node="芦苇", snap=False))
        reed_n += 1
    for i, (sx, sy, sf) in enumerate(decor):
        node = "大石" if "boulder" in sf else ("小草" if "susuki" in sf else "灌木")
        items.append(dict(name=f"景组_{i+1}", file=sf, x=sx, y=float(sy), kind="prop", node=node))
    flowers = [
        (25.0, 35.6), (30.6, 35.6), (33.2, 35.6), (21.6, 25.4), (9.0, 22.6), (14.0, 22.8),
        (34.6, 13.6), (35.8, 13.4), (47.0, 38.6), (54.0, 38.6), (48.0, 58.6), (53.0, 58.6),
        (57.4, 39.6), (45.6, 41.6), (12.0, 57.0), (67.0, 54.6), (7.6, 30.6), (40.0, 36.6), (41.2, 36.8),
        (10.6, 16.6), (69.8, 14.6), (43.4, 19.6), (45.2, 21.6), (20.0, 52.6), (29.4, 29.8), (34.0, 29.8),
        (36.6, 31.6), (24.2, 31.6), (31.8, 38.6),
    ]
    for i, (fx, fy) in enumerate(flowers):
        items.append(dict(name=f"白花组_{i+1}", file=V2 + "flower_white.png", x=fx, y=fy, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    # 16. 林子：按树图不透明像素遮盖 >= 0.5 的格标 f
    forest_items = protect(forest_items, items)
    cover = OV2.forest_cover(H, W, forest_items, lambda p: p)
    for y, x in zip(*np.nonzero(fmask & cover)):
        if g.g[y][x] == "g":
            g.g[y][x] = "f"
    gcover = OV2.forest_cover(H, W, grove_items, lambda p: p)
    for y, x in zip(*np.nonzero(gcover)):
        if g.g[y][x] == "g" and not _near_keep(x, y):
            g.g[y][x] = "f"
    items = forest_items + grove_items + items

    # 17. 对齐格子、生成清单；房子算屋顶放开格
    art, roofs, bare = [], [], []
    for hs in houses:
        art.append(OV2.make_art_entry(hs, hs["file"], BY_ART))
        left, top, fw, fh = hs["rect"]
        roofs.append([left, top, fw, fh])
        bare.extend(OV2.house_bare_cells(g, hs["file"], hs["x"], hs["y"], left, top, fw, fh))
    for it in items:
        it = OV2.snapped(it, it["file"], BY_ART)
        art.append(OV2.make_art_entry(it, it["file"], BY_ART))
    roof_open = OV2.compute_roof_open(g, roofs, bare)

    # 18. 地点（键不变）
    g.spots = {"牧场柜台": [36, 26], "畜舍门口": [53, 20]}
    for t, x, y in [("稻田（田所家的）", 35, 47), ("稻田", 9, 46), ("水车", hx, wy - 1), ("木桥", bx_mid, 33),
                    ("放牧草场", 64, 30), ("东田", 65, 47), ("★ 稻荷小祠", 74, 55), ("新河", 14, 8), ("← 农场", 5, 29.4), ("↓ 潮音滩", 50, 62.4)]:
        g.label(t, x, y)

    # 19. 补杂物区（开阔草地）
    g.debris_zones = [
        {"kind": "land", "rect": [5, 12, 3, 3]},
        {"kind": "land", "rect": [27, 13, 9, 2]},
        {"kind": "land", "rect": [41, 33, 6, 3]},
        {"kind": "land", "rect": [20, 26, 5, 2]},
        {"kind": "land", "rect": [4, 26, 4, 3]},
        {"kind": "land", "rect": [64, 6, 6, 2]},
    ]
    g.debris_zones = [z for z in g.debris_zones if z["rect"][2] > 0]

    OV2.export_v2(
        g, GL, (2, 31), art,
        heights=[], houses=roofs, roof_open=roof_open,
        ground={
            "grass_tex": V2 + "tex_grass.png",
            "dirt_tex": V2 + "tex_dirt.png",
            "stone_tex": V2 + "tex_plaza.png",
            "tex_world": 256.0,
            "tex_aspect": 1.5,
            "tex_mirror": True,
            "overlay": True,
        },
        version="v2_20261124_r1",
        default_area="field",
    )
    for i, r in enumerate(g.g):
        print("%2d" % i, "".join(r))


if __name__ == "__main__":
    main()
