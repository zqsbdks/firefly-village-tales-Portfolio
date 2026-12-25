# 芦花栈道第二版·第二轮（2026-11-24 按主管 5 条验收意见重修，走通用户外地图第二版框架 outdoor_v2.py + build_outdoor_v2.gd）。
# 1. 成片大团芦苇荡：使用新绘的 4 种四季大团芦苇丛（assets/map_reed_boardwalk/<季节>/reed_mass_{a..d}.png，宽 2.4~4.2 格、高 1.6~2.4 格，
#    装饰不能砍、按脚底挡路、随风摇曳），交错密叠铺满东西两片湿地，穗子连成一片，只留栈道、水道、小水面与通行口；
# 2. 湿地自然水道与泥岸：关闭石砌交界块（overlay=False），湖湾、萤川与湿地浅水水道统一使用自然泥岸（water_mask/water_edge），
#    去掉方形石砌水槽感；湿地水道与小水面浮睡莲、岸边点缀水边鸢尾，保留白鹭剪影空位；
# 3. 长直段栈道 + 连续栏杆：去掉一格一拐锯齿，改成 4 段长直段 + 3 处整洁拐弯，全程 2 格等宽，水面与芦苇段两侧设连续原木栏杆，
#    保留中段歇脚平台（长椅可坐 + 左右对称木花箱）与跨萤川木桥（钓台兼木桥）；
# 4. 萤川自然河岸与踏脚石：保持蜿蜒走向，自然泥岸不石砌，河道内点缀灰色踏脚石；
# 5. 东西空草地补景：西、东草地各增 2~3 棵一组的装饰树团（山毛榉/朴树，与能砍的榉/栗不同品种）、花灌木、景观石与白花组，
#    1080p 单屏除路和水外不留超过约 6×6 格的空草地，同时保留全部 9 处既有采集/捕虫/翻石/草丛点位与 6 棵能砍野树零重叠、全可达。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/reed_boardwalk_v2.py
import random
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
import grid_layout as GL  # noqa: E402
import outdoor_v2 as OV2  # noqa: E402

V2 = OV2.V2_ASSETS
SS = OV2.SS_ASSETS
WLD = OV2.WORLD_ASSETS
VC = "res://assets/map_village_c/spring/"
RB = "res://assets/map_reed_boardwalk/spring/"
_, BY_ART = OV2.load_rules()

W, H = 80, 40


def _in_poly(x, y, pts):
    inside = False
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def _build_edge_forest(polys, keep_free_cells, wild_coords):
    """四周边缘装饰林（单一品种山毛榉，错落密植、轮廓自然弯曲，避开出口、河口、采集点与能砍野树）。"""
    mask = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if any(_in_poly(x + 0.5, y + 0.5, p) for p in polys):
                if all(abs(x - fx) > 1 or abs(y - fy) > 1 for fx, fy in keep_free_cells):
                    mask[y, x] = True
    rng = random.Random(2026112402)
    items = []
    idx = 0
    row = 0
    y = 1.0
    while y <= H - 0.5:
        x = 1.5 + (1.5 if row % 2 == 1 else 0.0)
        while x <= W - 1.0:
            jx = round(x + rng.uniform(-0.55, 0.55), 2)
            jy = float(round(y + rng.uniform(-0.45, 0.45)))
            cx, cy = int(round(jx)), int(round(jy))
            if 0 <= cx < W and 0 <= cy < H and mask[cy, cx]:
                in_north_bay = (29 <= cx <= 61 and cy <= 7)
                in_south_gap = (36 <= cx <= 52 and cy >= 35)
                near_wild = any(abs(jx - wx) < 4.5 and abs(jy - wy) < 4.5 for wx, wy in wild_coords)
                if not in_north_bay and not in_south_gap and not near_wild:
                    big = ((idx * 7 + row * 3) % 3) != 0
                    f = SS + ("forest_beech_big.png" if big else "forest_beech_small.png")
                    items.append(dict(
                        name=f"林子树_{idx}",
                        file=f,
                        x=jx,
                        y=jy,
                        kind="forest",
                        node="林子",
                        flip_h=((idx * 11) % 5 == 0),
                    ))
                    idx += 1
            x += 3.0
        y += 1.9
        row += 1
    return mask, items


def _alpha_grid_16(rp, flip_h=False, cache={}):
    """按 1 世界单位（4 源像素）下采样不透明掩码，用于与 map_overlap_check.gd 一致的像素级避让。"""
    key = (rp, bool(flip_h))
    if key not in cache:
        im = Image.open(ROOT / rp.replace("res://", "")).convert("RGBA")
        if flip_h:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        arr = np.asarray(im)[..., 3] > 128
        h, w = arr.shape
        sh, sw = max(1, (h + 3) // 4), max(1, (w + 3) // 4)
        ys = np.minimum(np.arange(sh) * 4 + 2, h - 1)
        xs = np.minimum(np.arange(sw) * 4 + 2, w - 1)
        cache[key] = arr[np.ix_(ys, xs)]
    return cache[key]


def _stamp_occ(occ, rp, x, y, flip_h=False, span=None):
    """把已摆非林子物件写入 1 世界单位精度占用图（保证大团芦苇/树团绝不压到栏杆、桥、野树、大石等）。"""
    if span is not None:
        bw = int(round(span * 16))
        bh = 32
        x0 = int(round(x * 16 - bw / 2))
        y0 = int(round(y * 16 - bh))
        xa, ya = max(0, x0), max(0, y0)
        xb, yb = min(W * 16, x0 + bw), min(H * 16, y0 + bh)
        if xb > xa and yb > ya:
            occ[ya:yb, xa:xb] = True
        return
    m = _alpha_grid_16(rp, flip_h)
    mh, mw = m.shape
    x0 = int(round(x * 16 - mw / 2.0))
    y0 = int(round(y * 16 - mh))
    xa, ya = max(0, x0), max(0, y0)
    xb, yb = min(W * 16, x0 + mw), min(H * 16, y0 + mh)
    if xb > xa and yb > ya:
        occ[ya:yb, xa:xb] |= m[ya - y0:yb - y0, xa - x0:xb - x0]


def _overlap_units(occ, rp, x, y, flip_h=False):
    m = _alpha_grid_16(rp, flip_h)
    mh, mw = m.shape
    x0 = int(round(x * 16 - mw / 2.0))
    y0 = int(round(y * 16 - mh))
    xa, ya = max(0, x0), max(0, y0)
    xb, yb = min(W * 16, x0 + mw), min(H * 16, y0 + mh)
    if xb <= xa or yb <= ya:
        return 0
    return int(np.count_nonzero(occ[ya:yb, xa:xb] & m[ya - y0:yb - y0, xa - x0:xb - x0]))


def main():
    g = GL.Grid("reed_boardwalk", "芦花栈道", W, H, area="waterside")

    # 1. 北边天镜湖湖湾（保持原位置与形状，自然泥岸）
    g.poly("w", [(30, 0), (60, 0), (60, 6), (50, 8), (40, 7), (30, 5)])

    # 2. 两大片湿地芦苇荡底面（r：深湿地草地，轮廓有机丰满，直抵河岸与湖湾）
    g.poly("r", [(21, 6), (39, 7), (58, 8), (62, 22), (60, 35), (44, 36), (29, 34), (19, 22)])

    # 3. 萤川（保持原蜿蜒走向，自然泥岸，不石砌）
    g.river([(46, 7), (44, 16), (48, 26), (46, 34), (50, 40)], 2.4)

    # 4. 芦苇荡内部的弯曲湿地水道与自然小水面（h 浅水，走自然泥岸 water_mask/water_edge，不要石砌水槽）
    # ① 西北弯曲细水道
    g.line("h", [(24, 12.5), (27, 13.5), (29.5, 13.0)], 1.2, only=set("rg"))
    # ② 歇脚平台西南侧弯月形小水面（浮睡莲，北岸留白鹭剪影空位）
    g.line("h", [(24.5, 23.0), (27.5, 24.0), (29.5, 24.5)], 1.5, only=set("rg"))
    g.ellipse("h", 27, 24, 2.6, 1.5, only=set("rg"))
    # ③ 西南小水洼（浮睡莲）
    g.ellipse("h", 28, 31.5, 2.0, 1.3, only=set("rg"))
    # ④ 东片芦苇荡：从萤川弯出一条自然支流小水面伸进芦苇荡
    g.line("h", [(48.5, 18.0), (52.5, 17.5), (56.5, 18.5), (58.5, 21.0)], 1.3, only=set("rg"))
    g.ellipse("h", 56.5, 21.5, 2.3, 1.4, only=set("rg"))

    # 5. 西侧捕虫草地（高草 y，保持原位置）
    g.ellipse("y", 14, 22, 5, 4)

    # 6. 栈道：4 段长直段 + 3 处整洁 90° 拐弯（全程 2 格等宽，去锯齿）+ 中段歇脚平台 + 跨萤川木桥
    # 6a. 北段跨湖湾木栈道（水面上标 B，x=35..36, y=0..6）
    for by in range(0, 7):
        for bx in (35, 36):
            g.g[by][bx] = "B"

    walk_v_cells = set()
    walk_h_cells = set()

    def add_v(xs, ys):
        for cy in ys:
            for cx in xs:
                walk_v_cells.add((cx, cy))

    def add_h(xs, ys):
        for cy in ys:
            for cx in xs:
                walk_h_cells.add((cx, cy))

    # 段 1：北长直段 (x=35..36, y=0..11)
    add_v(range(35, 37), range(0, 10))
    # 拐弯 1：往西长横段 (x=31..36, y=10..11)
    add_h(range(31, 37), range(10, 12))
    # 段 2：中西长直段 (x=31..32, y=12..25)，贯穿歇脚平台西口
    add_v(range(31, 33), range(12, 25))
    # 中段歇脚平台 (x=33..40, y=17..21，西接 x=31..32，东接跨河木桥 x=41..51)
    add_h(range(33, 41), range(17, 22))
    # 拐弯 2：往东横段 (x=31..37, y=25..26)
    add_h(range(31, 38), range(25, 27))
    # 段 3：中南长直段 (x=36..37, y=27..32)
    add_v(range(36, 38), range(27, 32))
    # 拐弯 3：往东横段 (x=36..42, y=32..33)
    add_h(range(36, 43), range(32, 34))
    # 段 4：南长直段 (x=41..42, y=34..38) 直通南口
    add_v(range(41, 43), range(34, 39))

    walk_v_cells -= walk_h_cells
    boardwalk_all = walk_v_cells | walk_h_cells

    for cx, cy in boardwalk_all:
        if g.g[cy][cx] not in "Bo":
            g.g[cy][cx] = "g"

    # 6b. 跨萤川木桥（钓台兼木桥，x=41..51, y=20..21）
    for by in (20, 21):
        for bx in range(41, 52):
            if g.g[by][bx] in "wh":
                g.g[by][bx] = "B"
            elif g.g[by][bx] != "o":
                g.g[by][bx] = "g"

    # 南口入口土路过渡（接千年杉林北口）
    for cx in (41, 42, 43):
        g.g[39][cx] = "d"

    # 7. 出口（保持与原图完全一致）
    g.exit([(35, 0), (36, 0), (37, 0)], "mirror_lake", "天镜湖", [36, 2])
    g.exit([(41, 39), (42, 39), (43, 39)], "cedar_forest", "千年杉林", [42, 37])
    for cx in (35, 36, 37):
        g.g[0][cx] = "o"
    for cx in (41, 42, 43):
        g.g[39][cx] = "o"

    # 8. 保护既有 9 处采集/捕虫/翻石/草丛点位与 2 处地图点位 + 通达路径全部可走
    keep_free = [
        (41, 9), (25, 34),                # meadow_32, meadow_33
        (38, 34), (67, 3), (6, 7),        # forage_reed_boardwalk_1..3
        (5, 36), (64, 27),                # stone_reed_boardwalk_1..2
        (30, 6), (19, 24),                # bush_reed_boardwalk_1..2
        (44, 21), (54, 30),               # 钓台, 芦苇丛里的旧小船
        (36, 2), (42, 37),                # 落脚点
    ]
    for fx, fy in keep_free:
        if g.g[fy][fx] in "whf":
            g.g[fy][fx] = "g"

    # 9. 6 棵能砍的野树（榉 zelkova / 栗 chestnut，与装饰林/装饰树团不同品种，立在开阔草地上不贴林子边）
    wild_list = [
        (12, 14, "zelkova"),
        (14, 28, "chestnut"),
        (20, 32, "chestnut"),
        (32, 35, "zelkova"),
        (64, 15, "chestnut"),
        (62, 30, "chestnut"),
    ]
    wild_coords = [(wx + 0.5, wy + 1.0) for wx, wy, _ in wild_list]

    # 10. 四周边缘装饰林（山毛榉，轮廓弯曲自然）
    edge_polys = [
        [(0, 0), (30, 0), (30, 3.2), (16, 4.0), (0, 5.5)],
        [(0, 5), (5.5, 7), (6.5, 18), (5.0, 28), (4.5, 34), (0, 37)],
        [(71, 0), (80, 0), (80, 40), (64, 40), (66, 34), (70, 25), (69, 13), (71, 5)],
        [(0, 37), (38, 37), (39, 40), (0, 40)],
        [(53, 37), (66, 37), (66, 40), (52, 40)],
    ]
    edge_mask, edge_items = _build_edge_forest(edge_polys, keep_free, wild_coords)

    # 10b. 东西草地装饰树团（每组 2~3 棵，用朴树 forest_enoki_small / 山毛榉 forest_beech_small，
    #       与能砍的榉/栗不同品种；把超过 6×6 格的空草地自然分成温馨景组，避开全部采集点与野树）
    meadow_clump_trees = [
        # 西北树团（2 棵，位于 (12,14) 榉树东北侧与北林之间）
        (17.5, 9.0, SS + "forest_enoki_small.png", False),
        (19.5, 10.0, SS + "forest_beech_small.png", True),
        # 西中北树团（2 棵，靠西林与捕虫草地西北）
        (8.5, 11.0, SS + "forest_enoki_small.png", True),
        # 西南树团（2 棵，捕虫草地西南与南林之间，避开 stone_1 (5,36)）
        (8.5, 31.0, SS + "forest_enoki_small.png", False),
        (10.5, 32.0, SS + "forest_beech_small.png", True),
        # 东北树团（2 棵，北湖湾东草地，避开 forage_2 (67,3) 与 (64,15) 栗树）
        (64.5, 8.0, SS + "forest_enoki_small.png", False),
        (66.5, 9.0, SS + "forest_beech_small.png", True),
        # 东中树团（2 棵，两棵东侧栗树之间靠东林，避开 stone_2 (64,27)）
        (66.0, 22.0, SS + "forest_enoki_small.png", True),
        (68.0, 23.0, SS + "forest_beech_small.png", False),
    ]
    clump_items = []
    for i, (tx, ty, tf, fl) in enumerate(meadow_clump_trees):
        clump_items.append(dict(
            name=f"林子景团_{i+1}",
            file=tf,
            x=tx,
            y=ty,
            kind="forest",
            node="林子",
            flip_h=fl,
            sway=3.0,
            fade=True,
        ))

    cover = OV2.forest_cover(H, W, edge_items, lambda p: p)
    for y, x in zip(*np.nonzero(edge_mask & cover)):
        if g.g[y][x] == "g":
            g.g[y][x] = "f"

    items = list(edge_items) + clump_items

    # 11. 铺木栈道与歇脚平台地板（统一使用无缝对齐木板 boardwalk_deck，南沿外边用 boardwalk_deck_s 收口，像一整块平台）
    for cx, cy in sorted(boardwalk_all):
        is_south_edge = (cx, cy + 1) not in boardwalk_all and cy < H - 1
        fname = "boardwalk_deck_s.png" if is_south_edge else "boardwalk_deck.png"
        items.append(dict(
            name=f"栈道木板_{cx}_{cy}",
            file=RB + fname,
            x=cx + 0.5,
            y=float(cy + 1),
            kind="flat",
            layer="贴地",
            node="贴地",
            snap=False,
            shadow=False,
        ))

    # 12. 跨萤川木桥（钓台兼木桥，桥码头层，整张等比跨河）
    items.append(dict(
        name="萤川木桥",
        file=SS + "bridge_wood.png",
        x=46.5,
        y=22.0,
        span=11.0,
        kind="flat",
        layer="桥码头",
        node="木桥",
    ))

    # 13. 栈道单排原木栏杆 + 转角单柱（每边严格一排栏杆，横竖拐角只留一根转角柱 rail_log_post，杜绝双层柱）
    rail_h_list = []
    rail_v_list = []
    rail_p_list = []

    # 13a. 段 1：北跨水与入苇长直段 (x=35..36, y=1..9) 两侧单排竖栏
    for ry in range(2, 10):
        rail_v_list.append((34.5, float(ry)))       # 西侧单排 y=2..9
    for ry in range(2, 8):
        rail_v_list.append((37.5, float(ry)))       # 东侧跨水段单排 y=2..7（y=8..9 留口进中央芦苇去 meadow_32）
    rail_v_list.append((37.5, 11.0))                # 拐弯 1 东外沿单排
    rail_v_list.append((37.5, 12.0))

    # 13b. 拐弯 1 横段 (x=31..36, y=10..11) 北、南单排横栏 + 转角单柱
    rail_p_list.append((30.5, 10.0))                # 西北外转角单柱
    for rx in (31, 32, 33):
        rail_h_list.append((rx + 0.5, 10.0))        # 北沿单排
    rail_p_list.append((34.5, 10.0))                # 北内转角单柱
    rail_p_list.append((33.5, 13.0))                # 南内转角单柱
    for rx in (34, 35, 36):
        rail_h_list.append((rx + 0.5, 13.0))        # 南沿单排
    rail_p_list.append((37.5, 13.0))                # 东南外转角单柱

    # 13c. 段 2：中西长直段 (x=31..32, y=11..26) 两侧单排竖栏
    for ry in range(11, 28):
        rail_v_list.append((30.5, float(ry)))       # 西侧连续单排 y=11..27
    for ry in (14, 15, 16):
        rail_v_list.append((33.5, float(ry)))       # 东侧单排接平台北角
    rail_v_list.append((33.5, 24.0))                # 东侧单排（平台南下到拐弯 2）

    # 13d. 中段歇脚平台三面单排栏杆 + 转角单柱 (x=33..40, y=17..21)
    rail_p_list.append((33.5, 17.0))                # 平台西北角柱
    for rx in range(34, 41):
        rail_h_list.append((rx + 0.5, 17.0))        # 平台北沿单排
    rail_p_list.append((41.5, 17.0))                # 平台东北角柱
    for ry in (18, 19):
        rail_v_list.append((41.5, float(ry)))       # 平台东沿单排（y=20..21 接木桥）
    rail_p_list.append((33.5, 23.0))                # 平台西南角柱
    for rx in range(34, 41):
        rail_h_list.append((rx + 0.5, 23.0))        # 平台南沿单排
    rail_p_list.append((41.5, 23.0))                # 平台东南角柱

    # 13e. 拐弯 2 横段 (x=31..37, y=25..26) 北、南单排横栏 + 转角单柱
    rail_p_list.append((33.5, 25.0))                # 内角柱
    for rx in (34, 35, 36, 37):
        rail_h_list.append((rx + 0.5, 25.0))        # 北沿单排
    rail_p_list.append((38.5, 25.0))                # 东北外角柱
    rail_p_list.append((30.5, 28.0))                # 西南外角柱
    for rx in (31, 32, 33, 34):
        rail_h_list.append((rx + 0.5, 28.0))        # 南沿单排
    rail_p_list.append((35.5, 28.0))                # 内角柱

    # 13f. 段 3：中南长直段 (x=36..37, y=27..31) 两侧单排竖栏
    for ry in range(29, 35):
        rail_v_list.append((35.5, float(ry)))       # 西侧连续单排
    for ry in range(26, 32):
        rail_v_list.append((38.5, float(ry)))       # 东侧连续单排

    # 13g. 拐弯 3 横段 (x=36..42, y=32..33) 北、南单排横栏 + 转角单柱（留 (38,34) 采集点畅通）
    rail_p_list.append((38.5, 32.0))                # 内角柱
    for rx in (39, 40, 41, 42):
        rail_h_list.append((rx + 0.5, 32.0))        # 北沿单排
    rail_p_list.append((43.5, 32.0))                # 东北外角柱
    rail_p_list.append((35.5, 35.0))                # 西南外角柱
    for rx in (36, 37, 39):
        rail_h_list.append((rx + 0.5, 35.0))        # 南沿单排
    rail_p_list.append((40.5, 35.0))                # 内角柱

    # 13h. 段 4：南长直段 (x=41..42, y=34..38) 两侧单排竖栏
    for ry in (36, 37, 38):
        rail_v_list.append((40.5, float(ry)))       # 西侧单排
    for ry in range(33, 39):
        rail_v_list.append((43.5, float(ry)))       # 东侧单排

    for i, (rx, ry) in enumerate(rail_h_list):
        items.append(dict(name=f"栈道横栏_{i+1}", file=WLD + "rail_log_h.png", x=rx, y=ry, kind="fence", node="篱笆", snap=False))
    for i, (rx, ry) in enumerate(rail_v_list):
        items.append(dict(name=f"栈道竖栏_{i+1}", file=RB + "rail_log_v_single.png", x=rx, y=ry, kind="fence", node="篱笆", snap=False))
    for i, (rx, ry) in enumerate(rail_p_list):
        items.append(dict(name=f"栈道角柱_{i+1}", file=RB + "rail_log_post.png", x=rx, y=ry, kind="fence", node="篱笆", snap=False))

    # 14. 歇脚平台摆设：正中木长椅 + 左右对称木花箱（保留，前排 y=20..21 留足 2 格通行）
    items.append(dict(name="歇脚平台长椅", file=SS + "park_bench.png", x=37.0, y=19.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="歇脚平台花箱左", file=SS + "planter_box_wood.png", x=34.5, y=19.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="歇脚平台花箱右", file=SS + "planter_box_wood.png", x=39.5, y=19.0, kind="prop", node="设施", snap=False))

    # 15. 栈道南口无字木牌（主管定用现有 lore_sign）+ 入口杜鹃花丛
    items.append(dict(name="栈道入口木牌", file=WLD + "lore_sign.png", x=44.6, y=36.6, kind="prop", node="设施", snap=False))
    items.append(dict(name="南口花丛", file=VC + "shrub_azalea_h132.png", x=45.5, y=39.0, kind="prop", node="灌木"))

    # 16. 芦苇丛里的旧小船（隐藏点 [54, 30] 旁）
    items.append(dict(name="芦苇旧小船", file=SS + "rowboat_sand.png", x=57.0, y=30.0, kind="prop", node="设施", snap=False))

    # 17. 摆放 6 棵能砍的野树
    g.wood = {}
    for wx, wy, sp in wild_list:
        g.g[wy][wx] = "c"
        g.wood[f"{wx},{wy}"] = sp
        items.append(dict(
            name=f"能砍的树_{wx}_{wy}",
            file=WLD + f"wildtree_{sp}.png",
            x=wx + 0.5,
            y=wy + 1.0 - 2.0 / 16.0,
            kind="wild_tree",
            node="能砍的树",
            item_id=f"wild_tree_{sp}",
            sway=3.0,
            fade=True,
            snap=False,
        ))

    # 18. 林缘与东西草地成组花灌木、景观大石（消除东西 > 6×6 空草地）
    border_flowers = [
        # 北西林缘
        (10.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (14.5, 4.5, VC + "shrub_azalea_h132.png"),
        (25.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        # 西林缘 & 西草地景组灌木
        (6.5, 16.5, VC + "shrub_azalea_h132.png"),
        (17.0, 11.5, V2 + "shrub_small.png"),
        (8.2, 13.8, V2 + "shrub_small.png"),
        (16.5, 34.5, VC + "shrub_hydrangea_h143.png"),
        (13.5, 35.0, V2 + "shrub_small.png"),
        (4.5, 35.0, VC + "shrub_hydrangea_h143.png"),
        # 东林缘 & 东草地景组灌木
        (63.0, 10.0, VC + "shrub_azalea_h132.png"),
        (68.0, 13.5, V2 + "shrub_small.png"),
        (67.5, 25.0, VC + "shrub_hydrangea_h143.png"),
        (64.5, 24.0, V2 + "shrub_small.png"),
        # 南林缘矮灌木收边
        (25.5, 37.5, V2 + "shrub_small.png"),
        (36.5, 37.5, V2 + "shrub_small.png"),
        (56.5, 37.5, V2 + "shrub_small.png"),
        (61.5, 37.5, V2 + "shrub_small.png"),
    ]
    for i, (fx, fy, ff) in enumerate(border_flowers):
        items.append(dict(name=f"林缘花木_{i+1}", file=ff, x=fx, y=fy, kind="prop", node="灌木"))

    border_boulders = [
        (19.5, 4.5, SS + "boulder_big.png"),
        (28.5, 4.5, SS + "boulder_big.png"),
        (61.5, 1.5, SS + "boulder_big.png"),
        (64.5, 1.5, SS + "boulder_mid.png"),
        (67.5, 1.5, SS + "boulder_big.png"),
        (8.0, 24.5, SS + "boulder_mid.png"),
        (18.5, 16.5, SS + "boulder_mid.png"),
        (62.5, 20.5, SS + "boulder_mid.png"),
    ]
    for i, (bx, by, bf) in enumerate(border_boulders):
        items.append(dict(name=f"林缘大石_{i+1}", file=bf, x=bx, y=by, kind="prop", node="大石"))

    # 19. 萤川河中踏脚石、岸边圆石与湿地睡莲（贴地层，不挡路、不影响钓鱼）
    river_stones = [
        # 萤川河道内灰色踏脚石（照效果图）
        (46.0, 11.2, SS + "pond_stones_b.png"),
        (45.3, 13.8, SS + "stepping_stones.png"),
        (44.8, 16.5, SS + "pond_stones_b.png"),
        (45.5, 18.8, SS + "stepping_stones.png"),
        (47.2, 24.2, SS + "stepping_stones.png"),
        (48.0, 27.6, SS + "pond_stones_b.png"),
        (46.8, 31.4, SS + "stepping_stones.png"),
        (47.5, 34.8, SS + "pond_stones_b.png"),
        (49.2, 37.5, SS + "stepping_stones.png"),
        # 湖湾与自然湿地岸边少量圆石点缀
        (56.0, 7.2, SS + "pond_stones_a.png"),
        (59.0, 6.2, SS + "pond_stones_b.png"),
        (43.5, 9.2, SS + "pond_stones_b.png"),
        (25.8, 23.0, SS + "pond_stones_b.png"),
        (56.5, 32.5, SS + "pond_stones_a.png"),
    ]
    for i, (sx, sy, sf) in enumerate(river_stones):
        items.append(dict(name=f"河石_{i+1}", file=sf, x=sx, y=sy, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    lily_spots = [
        (26.8, 24.4, SS + "lily_pads_a.png"),
        (28.5, 24.8, SS + "lily_pads_b.png"),
        (27.8, 31.6, SS + "lily_pads_a.png"),
        (29.0, 32.1, SS + "lily_pads_b.png"),
        (26.8, 13.4, SS + "lily_pads_b.png"),
        (53.2, 18.0, SS + "lily_pads_a.png"),
        (56.8, 21.8, SS + "lily_pads_b.png"),
    ]
    for i, (lx, ly, lf) in enumerate(lily_spots):
        items.append(dict(name=f"湿地睡莲_{i+1}", file=lf, x=lx, y=ly, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    rng_grass = random.Random(20261124)
    gi = 0
    for cy in range(18, 27):
        for cx in range(9, 20):
            if g.g[cy][cx] == "y" and rng_grass.random() < 0.36:
                items.append(dict(
                    name=f"长草_{gi+1}",
                    file=VC + "tuft_grass_b_h68.png",
                    x=cx + 0.5 + rng_grass.uniform(-0.15, 0.15),
                    y=cy + 0.9,
                    kind="flat",
                    layer="贴地",
                    node="长草",
                    snap=False,
                    shadow=False,
                ))
                gi += 1

    # 东西草地成组白花点缀（配合树团与灌木打破大片空草地）
    meadow_flowers = [
        (10.5, 7.5), (12.0, 7.8),
        (15.5, 13.5), (17.0, 13.8),
        (8.5, 28.0), (10.0, 28.3),
        (17.5, 29.5), (19.0, 29.8),
        (23.5, 35.5), (25.0, 35.8),
        (61.5, 6.5), (63.0, 6.8),
        (62.0, 12.5), (63.5, 12.8),
        (65.0, 26.0), (66.5, 26.3),
        (60.5, 33.5), (62.0, 33.8),
    ]
    for i, (fx, fy) in enumerate(meadow_flowers):
        items.append(dict(name=f"草地白花_{i+1}", file=V2 + "flower_white.png", x=fx, y=fy, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    # 20. 建立非林子物件的 1 世界单位占用图（栏杆、木桥、长椅、花箱、木牌、旧小船、大石、能砍野树）
    #     用于确保大团芦苇（node="林子"）之间可以自然叠成连绵芦苇荡，但绝不压住任何非林子摆设！
    occ_non_forest = np.zeros((H * 16, W * 16), dtype=bool)
    for it in items:
        layer = it.get("layer", "摆设")
        if layer not in ("摆设", "桥码头"):
            continue
        if it.get("node") in ("林子", "灌木"):
            continue
        _stamp_occ(occ_non_forest, it["file"], it["x"], it["y"], it.get("flip_h", False), it.get("span"))
        if it.get("kind") == "wild_tree":
            for dx in (-0.35, 0.0, 0.35):
                _stamp_occ(occ_non_forest, it["file"], it["x"] + dx, it["y"] - 0.8, it.get("flip_h", False), None)

    # 21. 两大片自然错落的湿地芦苇荡（打破横带货架感：不对齐整行 y、相邻排左右错半丛、前后距变化、4 种形状与镜像穿插、
    #     外轮廓正弦波浪弯曲、靠水道与栈道边缘疏朗留出泥岸和水面）
    import math
    reed_a = RB + "reed_mass_a.png"
    reed_b = RB + "reed_mass_b.png"
    reed_c = RB + "reed_mass_c.png"
    reed_d = RB + "reed_mass_d.png"
    rng_reed = random.Random(2026112499)
    egret_clear = [(27.0, 21.8, 1.8), (57.5, 7.6, 2.0)]

    walk_corridors = set()
    for cx in range(37, 43):
        for cy in (8, 9, 10):
            walk_corridors.add((cx, cy))
    for cy in range(20, 31):
        for cx in (52, 53):
            walk_corridors.add((cx, cy))
    for fx, fy in keep_free:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                walk_corridors.add((fx + dx, fy + dy))

    ri = 0
    row_idx = 0
    ry = 7.4
    while ry <= 35.8:
        # 相邻两排左右错半丛，且每排基础偏移随机变化
        x_shift = (1.15 if row_idx % 2 == 1 else 0.0) + rng_reed.uniform(-0.35, 0.35)
        rx = 20.0 + x_shift
        while rx <= 61.0:
            # 关键：不做整行对齐，每丛独立随机前后/左右错开彻底消除货架线；
            # 同时避开小数部分 (0.00, 0.42) 区间，避免脚底格落在下方仅盖住 < 40% 导致空气墙。
            jx = round(rx + rng_reed.uniform(-0.68, 0.68), 2)
            jy = round(ry + rng_reed.uniform(-0.56, 0.56), 2)
            frac = jy - math.floor(jy)
            if 0.0 < frac < 0.45:
                jy = round(math.floor(jy) + 0.48, 2) if frac >= 0.22 else float(math.floor(jy))
            cx, cy = int(jx), int(jy - 0.1)
            if 0 <= cx < W and 0 <= cy < H and g.g[cy][cx] == "r":
                # 有机弯曲外轮廓：用平滑波浪收束最外圈，去掉直边
                edge_wave = 1.6 * math.sin(jy * 0.42 + 0.7) + 0.9 * math.cos(jx * 0.33)
                near_outer = (
                    jx < 22.0 + edge_wave or jx > 59.0 + edge_wave * 0.8
                    or jy < 8.2 + 0.7 * math.sin(jx * 0.4)
                    or jy > 34.4 + 0.7 * math.cos(jx * 0.4)
                )
                near_water = any(
                    0 <= cx + dx < W and 0 <= cy + dy < H and g.g[cy + dy][cx + dx] in "wh"
                    for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                )
                near_boardwalk = any(
                    (cx + dx, cy + dy) in boardwalk_all
                    for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                )
                near_boardwalk_2 = any(
                    (cx + dx, cy + dy) in boardwalk_all
                    for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)
                )
                in_corridor = (cx, cy) in walk_corridors or (cx, cy) in boardwalk_all
                in_egret = any((jx - ex) ** 2 + (jy - ey) ** 2 < er ** 2 for ex, ey, er in egret_clear)

                # 靠外轮廓、水道、栈道边缘适当疏一点，露出泥岸与水面
                skip_edge = (near_outer and rng_reed.random() < 0.38) or (near_water and rng_reed.random() < 0.34) or (near_boardwalk_2 and rng_reed.random() < 0.25)
                if not in_corridor and not in_egret and not near_boardwalk and not skip_edge:
                    # 边缘/水边优先用圆润或紧凑型 (b, c)；深处 4 种穿插（宽带 d 少量穿插防横条）
                    if near_outer or near_water or near_boardwalk_2:
                        pool = [reed_c, reed_b, reed_a]
                    else:
                        pool = [reed_b, reed_a, reed_c, reed_b, reed_a, reed_d]
                    pick = rng_reed.choice(pool)
                    order = [pick, reed_b, reed_c]
                    flip = rng_reed.random() < 0.42
                    for rp in order:
                        if _overlap_units(occ_non_forest, rp, jx, jy, flip) <= 2:
                            items.append(dict(
                                name=f"林子芦苇_{ri+1}",
                                file=rp,
                                x=jx,
                                y=jy,
                                kind="forest",
                                layer="摆设",
                                node="林子",
                                flip_h=flip,
                                sway=4.0,
                                fade=False,
                                snap=False,
                                shadow=False,
                            ))
                            ri += 1
                            break
            rx += rng_reed.uniform(1.85, 2.35)
        ry += rng_reed.uniform(1.12, 1.58)
        row_idx += 1

    # 21b. 河岸与湖湾水边鸢尾（iris_water.png，node="芦苇"，不挡路，只摆在不会碰芦苇大团和栏杆的水岸空位）
    occ_all_props = occ_non_forest.copy()
    for it in items:
        if it.get("layer", "摆设") == "摆设" and it.get("node") in ("林子", "灌木"):
            _stamp_occ(occ_all_props, it["file"], it["x"], it["y"], it.get("flip_h", False))

    iris_candidates = [
        (33.2, 6.2), (42.8, 8.2), (53.5, 8.2), (57.2, 7.2),
        (43.2, 13.5), (49.5, 14.5), (44.0, 25.5), (50.2, 27.5),
        (44.2, 33.0), (51.0, 35.0),
    ]
    ii = 0
    for ix, iy in iris_candidates:
        rp = SS + "iris_water.png"
        if _overlap_units(occ_all_props, rp, ix, iy, False) <= 2:
            _stamp_occ(occ_all_props, rp, ix, iy, False)
            items.append(dict(
                name=f"水边鸢尾_{ii+1}",
                file=rp,
                x=ix,
                y=iy,
                kind="prop",
                layer="摆设",
                node="芦苇",
                sway=3.0,
                snap=False,
                shadow=False,
            ))
            ii += 1

    # 22. 格子对齐并生成 art 清单
    snapped_items = [OV2.snapped(it, it["file"], BY_ART) for it in items]
    art = [OV2.make_art_entry(it, it["file"], BY_ART) for it in snapped_items]

    # 23. 地点（保留原有全部点位键，确保都在可走格上）
    g.spots = {
        "钓台": [44, 21],
        "芦苇丛里的旧小船": [54, 30],
    }

    # 24. 补杂物区（全在开阔可走草地上，避开林子、树团、芦苇荡、水、栈道、野树、大石与点位）
    g.debris_zones = [
        {"kind": "land", "rect": [11, 6, 5, 4]},
        {"kind": "land", "rect": [7, 17, 3, 5]},
        {"kind": "land", "rect": [12, 29, 4, 3]},
        {"kind": "land", "rect": [61, 11, 4, 3]},
        {"kind": "land", "rect": [61, 17, 3, 2]},
        {"kind": "land", "rect": [61, 32, 3, 2]},
    ]

    # 25. 导出：关闭石砌交界块（overlay=False），湖湾、萤川与湿地水道均采用自然泥岸（water_mask/water_edge）
    OV2.export_v2(
        g, GL, (42, 37), art,
        heights=[],
        ground={
            "grass_tex": V2 + "tex_grass.png",
            "dirt_tex": V2 + "tex_dirt.png",
            "stone_tex": V2 + "tex_plaza.png",
            "tex_world": 256.0,
            "tex_aspect": 1.5,
            "tex_mirror": True,
            "overlay": False,
            "stone_water_mask": VC + "water_mask.png",
            "stone_water_edge": VC + "water_edge.png",
        },
        version="v2_20261124_r3",
        default_area="waterside",
    )


if __name__ == "__main__":
    main()
