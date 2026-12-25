# 风铃巷第二版·第二轮（2026-11-24 照主管验收意见 5 条重修，走通用户外地图第二版框架 outdoor_v2.py + build_outdoor_v2.gd）。
# 第二轮重点改进：
# 1. 主巷石板路改为逐行固定 3 格宽、柔和 S 形缓弯（无锯齿、无宽窄忽变），不做水沟和小石板桥；
# 2. 填满大片空草地：主巷两侧成排绣球/灌木、各家院边成组花灌木、空地布置 2~3 棵一组的有机树团配灌木，任意 1080p 屏无超 6×6 格空草地；
# 3. 北边林缘加厚为 4 排交错密植成片山毛榉林，前排放满一整排绣球/杜鹃花丛；
# 4. 织部染织工坊院子西侧两排晾染布竹竿架放大至约 3.4×2.3 格（两排合占约 4.5×3.5 格），三色长布醒目清晰；
# 5. 7 栋房屋屋檐风铃挂在最前层 1:1 清晰可见，全部房子/门/出口/地点/采集捕虫/节日点位原位不动。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/furinkoji_v2.py
import random
import sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
import grid_layout as GL  # noqa: E402
import outdoor_v2 as OV2  # noqa: E402

V2 = OV2.V2_ASSETS
SS = OV2.SS_ASSETS
WLD = OV2.WORLD_ASSETS
VC = "res://assets/map_village_c/spring/"
_, BY_ART = OV2.load_rules()

W, H = 80, 64

# 7 栋建筑：保持原占地、原门格、原图完全不动
HOUSES = [
    ("久野家", "J", 8, 10, 7, 6, (11, 15), 11.5, 16.0, WLD + "house_久野家.png", "测绘员独居"),
    ("青年合租屋", "J", 46, 13, 8, 8, (50, 20), 50.0, 21.0, WLD + "house_青年合租屋.png", "橘悠真、榊怜司"),
    ("片山家", "J", 22, 35, 8, 7, (26, 41), 26.0, 42.0, WLD + "house_片山家.png", "退休夫妻"),
    ("修书空屋", "E", 13, 44, 7, 6, (16, 49), 16.5, 50.0, WLD + "house_furinkoji_空屋.png", "预留：修书"),
    ("野村家", "J", 24, 52, 8, 7, (28, 58), 28.0, 59.0, WLD + "house_野村家.png", "一家 3 人"),
    ("织部染织工坊", "K", 52, 40, 10, 9, (57, 48), 57.0, 49.0, WLD + "house_织部染织工坊.png", "姐妹"),
    ("裁缝空屋", "E", 46, 53, 7, 6, (49, 58), 49.5, 59.0, WLD + "house_furinkoji_空屋_2.png", "预留：裁缝"),
]

# 主巷逐行左边界表（每行严格固定 3 格宽，每 2 行最多错 1 格，平顺 S 形）
def _main_lane_left(y):
    if y <= 7:
        return 39
    if y <= 9:
        return 38
    if y <= 11:
        return 37
    if y <= 13:
        return 36
    if y <= 15:
        return 35
    if y <= 20:
        return 34
    if y <= 22:
        return 35
    if y <= 24:
        return 36
    if y <= 26:
        return 37
    if y <= 28:
        return 38
    if y <= 30:
        return 39
    if y <= 32:
        return 40
    if y <= 34:
        return 41
    if y <= 43:
        return 42
    if y <= 49:
        return 41
    return 42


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


def _build_edge_forest(polys, keep_free):
    """四周边缘背景林（只种山毛榉 forest_beech_big/small，北边加厚为 4 排密植，镜像与大小穿插）。"""
    mask = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if any(_in_poly(x + 0.5, y + 0.5, p) for p in polys):
                if all(abs(x - fx) > 1 or abs(y - fy) > 1 for fx, fy in keep_free):
                    mask[y, x] = True
    rng = random.Random(2026112402)
    items = []
    idx = 0
    row = 0
    y = 0.2
    while y <= H - 0.3:
        x = 0.8 + (1.2 if row % 2 == 1 else 0.0)
        while x <= W - 0.8:
            jx = x + rng.uniform(-0.35, 0.35)
            jy = y + rng.uniform(-0.20, 0.20)
            cx, cy = int(round(jx)), int(round(jy))
            if 0 <= cx < W and 0 <= cy < H and mask[cy, cx]:
                in_north_exit = (36 <= cx <= 44 and cy <= 7)
                in_south_exit = (40 <= cx <= 46 and cy >= 59)
                in_south_houses = ((21 <= cx <= 38 or 45 <= cx <= 56) and cy >= 58)
                in_west_exit = (cx <= 4 and 28 <= cy <= 34)
                in_river = (63 <= cx <= 72 and (cy <= 7 or cy >= 58))
                if not (in_north_exit or in_south_exit or in_south_houses or in_west_exit or in_river):
                    big = ((idx * 7 + row * 3) % 3) != 0
                    f = SS + ("forest_beech_big.png" if big else "forest_beech_small.png")
                    items.append(dict(
                        name=f"林子树_{idx}",
                        file=f,
                        x=round(jx, 2),
                        y=float(round(jy)),
                        kind="forest",
                        node="林子",
                        flip_h=(rng.random() < 0.45),
                        sway=2.5,
                    ))
                    idx += 1
            x += 2.4
        y += 1.5
        row += 1
    return mask, items


def _add_furin(items, tag, hx, hy):
    """屋檐下挂一串风铃（静止：furin_hook + furin_bell + furin_strip，对位照 anchors.json，最前层 1:1 显示）。"""
    items.append(dict(
        name=f"风铃_{tag}",
        file=WLD + "furin_hook.png",
        x=hx,
        y=hy,
        kind="flat",
        layer="最前",
        node="风铃",
        snap=False,
        shadow=False,
        parts=[
            ["furin_bell", [4.5, 16.0], [10.0, 0.0], 0.0],
            ["furin_strip", [4.5, 47.0], [9.5, 0.0], 0.0],
        ],
    ))


def _add_bamboo_enclosure(items, tag, x0, y0, x1, y1, gap_x=None, gap_y=None):
    """用竹篱围一块方正菜园，可留出口缺口（单位：格）。"""
    for side, yy in (("北", y0), ("南", y1)):
        xx = round((x0 + 1.35) * 16) / 16.0
        k = 0
        while xx <= x1 - 1.0:
            if not (side == "南" and gap_x is not None and gap_x[0] <= xx <= gap_x[1]):
                items.append(dict(
                    name=f"{tag}竹篱{side}_{k}",
                    file=SS + "fence_bamboo_h.png",
                    x=round(xx, 2),
                    y=float(yy),
                    kind="fence",
                    node="围栏",
                    snap=False,
                ))
                k += 1
            xx += 2.375   # 横段宽 2.73 格、端柱约 0.34 格：步长取 38 世界单位（152 源像素，整数世界单位不被取整抖开），相邻两段端柱重合成一根
    for side, xx in (("西", x0), ("东", x1)):
        yy = y0 + 2.8
        k = 0
        while yy <= y1 + 0.1:
            if not (side == "西" and gap_y is not None and gap_y[0] <= yy <= gap_y[1]):
                items.append(dict(
                    name=f"{tag}竹篱{side}_{k}",
                    file=SS + "fence_bamboo_v.png",
                    x=float(xx),
                    y=round(yy, 2),
                    kind="fence",
                    node="围栏",
                    snap=False,
                ))
                k += 1
            yy += 2.7


def main():
    g = GL.Grid("furinkoji", "风铃巷", W, H, area="town")

    # 1. 主巷石板路（逐行固定 3 格宽、柔和 S 形缓弯，边缘整齐无锯齿，不做水沟）
    for y in range(H):
        xl = _main_lane_left(y)
        for x in range(xl, xl + 3):
            g.g[y][x] = "s"
    # 青年合租屋门前石板支路（整齐 2 格宽，从主巷东边平直通到合租屋门前）
    g.rect("s", 37, 21, 14, 2)
    # 织部染织工坊晒布场石板院子（保持原位 52..61, 49..54）
    g.rect("m", 52, 49, 10, 6)
    # 裁缝空屋门前石板小径（整齐 2 格宽）
    g.rect("s", 44, 59, 7, 2)

    # 2. 各家支线泥路（保持原走向，顺滑连接各家门口与西口；中段东路停在河岸前留 1 格草地护岸不断）
    for pts, w in [
        ([(38, 28), (24, 30), (10, 31), (0, 31)], 2.0),         # 西口通月影竹林
        ([(44, 37), (54, 38), (61.5, 38)], 1.8),                # 中段往东到泉川西岸
        ([(34, 18), (22, 16), (14, 16), (11, 16)], 1.6),        # 北段往西到久野家门口
        ([(39, 10), (50, 13)], 1.4),                            # 北段往东北到合租屋北侧
        ([(41, 48), (32, 50), (22, 50), (16, 50)], 1.6),        # 南段往西到修书空屋
        ([(26, 42), (26, 50)], 1.6),                            # 片山家门前南接支路
        ([(26, 50), (23, 53), (23, 59), (28, 59)], 1.6),        # 支路绕到野村家门前
    ]:
        g.line("d", pts, w, only=set("g"))

    # 3. 泉川（保持原河道走向，宽 3 格）
    g.river([(66, 0), (65, 12), (67, 24), (66, 36), (68, 48), (70, 64)], 3)

    # 4. 泉川东岸沿河小路（与河水东岸之间永远留 >= 1 格草地，确保石砌河岸整条连续不断）
    g.line("d", [(71.2, 7), (71.2, 18), (72.2, 30), (72.2, 42), (72.4, 51)], 1.4, only=set("g"))
    for y in range(H):
        for x in range(60, 75):
            if g.g[y][x] == "d" and any(0 <= x + dx < W and g.g[y][x + dx] in "wh" for dx in (-1, 1)):
                g.g[y][x] = "g"

    # 5. 洗布石阶（染织工坊东侧下到泉川西岸，保持原位 62..63, 43..46）
    g.rect("t", 62, 43, 2, 4, only=set("gh"))

    # 6. 过泉川小木桥（西接染织工坊石板院子，东接沿河小路）
    g.rect("m", 61, 50, 3, 2, only=set("g"))
    g.rect("B", 64, 50, 7, 2, only=set("whg"))
    g.rect("d", 71, 50, 3, 2, only=set("g"))

    # 7. 7 栋建筑占位与门（完全不动）
    roofs = []
    bare = []
    house_items = []
    for name, cde, left, top, fw, fh, door, hx, hy, rp, sub in HOUSES:
        g.building(cde, left, top, fw, fh, name, sub, door)
        roofs.append([left, top, fw, fh])
        bare.extend(OV2.house_bare_cells(g, rp, hx, hy, left, top, fw, fh))
        house_items.append(dict(
            name=name,
            file=rp,
            x=hx,
            y=hy,
            kind="house",
            node="房子",
            snap=False,
        ))
    # 门前确保泥路/石板通畅，并把门正南的 'o' 格换成对应路面
    g.rect("d", 10, 16, 4, 2, only=set("go"))       # 久野家门前
    g.rect("s", 49, 21, 3, 2, only=set("go"))       # 青年合租屋门前
    g.rect("d", 24, 42, 5, 2, only=set("go"))       # 片山家门前
    g.rect("d", 15, 50, 4, 2, only=set("go"))       # 修书空屋门前
    g.rect("d", 26, 59, 5, 2, only=set("go"))       # 野村家门前
    g.rect("m", 56, 49, 3, 2, only=set("go"))       # 织部染织工坊门前
    g.rect("s", 48, 59, 3, 2, only=set("go"))       # 裁缝空屋门前

    # 8. 保留不动的 3 个出口
    g.exit([(39, 0), (40, 0), (41, 0)], "misake", "御岳", [40.5, 2])
    g.exit([(42, 63), (43, 63), (44, 63)], "shop_street", "流萤商店街", [43, 61])
    g.exit([(0, 30), (0, 31), (0, 32)], "bamboo_grove", "月影竹林", [2, 31])

    # 9. 保留不动的采集/捕虫/翻石/草丛/节日/地点点位（全设为避让）
    keep_free = [
        # spots
        (37, 43), (31, 25), (62, 45), (62, 31), (63, 31), (40, 41), (41, 41), (40, 39), (41, 39),
        # clear_farm_map.gd points
        (39, 32), (76, 59), (5, 59), (49, 11), (16, 35), (28, 11), (24, 51),
        # autumn_night_parade.py
        (3, 30), (42, 58), (20, 30), (21, 31), (6, 31), (7, 31),
        # spring_stamp_rally.py
        (35, 43), (39, 45), (38, 44), (33, 50), (34, 51), (35, 50),
    ]

    # 10. 边缘背景林（北边加厚为 4 排成片山毛榉林，轮廓有机弯曲）
    edge_polys = [
        [(0, 0), (36, 0), (36, 5.2), (28, 6.2), (18, 5.5), (9, 6.8), (0, 6.5)],
        [(44, 0), (63, 0), (63, 5.8), (55, 6.4), (48, 5.4), (44, 5.0)],
        [(71, 0), (80, 0), (80, 6.5), (75, 5.8), (71, 5.2)],
        [(0, 6.0), (3.8, 7), (3.2, 18), (4.2, 27), (0, 28)],
        [(0, 35), (4.2, 36), (3.2, 48), (3.8, 56), (0, 64)],
        [(0, 64), (0, 61.5), (10, 61.5), (20, 61.5), (20, 64)],
        [(58.5, 64), (58.5, 61.8), (65, 61.8), (65, 64)],
        [(75, 64), (75, 61.8), (80, 61.8), (80, 64)],
        [(80, 5.5), (77.2, 7), (77.5, 28), (77.2, 48), (78.2, 56), (80, 62)],
    ]
    edge_mask, edge_items = _build_edge_forest(edge_polys, keep_free)

    # 11. 村内空草地有机树团（每团 2~3 棵同种树，树冠自然交错叠约一半，node="林子"；用椎树 forest_shii 与边缘山毛榉及能砍桤木区分）
    grove_specs = [
        # (a) 久野家南侧大树团（3 棵，填满西北空草坪）
        ("树团_久野南1", SS + "forest_shii_big.png", 10.2, 24.6, False),
        ("树团_久野南2", SS + "forest_shii_small.png", 13.0, 25.4, True),
        ("树团_久野南3", SS + "forest_shii_big.png", 11.6, 26.4, False),
        # (b) 久野家东南草坪树团（2 棵，西口与久野路之间）
        ("树团_中西北1", SS + "forest_shii_big.png", 21.8, 23.0, True),
        ("树团_中西北2", SS + "forest_shii_small.png", 24.4, 24.0, False),
        # (c) 东北合租屋东侧树团（3 棵，填满合租屋东至泉川西岸）
        ("树团_合租东1", SS + "forest_shii_big.png", 58.0, 15.0, False),
        ("树团_合租东2", SS + "forest_shii_small.png", 60.5, 16.5, True),
        ("树团_合租东3", SS + "forest_shii_big.png", 58.6, 18.0, False),
        # (d) 东北北口东树团（2 棵，合租屋北侧）
        ("树团_北口东1", SS + "forest_shii_big.png", 52.8, 10.5, False),
        ("树团_北口东2", SS + "forest_shii_small.png", 55.4, 11.2, True),
        # (e) 西南西口南侧树团（3 棵，填满西口南与修书空屋西北空草地）
        ("树团_西南北1", SS + "forest_shii_big.png", 9.0, 38.0, False),
        ("树团_西南北2", SS + "forest_shii_small.png", 11.8, 39.0, True),
        ("树团_西南北3", SS + "forest_shii_big.png", 10.2, 40.5, False),
        # (f) 西南角樱树旁树团（2 棵，填满修书空屋西/南空草坪）
        ("树团_西南南1", SS + "forest_shii_small.png", 7.8, 54.0, True),
        ("树团_西南南2", SS + "forest_shii_big.png", 10.0, 55.5, False),
        # (g) 片山家北侧树团（2 棵，填满西口路与片山家之间空草地）
        ("树团_片山北1", SS + "forest_shii_big.png", 21.2, 34.0, False),
        ("树团_片山北2", SS + "forest_shii_small.png", 18.8, 35.0, True),
        # (h) 中东草坪树团（2 棵，合租屋南与东路之间）
        ("树团_中东1", SS + "forest_shii_big.png", 53.5, 32.0, True),
        ("树团_中东2", SS + "forest_shii_small.png", 56.0, 33.5, False),
    ]
    grove_items = []
    grove_mask = np.zeros((H, W), dtype=bool)
    for nm, gf, gx, gy, fl in grove_specs:
        grove_items.append(dict(
            name=nm,
            file=gf,
            x=gx,
            y=gy,
            kind="forest",
            node="林子",
            flip_h=fl,
            sway=3.0,
            fade=True,
        ))
        for dy in range(-3, 2):
            for dx in range(-2, 3):
                cx, cy = int(round(gx)) + dx, int(round(gy)) + dy
                if 0 <= cx < W and 0 <= cy < H and g.g[cy][cx] == "g":
                    if all(abs(cx - fx) > 1 or abs(cy - fy) > 1 for fx, fy in keep_free):
                        grove_mask[cy, cx] = True

    # 林子与树团按不透明像素遮盖 >= 0.5 标 f（杜绝空气墙，同时允许团内树冠自然交错）
    combined_forest = edge_items + grove_items
    combined_mask = edge_mask | grove_mask
    cover = OV2.forest_cover(H, W, combined_forest, lambda p: p)
    for y, x in zip(*np.nonzero(combined_mask & cover)):
        if g.g[y][x] == "g":
            g.g[y][x] = "f"

    items = list(combined_forest) + house_items

    # 12. 7 栋房屋屋檐下的风铃（静止挂在屋檐右侧，最前层 1:1 清晰显示，对位照 anchors.json）
    furin_anchors = [
        ("久野家", 14.3, 13.4),
        ("青年合租屋", 53.3, 17.6),
        ("片山家", 29.2, 38.6),
        ("修书空屋", 19.2, 46.8),
        ("野村家", 31.4, 55.8),
        ("织部染织工坊", 61.3, 45.2),
        ("裁缝空屋", 52.3, 56.0),
    ]
    for tag, fx, fy in furin_anchors:
        _add_furin(items, tag, fx, fy)

    # 13. 过泉川平木桥（桥码头层，整张接长，衔接西岸晒布场与东岸沿河小路）
    items.append(dict(
        name="泉川木桥",
        file=SS + "bridge_wood.png",
        x=67.5,
        y=51.0 - 56 / 64 + 128 / 64,
        span=8,
        kind="flat",
        layer="桥码头",
        node="木桥",
        snap=False,
    ))

    # 14. 北口（通御岳鸟居方向）一对石灯笼（成对同图，对称贴主巷两侧，按 stone_lantern 型号缩放 0.217）
    items.append(dict(name="北口石灯笼左", file=SS + "lantern_stone.png", x=37.5, y=4.8, scale=0.217, kind="prop", node="设施", snap=False))
    items.append(dict(name="北口石灯笼右", file=SS + "lantern_stone.png", x=43.5, y=4.8, scale=0.217, kind="prop", node="设施", snap=False))

    # 15. 沿弯曲石板主巷的路灯（紧贴 3 格石板主巷两侧、成对/等距、远离房子正面 4 行）
    lamps = [
        (36.0, 11.8), (41.2, 11.8),   # 北段成对
        (32.8, 17.8),                 # 久野家支路口西侧
        (34.5, 25.5),                 # 地藏小祠东侧路口
        (43.8, 32.8),                 # 中段弯道东侧
        (39.8, 47.6),                 # 南段水井下方西侧（避开春盖章赛片山辰夫站位 39,45）
        (40.5, 57.5), (45.2, 57.5),   # 南口北侧成对
    ]
    for i, (lx, ly) in enumerate(lamps):
        items.append(dict(name=f"主巷路灯_{i+1}", file=V2 + "iron_lamp.png", x=lx, y=ly, kind="prop", node="设施", snap=False))

    # 16. 公共标志设施：地藏小祠（原位 31,23）与共用水井（原位 37,41）
    items.append(dict(name="地藏小祠", file=WLD + "prop_地藏小祠.png", x=31.0, y=23.94, kind="prop", node="设施", snap=False))
    items.append(dict(name="共用水井", file=VC + "well_h149.png", x=37.0, y=41.94, kind="prop", node="设施", snap=False))

    # 17. 按住户人设与设计说明的每户门前摆设（严守：门前 2×3 留空，房子正面 4 行内不放高物）
    # (a) 久野家（测绘员，rect=8..14, 10..15, door=11,15）：
    items.append(dict(name="久野测绘三脚架", file=WLD + "survey_tripod.png", x=16.0, y=15.8, kind="prop", node="设施", snap=False))
    items.append(dict(name="久野门口花盆左", file=SS + "pot_single_a.png", x=9.5, y=17.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="久野门口花盆右", file=SS + "pot_single_b.png", x=13.5, y=17.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="久野竹篱西", file=SS + "fence_bamboo_h.png", x=9.0, y=18.8, kind="fence", node="围栏", snap=False))

    # (b) 青年合租屋（橘悠真、榊怜司，rect=46..53, 13..20, door=50,20）：
    items.append(dict(name="合租屋花盆左", file=V2 + "flower_pot.png", x=48.0, y=22.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="合租屋花盆右", file=V2 + "flower_pot.png", x=52.5, y=22.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="合租屋竹篱西", file=SS + "fence_bamboo_h.png", x=43.8, y=20.8, kind="fence", node="围栏", snap=False))
    items.append(dict(name="合租屋竹篱东", file=SS + "fence_bamboo_h.png", x=55.6, y=20.8, kind="fence", node="围栏", snap=False))

    # (c) 片山家（退休夫妻：将棋、纸偶戏，rect=22..29, 35..41, door=26,41）：
    items.append(dict(name="片山将棋长凳", file=SS + "bench_back_front.png", x=29.2, y=43.6, kind="prop", node="设施", snap=False))
    items.append(dict(name="片山将棋盘", file=WLD + "shogi_board.png", x=29.2, y=43.1, kind="flat", layer="最前", node="摆件", snap=False, shadow=False))
    items.append(dict(name="片山花盆左", file=SS + "pot_single_a.png", x=23.2, y=43.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="片山花盆右", file=SS + "pot_single_b.png", x=24.2, y=43.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="片山竹篱西", file=SS + "fence_bamboo_h.png", x=20.4, y=42.2, kind="fence", node="围栏", snap=False))

    # (d) 野村家（道路公交维护，rect=24..31, 52..58, door=28,58）：
    items.append(dict(name="野村公交站牌", file=WLD + "bus_stop_sign.png", x=32.5, y=52.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="野村自行车架", file=SS + "bike_rack.png", x=25.2, y=60.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="野村花盆", file=SS + "pot_single_a.png", x=30.5, y=60.1, kind="prop", node="设施", snap=False))

    # (e) 织部染织工坊（姐妹，植物染布，rect=52..61, 40..48, door=57,48）：
    #     按主管第 4 条意见放大染布架（scale=0.38 -> 每架 3.35×2.33 格，院子西侧两排合占约 4.5×4.2 格，三色长布醒目清晰）
    items.append(dict(name="染布竹竿架_后", file=WLD + "dye_rack_frame.png", x=48.8, y=48.4, scale=0.38, kind="prop", node="设施", snap=False))
    items.append(dict(name="染布竹竿架_前", file=WLD + "dye_rack_frame.png", x=47.8, y=51.4, scale=0.38, kind="prop", node="设施", snap=False))
    items.append(dict(name="染缸_木桶1", file=SS + "water_tub.png", x=52.2, y=51.6, kind="prop", node="设施", snap=False))
    items.append(dict(name="染缸_石槽", file=SS + "quench_tub.png", x=53.8, y=51.6, scale=0.198, kind="prop", node="设施", snap=False))
    items.append(dict(name="染缸_木桶2", file=SS + "water_tub.png", x=52.8, y=50.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="染坊竹篱南1", file=SS + "fence_bamboo_h.png", x=47.0, y=52.8, kind="fence", node="围栏", snap=False))
    items.append(dict(name="染坊竹篱南2", file=SS + "fence_bamboo_h.png", x=49.375, y=52.8, kind="fence", node="围栏", snap=False))
    items.append(dict(name="染坊花盆左", file=V2 + "flower_pot.png", x=59.6, y=50.0, kind="prop", node="设施", snap=False))
    items.append(dict(name="染坊花盆右", file=V2 + "flower_pot.png", x=60.8, y=50.0, kind="prop", node="设施", snap=False))

    # (f) 两栋空屋（修书空屋 13..19,44..49；裁缝空屋 46..52,53..58）：
    items.append(dict(name="修书空屋花盆左", file=SS + "pot_single_b.png", x=14.5, y=51.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="修书空屋花盆右", file=SS + "pot_single_b.png", x=18.5, y=51.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="修书空屋竹篱西", file=SS + "fence_bamboo_h.png", x=11.4, y=49.8, kind="fence", node="围栏", snap=False))
    items.append(dict(name="修书空屋竹篱东", file=SS + "fence_bamboo_h.png", x=21.6, y=49.0, kind="fence", node="围栏", snap=False))

    items.append(dict(name="裁缝空屋花盆左", file=SS + "pot_single_b.png", x=47.5, y=60.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="裁缝空屋花盆右", file=SS + "pot_single_b.png", x=51.5, y=60.1, kind="prop", node="设施", snap=False))
    items.append(dict(name="裁缝空屋竹篱东", file=SS + "fence_bamboo_h.png", x=54.4, y=58.8, kind="fence", node="围栏", snap=False))

    # 18. 三处竹篱方正小菜园（北菜园、中菜园、野村家东菜园）
    _add_bamboo_enclosure(items, "北菜园", 19.0, 7.6, 26.8, 14.4, gap_x=(21.5, 24.5))
    north_beds = [
        (21.2, 9.4, "bed_leafy.png"), (24.5, 9.4, "bed_daikon.png"),
        (21.2, 11.0, "bed_daikon.png"), (24.5, 11.4, "bed_tomato.png"),
        (21.2, 12.6, "bed_leafy.png"), (24.5, 12.8, "bed_leafy.png"),
    ]
    for i, (bx, by, bf) in enumerate(north_beds):
        items.append(dict(name=f"北菜园畦_{i+1}", file=SS + bf, x=bx, y=by, kind="crop", node="设施", snap=False))
    items.append(dict(name="北菜园木箱堆", file=SS + "crate_stack.png", x=28.8, y=13.8, scale=0.239, kind="prop", node="设施", snap=False))
    items.append(dict(name="北菜园木箱单", file=SS + "crate_single.png", x=30.5, y=13.8, kind="prop", node="设施", snap=False))

    _add_bamboo_enclosure(items, "中菜园", 29.5, 45.0, 36.8, 50.0, gap_x=(31.5, 34.5))
    mid_beds = [
        (31.5, 46.5, "bed_leafy.png"), (34.8, 46.5, "bed_daikon.png"),
        (31.5, 48.0, "bed_daikon.png"), (34.8, 48.4, "bed_tomato.png"),
    ]
    for i, (bx, by, bf) in enumerate(mid_beds):
        items.append(dict(name=f"中菜园畦_{i+1}", file=SS + bf, x=bx, y=by, kind="crop", node="设施", snap=False))

    _add_bamboo_enclosure(items, "野村菜园", 32.5, 54.0, 38.2, 59.4, gap_x=(34.5, 36.5))
    nomura_beds = [
        (34.2, 55.6, "bed_leafy.png"), (36.8, 55.6, "bed_daikon.png"),
        (34.2, 57.7, "bed_tomato.png"), (36.8, 57.6, "bed_leafy.png"),
    ]
    for i, (bx, by, bf) in enumerate(nomura_beds):
        items.append(dict(name=f"野村菜园畦_{i+1}", file=SS + bf, x=bx, y=by, kind="crop", node="设施", snap=False))

    # 19. 泉川东岸沿河景观：两张成对朝河长椅 + 原木栏杆
    items.append(dict(name="沿河长椅北", file=SS + "bench_back_side.png", x=73.3, y=22.5, kind="prop", node="设施", flip_h=True, snap=False))
    items.append(dict(name="沿河长椅南", file=SS + "bench_back_side.png", x=73.3, y=40.5, kind="prop", node="设施", flip_h=True, snap=False))
    for ry in (12, 13, 14, 15, 16, 26, 27, 28, 44, 45, 46):
        items.append(dict(name=f"沿河栏杆_{ry}", file=WLD + "rail_log_v.png", x=73.2, y=float(ry), kind="fence", node="篱笆", snap=False))

    # 20. 村内独立标志装饰树（阔叶圆树、粉花樱树、河边老柳树）
    decor_trees = [
        ("村树_久野北", SS + "tree_round_b.png", 16.5, 11.0, False),
        ("村树_北菜园东", SS + "tree_round_a.png", 32.2, 12.0, True),
        ("村树_片山北", SS + "tree_round_b.png", 30.5, 34.5, True),
        ("村树_染坊西北", SS + "tree_round_b.png", 49.5, 43.0, True),
        # 粉花樱树
        ("樱树_中东", VC + "img_272x288_4e475173.png", 48.0, 32.0, False),
        ("樱树_西南", VC + "img_272x288_4e475173.png", 14.5, 55.5, True),
        ("樱树_东岸北", VC + "img_272x288_4e475173.png", 72.5, 10.5, False),
        ("樱树_东岸中", VC + "img_272x288_4e475173.png", 72.5, 34.5, True),
        ("樱树_染坊南", VC + "img_272x288_4e475173.png", 62.0, 56.5, False),
        # 河边标志老柳树（桥南东岸）
        ("河边老柳", SS + "tree_willow.png", 72.8, 56.8, False),
    ]
    for nm, tf, tx, ty, fl in decor_trees:
        items.append(dict(
            name=nm,
            file=tf,
            x=tx,
            y=ty,
            kind="tree",
            node="装饰树",
            flip_h=fl,
            sway=4.0 if "柳" not in nm else 6.0,
            fade=True,
        ))

    # 21. 泉川西岸独立能砍的桤木林（与装饰树品种严格分开）
    wild_list = [
        (56, 26, "alder"),
        (61, 29, "alder"),
    ]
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

    # 22. 北边林缘一整排绣球/杜鹃花丛 + 东西南林缘花丛（node="灌木" 紧贴林缘前排）
    edge_flowers = [
        # 北林缘西段（一整排绣球与杜鹃交替）
        (5.5, 7.0, VC + "shrub_hydrangea_h143.png"),
        (8.0, 7.2, VC + "shrub_hydrangea_h143.png"),
        (10.5, 7.2, VC + "shrub_azalea_h132.png"),
        (16.8, 6.2, VC + "shrub_hydrangea_h143.png"),
        (19.5, 6.0, VC + "shrub_hydrangea_h143.png"),
        (22.2, 6.0, VC + "shrub_azalea_h132.png"),
        (25.0, 6.2, VC + "shrub_azalea_h132.png"),
        (28.0, 6.5, VC + "shrub_hydrangea_h143.png"),
        (30.8, 6.2, VC + "shrub_azalea_h132.png"),
        (33.8, 6.0, VC + "shrub_hydrangea_h143.png"),
        # 北林缘东段（一整排绣球与杜鹃交替）
        (46.2, 5.8, VC + "shrub_azalea_h132.png"),
        (48.8, 6.2, VC + "shrub_hydrangea_h143.png"),
        (51.5, 6.5, VC + "shrub_hydrangea_h143.png"),
        (54.2, 6.8, VC + "shrub_azalea_h132.png"),
        (57.0, 6.8, VC + "shrub_hydrangea_h143.png"),
        (59.8, 6.5, VC + "shrub_azalea_h132.png"),
        (62.2, 6.2, VC + "shrub_hydrangea_h143.png"),
        # 北林缘东岸
        (73.2, 6.2, VC + "shrub_hydrangea_h143.png"),
        # 西林缘
        (4.8, 12.5, VC + "shrub_hydrangea_h143.png"),
        (4.8, 17.5, VC + "shrub_azalea_h132.png"),
        (4.8, 22.5, VC + "shrub_hydrangea_h143.png"),
        (4.8, 26.5, VC + "shrub_azalea_h132.png"),
        (4.8, 37.5, VC + "shrub_azalea_h132.png"),
        (4.8, 42.5, VC + "shrub_hydrangea_h143.png"),
        (4.8, 48.5, VC + "shrub_azalea_h132.png"),
        (4.8, 54.5, VC + "shrub_hydrangea_h143.png"),
        # 东林缘
        (75.5, 17.5, VC + "shrub_hydrangea_h143.png"),
        (75.5, 27.5, VC + "shrub_azalea_h132.png"),
        (75.5, 44.5, VC + "shrub_hydrangea_h143.png"),
        # 南林缘
        (16.5, 61.5, VC + "shrub_hydrangea_h143.png"),
        (19.5, 61.5, VC + "shrub_azalea_h132.png"),
        (59.5, 61.5, VC + "shrub_hydrangea_h143.png"),
    ]
    for i, (fx, fy, ff) in enumerate(edge_flowers):
        items.append(dict(name=f"林缘花丛_{i+1}", file=ff, x=fx, y=fy, kind="prop", node="灌木"))

    # 23. 主巷两侧成排绣球/灌木 + 各家院边成组花灌木 + 树团脚下收边灌木（消灭一切 >6×6 空草地）
    groups = [
        # --- 主巷两侧沿路绣球与灌木 ---
        (36.0, 7.6, VC + "shrub_hydrangea_h143.png", "灌木"),
        (42.5, 9.0, V2 + "shrub_small.png", "灌木"),
        (33.5, 14.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (41.5, 15.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (41.5, 18.0, V2 + "shrub_small.png", "灌木"),
        (33.0, 21.0, V2 + "shrub_big.png", "灌木"),
        (39.5, 25.0, VC + "shrub_hydrangea_h143.png", "灌木"),
        (41.5, 27.5, V2 + "shrub_small.png", "灌木"),
        (44.2, 28.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (36.5, 31.5, V2 + "shrub_big.png", "灌木"),
        (39.5, 35.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (40.2, 37.5, V2 + "shrub_small.png", "灌木"),
        (45.5, 42.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (45.5, 45.0, V2 + "shrub_small.png", "灌木"),
        (45.2, 54.5, V2 + "shrub_small.png", "灌木"),
        (39.8, 52.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        # --- 西北空地与久野家院边 ---
        (17.2, 13.8, VC + "shrub_hydrangea_h143.png", "灌木"),
        (7.5, 20.5, V2 + "shrub_small.png", "灌木"),
        (15.5, 26.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (18.0, 27.0, V2 + "shrub_small.png", "灌木"),
        (25.5, 26.2, V2 + "shrub_small.png", "灌木"),
        (28.5, 26.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (31.4, 27.0, V2 + "shrub_small.png", "灌木"),
        (17.5, 19.5, V2 + "shrub_big.png", "灌木"),
        (25.5, 19.2, VC + "shrub_hydrangea_h143.png", "灌木"),
        # --- 东北合租屋周边与北口东 ---
        (45.5, 10.5, V2 + "shrub_small.png", "灌木"),
        (60.5, 10.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (56.5, 21.8, V2 + "shrub_small.png", "灌木"),
        (60.5, 22.0, VC + "shrub_hydrangea_h143.png", "灌木"),
        # --- 中东草坪与泉川西岸 ---
        (43.5, 25.0, V2 + "shrub_big.png", "灌木"),
        (49.5, 25.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (52.0, 26.0, V2 + "shrub_small.png", "灌木"),
        (49.5, 36.2, VC + "shrub_hydrangea_h143.png", "灌木"),
        (46.8, 35.8, V2 + "shrub_small.png", "灌木"),
        (61.5, 35.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (59.0, 35.8, V2 + "shrub_small.png", "灌木"),
        # --- 西南片山家/修书空屋/野村家周边 ---
        (7.5, 35.0, V2 + "shrub_small.png", "灌木"),
        (13.5, 35.2, VC + "shrub_hydrangea_h143.png", "灌木"),
        (13.8, 41.5, V2 + "shrub_small.png", "灌木"),
        (8.0, 44.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (9.5, 45.2, SS + "boulder_mid.png", "大石"),
        (18.5, 55.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (20.5, 56.2, V2 + "shrub_small.png", "灌木"),
        (33.5, 38.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        (34.5, 40.5, V2 + "shrub_small.png", "灌木"),
        # --- 东岸长椅旁绣球与中石组 ---
        (73.2, 25.0, VC + "shrub_hydrangea_h143.png", "灌木"),
        (73.8, 30.2, SS + "boulder_mid.png", "大石"),
        (73.2, 43.2, VC + "shrub_hydrangea_h143.png", "灌木"),
        # --- 染坊南与裁缝空屋东 ---
        (57.5, 56.5, V2 + "shrub_small.png", "灌木"),
        (57.5, 58.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        # --- 河边芦苇点缀（贴水不挡路） ---
        (63.8, 12.0, SS + "reed_clump.png", "芦苇"),
        (69.2, 18.0, SS + "reed_clump.png", "芦苇"),
        (64.5, 28.0, SS + "reed_clump.png", "芦苇"),
        (69.8, 43.0, SS + "reed_clump.png", "芦苇"),
    ]
    for i, (gx, gy, gf, gnd) in enumerate(groups):
        items.append(dict(
            name=f"景组_{i+1}",
            file=gf,
            x=gx,
            y=gy,
            kind="fence" if gnd == "围栏" else "prop",
            node=gnd,
            snap=False if gnd in ("围栏", "芦苇") else True,
        ))

    # 河面睡莲（贴地层）
    for i, (lx, ly) in enumerate([(66.2, 16.5), (67.2, 32.5), (68.0, 44.5), (69.5, 56.5)]):
        items.append(dict(name=f"河面睡莲_{i+1}", file=SS + "lily_pads_a.png", x=lx, y=ly, kind="flat", layer="贴地", node="设施", snap=False, shadow=False))

    # 成组贴地小白花（陪衬灌木、树团与主巷两侧）
    flower_pairs = [
        (17.2, 14.8), (18.4, 15.0),
        (14.5, 27.5), (16.0, 27.6),
        (25.0, 27.2), (26.4, 27.4),
        (36.2, 10.2), (42.5, 10.2),
        (41.2, 16.8), (43.2, 26.2),
        (46.5, 36.8), (48.0, 37.0),
        (13.0, 36.4), (14.4, 36.6),
        (8.0, 46.2), (9.4, 46.4),
        (18.0, 57.5), (19.4, 57.4),
        (56.5, 57.5), (58.0, 57.6),
        (72.0, 24.8), (72.2, 42.8),
    ]
    for i, (fx, fy) in enumerate(flower_pairs):
        items.append(dict(name=f"白花组_{i+1}", file=V2 + "flower_white.png", x=fx, y=fy, kind="flat", layer="贴地", node="小草", snap=False, shadow=False))

    # 24. 隐藏地点（★ 河边老柳下）保持原位
    g.ellipse("v", 72, 55, 2, 1.4, only=set("g"))

    # 25. 对齐格子并导出 art 清单
    snapped_items = [OV2.snapped(it, it["file"], BY_ART) for it in items]
    art = [OV2.make_art_entry(it, it["file"], BY_ART) for it in snapped_items]

    # 26. 地点（完全保留原 6 个点位键与坐标）
    g.spots = {
        "共用水井": [37, 43],
        "地藏小祠": [31, 25],
        "河边洗布处": [62, 45],
        "河边看星处": [62.5, 31.5],
        "季节小摊": [40.5, 41.0],
        "季节小摊后": [40.5, 39.5],
    }

    # 27. 自检：检查除菜园/院子/路外是否存在 >=7×7 的纯空草地
    occ = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if g.g[y][x] != "g":
                occ[y, x] = True
    for it in snapped_items:
        cx, cy = int(round(it["x"])), int(round(it["y"]))
        r = 2 if it.get("kind") in ("forest", "tree", "wild_tree", "house") else 1
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if 0 <= cx + dx < W and 0 <= cy + dy < H:
                    occ[cy + dy, cx + dx] = True
    # 最大空草地正方形边长（DP）
    dp = np.zeros((H, W), dtype=int)
    max_sq, max_pos = 0, (0, 0)
    for y in range(H):
        for x in range(W):
            if not occ[y, x]:
                dp[y, x] = 1 + (min(dp[y - 1, x], dp[y, x - 1], dp[y - 1, x - 1]) if y > 0 and x > 0 else 0)
                if dp[y, x] > max_sq:
                    max_sq = int(dp[y, x])
                    max_pos = (x - max_sq + 1, y - max_sq + 1)
    print(f"[furinkoji] 最大空草地方块：{max_sq}×{max_sq} 格，左上角 {max_pos}")

    roof_open = OV2.compute_roof_open(g, roofs, bare)
    OV2.export_v2(
        g, GL, (40, 3), art,
        heights=[],
        houses=roofs,
        roof_open=roof_open,
        ground={
            "grass_tex": V2 + "tex_grass.png",
            "dirt_tex": V2 + "tex_dirt.png",
            "stone_tex": V2 + "tex_plaza.png",
            "tex_world": 256.0,
            "tex_aspect": 1.5,
            "tex_mirror": True,
            "overlay": True,
        },
        version="v2_20261124_r2",
        default_area="town",
    )


if __name__ == "__main__":
    main()
