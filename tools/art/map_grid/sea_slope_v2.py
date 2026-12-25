# 潮风坂第二版（2026-11-24 照主管 8 条验收意见重做，走通用户外地图第二版框架 outdoor_v2.py + build_outdoor_v2.gd）。
# 1. 整片连绵海边绿草坡（去掉梯田感棕色长土崖），高低差由 2 格宽之字形石阶坡道、石头底座木观景台、海边石砌海堤体现；
# 2. 2 格宽之字形石板坡道，每一折铺石阶踏步，6 对（12 盏）路灯沿路成对等距紧贴路边；
# 3. 坡上半部、观景台后与坡下半部西侧成团密植防风黑松林（只种黑松，轮廓有机弯曲）；能砍野树全部独立放泉川东岸；
# 4. 观景台：圆石底座（wall_stone）+ 木平台（boardwalk_h）+ 三边原木栏杆 + 两张朝海长椅 + 投币望远镜 + 台前杜鹃花丛；
# 5. 沿海滩修石砌矮海堤（wall_stone），南口石阶直通海滩，沙滩礁石成组摆放并接浪花泡沫；
# 6. 北林缘一整排绣球/杜鹃花丛，路边花灌木成组摆放，西侧看海长椅与观景台长椅均成对朝海；
# 7. 泉川两岸石砌河岸，平木桥两头四根石矮柱与过桥土路严丝合缝衔接；
# 8. 不动的：80×40、北口 (43..45,0)、南口 (53..55,37)、泉川、海岸线、既有采集/翻石/草丛点位与西侧看海长椅点位。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/sea_slope_v2.py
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


def _build_edge_forest(polys):
    """北、西、东边缘背景林（山毛榉交错密植，轮廓有机）。"""
    mask = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if any(_in_poly(x + 0.5, y + 0.5, p) for p in polys):
                mask[y, x] = True
    items = []
    idx = 0
    row = 0
    y = 1.0
    while y <= H - 5.0:
        x = 1.5 + (1.5 if row % 2 == 1 else 0.0)
        while x <= W - 1.5:
            cx, cy = int(x), int(y)
            if 0 <= cx < W and 0 <= cy < H and mask[cy, cx]:
                if not (40 <= cx <= 48 and cy <= 4) and not (59 <= cx <= 66):
                    big = ((idx * 7 + row * 3) % 3) != 0
                    f = SS + ("forest_beech_big.png" if big else "forest_beech_small.png")
                    items.append(dict(
                        name=f"林子树_{idx}",
                        file=f,
                        x=round(x, 2),
                        y=float(round(y)),
                        kind="forest",
                        node="林子",
                        flip_h=((idx * 11) % 5 == 0),
                    ))
                    idx += 1
            x += 3.0
        y += 1.8
        row += 1
    return mask, items


BLACK_PINES = {
    "l": (WLD + "decor_black_pine_l.png", [265.5, 318.0], 0.25),
    "r": (WLD + "decor_black_pine_r.png", [98.5, 319.0], 0.25),
    "w": (WLD + "decor_black_pine_wide.png", [184.5, 311.0], 0.25 * 0.85),
}


def _build_pine_groves(g, clusters, keep_free_cells):
    """防风黑松林（使用新画的 3 种大黑松 decor_black_pine_l / _r / _wide，四季自动换、影子已绘入图内）：
    - 按 anchors.json 的 base（树根中点）对地面并排前后；
    - 树根间距 3.5~4.5 格自然叠成片（参考 成片预览.png），宽冠整体 0.85 倍；
    - node='林子' 允许林内树冠自然交错，团与团之间留草地配灌木与花。"""
    rng = random.Random(2026112404)
    mask = np.zeros((H, W), dtype=bool)
    items = []
    idx = 0

    for cl in clusters:
        poly = cl["poly"]
        pts = cl["trees"]
        for y in range(H):
            for x in range(W):
                if g.g[y][x] != "g":
                    continue
                if _in_poly(x + 0.5, y + 0.5, poly):
                    if all(abs(x - fx) > 1 or abs(y - fy) > 1 for fx, fy in keep_free_cells):
                        mask[y, x] = True
        for tx, ty, variant in pts:
            f, anchor, sc = BLACK_PINES[variant]
            jx = tx + rng.uniform(-0.18, 0.18)
            jy = float(round(ty))
            cx, cy = int(round(jx)), int(jy)
            if not (0 <= cx < W and 0 <= cy < H):
                continue
            if g.g[cy][cx] != "g":
                continue
            near_free = any(abs(cx - fx) <= 1 and abs(cy - fy) <= 1 for fx, fy in keep_free_cells)
            if near_free:
                continue
            entry = dict(
                name=f"防风黑松_{idx+1}",
                file=f,
                x=round(jx, 2),
                y=jy,
                kind="forest",
                node="林子",
                anchor=anchor,
                sway=3.0,
                fade=True,
                shadow=False,
                snap=False,
            )
            if abs(sc - 0.25) > 1e-4:
                entry["scale"] = round(sc, 4)
            items.append(entry)
            # 树冠覆盖范围内草地允许 forest_cover 按不透明像素标 f
            for dy in range(-4, 2):
                for dx in range(-4, 5):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < W and 0 <= ny < H and g.g[ny][nx] == "g":
                        if all(abs(nx - fx) > 1 or abs(ny - fy) > 1 for fx, fy in keep_free_cells):
                            mask[ny, nx] = True
            idx += 1
    return mask, items


def main():
    g = GL.Grid("sea_slope", "潮风坂", W, H, area="coast")

    # 1. 海岸线（保持原曲折岸线，南侧为海 W，由 map_sea.gd 绘制沙滩与浪花）
    coast = GL.wavy([(0, 35), (20, 36), (40, 35.5), (60, 36), (80, 35)], 13, 1.0)
    g.poly("W", coast + [(80, 40), (0, 40)])

    # 2. 泉川（保持原走向，从北向南入海）
    g.river([(62, 0), (61, 10), (64, 20), (66, 30), (66, 36)], 2.4)

    # 3. 2 格宽之字形石板坡道（保留北口 43..45,0 与南口 53..55,37，每一折短平段 + 2 格宽石阶）
    # 北口直段 (2 格宽 x=44..45，北口 0 行保留 3 格宽出口)
    g.rect("s", 43, 0, 3, 2)
    g.rect("s", 44, 1, 2, 6)             # 北口直下 y=1..6
    # 第一折：往西南之字下坡 (x=45 -> 35 -> 24)
    g.rect("s", 35, 6, 11, 2)            # 上折平段 y=6..7
    g.rect("s", 35, 8, 2, 4)             # 石阶段1 (y=8..10) + 下接
    g.rect("s", 29, 10, 8, 2)            # 中上转角小平台 y=10..11
    g.rect("s", 29, 12, 2, 4)            # 石阶段2 (y=12..14)
    g.rect("s", 23, 14, 8, 2)            # 西转角小平台 y=14..15
    g.rect("s", 23, 16, 2, 4)            # 石阶段3 (y=16..18)
    # 第二折：往东南下坡直达观景台西口小平台 + 接观景台西边开口的石板入口
    g.rect("s", 23, 19, 11, 2)           # 西南转角横段 y=19..20
    g.rect("s", 32, 20, 2, 4)            # 石阶段4 (y=21..22)
    g.rect("s", 32, 22, 9, 2)            # 观景台西口小平台 y=22..23
    g.rect("s", 38, 19, 3, 3)            # 观景台西口石板引道 x=38..40, y=19..21，直连木平台西开口 x=41
    # 第三折：从观景台平台往东南下到岔口与南口海滩
    g.rect("s", 39, 24, 2, 4)            # 石阶段5 (y=24..26)
    g.rect("s", 39, 27, 13, 2)           # 坡脚岔口横段 y=27..28
    g.rect("s", 50, 28, 2, 4)            # 石阶段6 (y=29..30)
    g.rect("s", 50, 31, 5, 2)            # 海边上口小平台 y=31..32
    g.rect("s", 53, 32, 2, 5)            # 海边石阶段7 (y=33..35) 直通海滩
    g.rect("s", 53, 36, 3, 2)            # 南口 3 格宽出口 y=36..37

    # 4. 过泉川木桥的土路（从坡脚岔口 x=52, y=27 蜿蜒往东北平直穿过桥头石柱接木桥西头，过桥接东岸土路）
    g.line("d", [(52, 27.5), (55.5, 25.5), (58.0, 22.5), (61.5, 22.5)], 1.6, only=set("g"))
    g.rect("d", 58, 22, 4, 1, only=set("g"))
    g.rect("d", 67, 22, 5, 1, only=set("g"))
    g.rect("d", 71, 22, 3, 2, only=set("g"))
    bridge_xs = [x for x in range(60, 69) if g.g[22][x] in "wh"]
    for x in bridge_xs:
        g.g[22][x] = "B"

    # 5. 出口（保持与原图完全一致）
    g.exit([(43, 0), (44, 0), (45, 0)], "shop_street", "流萤商店街", [44, 2])
    g.exit([(53, 37), (54, 37), (55, 37)], "shiomi_harbor", "汐见港", [54, 34])
    for cx in (43, 44, 45):
        g.g[0][cx] = "o"
    for cx in (53, 54, 55):
        g.g[37][cx] = "o"

    # 6. 边缘背景林（北、西、东三面）
    edge_polys = [
        [(0, 0), (40, 0), (40, 3.5), (24, 4.5), (8, 4.0), (0, 6)],
        [(49, 0), (60, 0), (59, 3.5), (53, 4.0), (49, 3.5)],
        [(65, 0), (80, 0), (80, 6), (72, 4.5), (66, 4.5)],
        [(0, 6), (4, 8), (5, 20), (3, 32), (0, 34)],
        [(80, 6), (76, 8), (77, 22), (75, 32), (80, 34)],
    ]
    edge_mask, edge_items = _build_edge_forest(edge_polys)

    # 沿坡道成对等距路灯（6 对 = 12 盏，提前定义以便黑松林与路灯留出清晰间距）
    lamp_pairs = [
        (42.5, 5.0), (47.5, 5.0),        # 北口直段两侧
        (33.5, 8.5), (38.5, 8.5),        # 第 1 折石阶上口两侧
        (21.5, 16.0), (26.5, 16.0),      # 西转角石阶两侧
        (34.5, 22.0), (37.0, 22.0),      # 观景台西口平台北侧成对（让开 x=38..40 石板入口）
        (42.0, 27.5), (48.0, 27.5),      # 坡脚岔口北侧成对（避开观景台石底座与台前花石）
        (52.4, 35.2), (55.6, 35.2),      # 海边石阶口两侧（紧贴海堤开口两头）
    ]

    # 7. 防风黑松林（6 团大黑松，3 种形状 l/r/w 穿插，树根间距 3.5~4.5 格叠成片，团间留草地配灌木花丛）
    # 需要保持空地可走的既有采集/翻石/草丛/长椅点位
    keep_free = [
        (40, 20), (5, 32), (73, 7),      # forage_sea_slope_1..3
        (14, 6), (63, 34),               # stone_sea_slope_1..2
        (49, 3), (25, 34),               # bush_sea_slope_1..2
        (14, 17), (18, 17), (16, 19),    # 看海长椅区
    ]
    # 每团：(树根 x, 树根 y, 形态 "r"右斜 / "w"宽冠0.85x / "l"左斜)
    # 注意：r 树冠往右伸约 4.2 格（适合团西缘），l 树冠往左伸约 4.2 格（适合团东缘避开路灯与石阶），w 居中
    pine_clusters = [
        # ① 西北上坡大松林团（6 棵，避开 (14,6) 翻石点与 (19.5,11.5) 大石）
        dict(
            poly=[(5, 6), (19, 6), (18, 14), (6, 14)],
            trees=[
                (7.5, 9, "r"), (11.5, 9, "w"), (15.5, 9, "l"),
                (8.5, 12, "r"), (12.5, 13, "w"), (15.8, 12, "l"),
            ],
        ),
        # ② 中北坡折道北侧松林团（5 棵，与团①间留草地 x=18..22，东缘 l 避开 (33.5,8.5) 路灯）
        dict(
            poly=[(21, 6), (32, 6), (31, 12), (21, 12)],
            trees=[
                (23.2, 8, "r"), (27.2, 8, "w"), (30.8, 8, "l"),
                (24.8, 11, "r"), (28.5, 11, "l"),
            ],
        ),
        # ③ 东北坡北段松林团（4 棵，北口东侧至泉川西岸，西缘 r 避开 (47.5,5.0) 路灯）
        dict(
            poly=[(49, 6), (59, 6), (58, 11), (49, 11)],
            trees=[
                (50.8, 8, "r"), (54.8, 8, "w"), (58.0, 9, "l"),
                (52.8, 11, "r"),
            ],
        ),
        # ④ 观景台背后松林团（6 棵，紧衬观景台，西缘避开路灯，东缘与团③间留草地）
        dict(
            poly=[(40, 12), (55, 12), (54, 17), (39, 17)],
            trees=[
                (43.2, 13, "r"), (47.2, 13, "w"), (51.2, 13, "l"),
                (41.5, 16, "r"), (45.8, 16, "w"), (50.2, 16, "l"),
            ],
        ),
        # ⑤ 西南坡中下松林团（6 棵，第 2 折南侧，与看海长椅留出开阔草坪）
        dict(
            poly=[(18, 22), (31, 22), (30, 29), (17, 29)],
            trees=[
                (20.0, 24, "r"), (24.0, 24, "w"), (28.0, 24, "l"),
                (20.5, 27, "r"), (24.5, 28, "w"), (28.5, 27, "l"),
            ],
        ),
        # ⑥ 坡脚南侧松林团（4 棵，第 3 折西侧，与团⑤间留草地，避开 (22.5,32.5) 大石与 (39.5,33.5) 大石）
        dict(
            poly=[(29, 28), (37, 28), (36, 33), (29, 33)],
            trees=[
                (30.5, 30, "r"), (34.5, 30, "l"),
                (31.5, 33, "r"), (35.5, 33, "l"),
            ],
        ),
    ]
    pine_mask, pine_items = _build_pine_groves(g, pine_clusters, keep_free)

    # 林子与黑松林按不透明像素遮盖 >= 0.5 标 f（杜绝空气墙，同时允许林内树冠自然交错）
    combined_forest = edge_items + pine_items
    combined_mask = edge_mask | pine_mask
    cover = OV2.forest_cover(H, W, combined_forest, lambda p: p)
    for y, x in zip(*np.nonzero(combined_mask & cover)):
        if g.g[y][x] == "g":
            g.g[y][x] = "f"

    items = list(combined_forest)

    # 8. 之字形坡道每一折的 2 格宽石阶踏步（贴地层，SM_stone_k3.png 两块并排，无接缝不挡路）
    # 注意 SM_stone_k3.png 高 6 格（384px），踏步在图中间 y=[2..4] 格处，脚底 y = target_bottom + 2.0
    stair_runs = [
        (35, 10.0),   # 第 1 折上段石阶
        (29, 14.0),   # 第 1 折中段石阶
        (23, 18.0),   # 西转角下段石阶
        (32, 22.5),   # 第 2 折石阶
        (39, 26.5),   # 观景台下石阶
        (50, 30.5),   # 岔口下石阶
        (53, 35.0),   # 接海滩石阶（最下面一级直通海滩）
    ]
    for si, (sx, sy) in enumerate(stair_runs):
        for dx in (0, 1):
            items.append(dict(
                name=f"石阶_{si+1}_{dx}",
                file=V2 + "cliffkit/SM_stone_k3.png",
                x=sx + dx + 0.5,
                y=sy + 2.0,
                kind="flat",
                layer="贴地",
                node="贴地",
                snap=False,
                shadow=False,
            ))

    # 9. 观景台（石头底座 wall_stone + 木平台 boardwalk_h + 三边原木栏杆 + 两张朝海长椅 + 投币望远镜 + 台前杜鹃花丛）
    # 木平台 x=41..50, y=18..21（10×4 格，西侧 x=40 紧接坡道平台）
    for by in range(18, 22):
        for bx in range(41, 51):
            items.append(dict(
                name=f"观景台木板_{bx}_{by}",
                file=WLD + "boardwalk_h.png",
                x=bx + 0.5,
                y=float(by + 1),
                kind="flat",
                layer="贴地",
                node="贴地",
                snap=False,
                shadow=False,
            ))
    # 观景台三边原木栏杆（北、南、东）
    for bx in range(41, 51):
        items.append(dict(name=f"观景台栏杆北_{bx}", file=WLD + "rail_log_h.png", x=bx + 0.5, y=18.0, kind="fence", node="篱笆", snap=False))
        items.append(dict(name=f"观景台栏杆南_{bx}", file=WLD + "rail_log_h.png", x=bx + 0.5, y=22.0, kind="fence", node="篱笆", snap=False))
    for by in range(19, 22):
        items.append(dict(name=f"观景台栏杆东_{by}", file=WLD + "rail_log_v.png", x=51.0, y=float(by + 0.2), kind="fence", node="篱笆", snap=False))
    # 观景台石头底座（1.5 格高圆石矮墙紧贴平台南沿下方，顶边 y=22.1 紧接木平台底边，压住 y=23 挡路）
    items.append(dict(
        name="观景台石底座",
        file=WLD + "wall_stone.png",
        x=41.0,
        y=23.6,
        strip=True,
        length_px=10.0 * 64.0,
        start_px=0.0,
        kind="wall",
        layer="摆设",
        node="石堤",
        snap=False,
        shadow=False,
    ))
    for cx in range(41, 51):
        if g.g[23][cx] == "g":
            g.g[23][cx] = "p"
    # 台上：两张朝海长椅 + 一台投币望远镜（互不重叠）
    items.append(dict(name="观景台长椅左", file=SS + "park_bench.png", x=43.0, y=20.4, kind="prop", node="设施", snap=False))
    items.append(dict(name="观景台长椅右", file=SS + "park_bench.png", x=46.0, y=20.4, kind="prop", node="设施", snap=False))
    items.append(dict(name="投币望远镜", file=WLD + "telescope_coin.png", x=49.0, y=20.5, kind="prop", node="设施", snap=False))
    # 观景台前：一丛鲜艳杜鹃花 + 成组白花与景观大石
    items.append(dict(name="观景台前花丛", file=VC + "shrub_azalea_h132.png", x=44.8, y=25.8, kind="prop", node="灌木", snap=False))
    items.append(dict(name="观景台前白花", file=V2 + "flower_white.png", x=43.2, y=25.8, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))
    items.append(dict(name="观景台前大石", file=SS + "boulder_big.png", x=50.5, y=25.8, kind="prop", node="大石", snap=False))

    # 10. 海边石砌海堤（沿海滩修三段连续圆石矮墙，底边贴海滩上沿 y=36.0，压住 y=35 挡路，不挡 y=34 草丛点位）
    seawall_spans = [
        ("海堤西", 0.0, 51.8),
        ("海堤中", 56.2, 5.8),    # x=56.2..62，河口西岸 x=62..64 留出宽敞的河海交界钓岸
        ("海堤东", 68.5, 11.5),   # x=68.5..80
    ]
    for nm, sx, slen in seawall_spans:
        items.append(dict(
            name=nm,
            file=WLD + "wall_stone.png",
            x=sx,
            y=36.0,
            strip=True,
            length_px=slen * 64.0,
            start_px=0.0,
            kind="wall",
            layer="摆设",
            node="石堤",
            snap=False,
            shadow=False,
        ))
        for cx in range(int(sx), min(W, int(sx + slen + 0.99))):
            if g.g[35][cx] == "g":
                g.g[35][cx] = "p"

    # 11. 沿坡道成对等距路灯（6 对 = 12 盏，全部紧贴 2 格宽石板路边，绝无孤立在草地中间的灯）
    for i, (lx, ly) in enumerate(lamp_pairs):
        items.append(dict(name=f"坡道路灯_{i+1}", file=V2 + "iron_lamp.png", x=lx, y=ly, kind="prop", node="设施", snap=False))

    # 12. 岔路口路牌（坡脚石板与过桥土路岔口南侧）
    items.append(dict(name="岔路口路牌", file=SS + "signpost_arrows.png", x=46.5, y=32.0, kind="prop", node="设施"))

    # 13. 西侧看海长椅（保留原有两张长椅与点位 13.5..18.5, y=16.5，成对朝海）
    items.append(dict(name="看海长椅左", file=SS + "park_bench.png", x=14.0, y=18.0, kind="prop", node="设施"))
    items.append(dict(name="看海长椅右", file=SS + "park_bench.png", x=18.0, y=18.0, kind="prop", node="设施"))

    # 14. 泉川平木桥 + 桥头四根石矮柱（桥两头和土路严丝合缝接上）
    bx_mid = (bridge_xs[0] + bridge_xs[-1] + 1) / 2.0
    items.append(dict(
        name="泉川木桥",
        file=SS + "bridge_wood.png",
        x=bx_mid,
        y=22 + 0.5 - 56 / 64 + 128 / 64,
        span=len(bridge_xs) + 1,
        kind="flat",
        layer="桥码头",
        node="木桥",
    ))
    for i, (px, py) in enumerate([(60.5, 21.6), (60.5, 24.4), (68.5, 21.6), (68.5, 24.4)]):
        items.append(dict(name=f"桥头石柱_{i+1}", file=WLD + "gate_post_stone.png", x=px, y=py, kind="prop", node="设施", snap=False))

    # 15. 能砍的野树（全部独立放在泉川东岸草坡，不与西坡防风黑松林混种，零重叠且 100% 够得着）
    wild_list = [
        (69, 9, "pine"), (72, 13, "pine"), (69, 17, "pine"),
        (70, 26, "pine"),
        (72, 20, "persimmon"), (70, 32, "persimmon"),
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

    # 16. 海滩成组礁石（西组、中组、东组大小成组搭配，全部接 map_sea.gd 浪花白沫，避开海堤、南口与河口西岸钓点）
    reefs = [
        (7.5, 38.4, "reef_big.png"), (11.5, 38.5, "reef_small.png"),
        (25.5, 38.4, "reef_big.png"), (29.8, 38.5, "reef_small.png"),
        (43.0, 38.2, "reef_small.png"), (46.0, 38.5, "reef_small.png"),
        (71.5, 38.4, "reef_big.png"), (75.8, 38.5, "reef_small.png"),
    ]
    for i, (rx, ry, rf) in enumerate(reefs):
        items.append(dict(
            name=f"海岸礁石_{i+1}",
            file=WLD + rf,
            x=rx,
            y=ry,
            kind="prop",
            node="礁石",
            sea_rock=True,
            snap=False,
        ))

    # 17. 顶上一排绣球/杜鹃花丛 + 东西林缘花丛 + 路边/河边成组灌木岩石与水草
    # 北林缘一整排绣球/杜鹃花丛（放在林缘最前排，脚底贴近林子下沿）
    top_flowers = [
        (6.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (10.5, 4.5, VC + "shrub_azalea_h132.png"),
        (17.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (21.5, 4.5, VC + "shrub_azalea_h132.png"),
        (27.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (33.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (37.5, 4.5, VC + "shrub_azalea_h132.png"),
        (52.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        (56.5, 4.5, VC + "shrub_azalea_h132.png"),
        (68.5, 4.5, VC + "shrub_azalea_h132.png"),
        (72.5, 4.5, VC + "shrub_hydrangea_h143.png"),
        # 西、东林缘点缀绣球与杜鹃
        (5.5, 11.5, VC + "shrub_hydrangea_h143.png"),
        (5.5, 17.5, VC + "shrub_hydrangea_h143.png"),
        (5.5, 29.0, VC + "shrub_hydrangea_h143.png"),
        (74.5, 24.0, VC + "shrub_azalea_h132.png"),
    ]
    for i, (fx, fy, ff) in enumerate(top_flowers):
        items.append(dict(name=f"林缘花丛_{i+1}", file=ff, x=fx, y=fy, kind="prop", node="灌木"))

    # 路边成对对齐灌木/花丛 + 松林团间草地景组 + 河边水草（彻底填补大片空草地）
    groups_decor = [
        # ── 沿石阶路两侧成对、对齐的灌木与花丛 ──
        # 第 1 折石阶两侧 (x=35..36, y=8..10，放在 y=10..11 石板平台南侧草地，成对对齐不压灯不压路)
        (33.2, 12.8, V2 + "shrub_small.png", "灌木"),
        (38.5, 12.8, V2 + "shrub_small.png", "灌木"),
        # 中上折石阶两侧 (x=29..30, y=12..14，紧贴石阶两侧草地，不压 y=14..15 石板)
        (27.2, 13.2, V2 + "shrub_small.png", "灌木"),
        (32.8, 13.2, V2 + "shrub_small.png", "灌木"),
        # 西转角石阶两侧 (x=23..24, y=16..18)
        (21.0, 19.2, V2 + "shrub_small.png", "灌木"),
        (26.8, 19.2, V2 + "shrub_small.png", "灌木"),
        # 第 2 折石阶两侧 (x=32..33, y=21..22)
        (30.2, 22.8, V2 + "shrub_small.png", "灌木"),
        (35.8, 25.2, V2 + "shrub_small.png", "灌木"),
        # 坡脚横段南侧成对对齐灌木花丛 (对齐路灯 42.0 / 48.0)
        (42.0, 30.2, VC + "shrub_azalea_h132.png", "灌木"),
        (48.0, 30.2, V2 + "shrub_small.png", "灌木"),
        # 岔口下石阶两侧 (x=50..51, y=29..30)
        (53.5, 30.5, V2 + "shrub_small.png", "灌木"),
        # 海边石阶北口外侧成对对齐花丛 (x=53..54, y=33..35)
        (49.5, 33.8, V2 + "shrub_small.png", "灌木"),
        (57.8, 33.8, V2 + "shrub_small.png", "灌木"),
        # ── 松林团与团之间的草地灌木/花/大石组 ──
        # 团①与团②之间草地 (x=18..21, y=10..12)
        (19.5, 11.5, SS + "boulder_big.png", "大石"),
        (17.5, 13.5, VC + "shrub_azalea_h132.png", "灌木"),
        # 团③与团④之间草地 (x=55..58, y=13..15)
        (56.5, 14.2, VC + "shrub_azalea_h132.png", "灌木"),
        # 看海长椅草坪西侧收边组
        (8.5, 22.0, SS + "boulder_big.png", "大石"),
        (11.5, 22.0, V2 + "shrub_small.png", "灌木"),
        # 团⑤西侧草坪灌木花组
        (14.5, 27.5, VC + "shrub_hydrangea_h143.png", "灌木"),
        # 西南坡脚大石灌木组
        (10.5, 32.5, SS + "boulder_big.png", "大石"),
        (13.5, 32.5, V2 + "shrub_small.png", "灌木"),
        # 团⑤与团⑥之间南侧草地景组
        (22.5, 32.5, SS + "boulder_big.png", "大石"),
        (19.8, 32.5, V2 + "shrub_small.png", "灌木"),
        # 中南海堤边大石灌木组
        (39.5, 33.5, SS + "boulder_big.png", "大石"),
        (42.5, 33.5, V2 + "shrub_small.png", "灌木"),
        # 河边水草（成组贴水不挡路）
        (59.5, 11.0, SS + "reed_clump.png", "灌木"),
        (66.5, 14.0, SS + "reed_clump.png", "灌木"),
        (59.5, 18.0, SS + "reed_clump.png", "灌木"),
        (67.5, 27.0, SS + "reed_clump.png", "灌木"),
    ]
    for i, (sx, sy, sf, nd) in enumerate(groups_decor):
        items.append(dict(name=f"景组_{i+1}", file=sf, x=sx, y=sy, kind="prop", node=nd))

    # 路边与团间草地成组白花（贴地，伴随灌木/大石/石阶两侧成对摆）
    flower_groups = [
        # 团①②间草地白花组
        (19.2, 13.6), (20.6, 13.4),
        # 第 1 折 & 中上折石阶两侧白花对（全在草地上）
        (31.8, 12.8), (39.8, 12.8),
        (27.2, 16.6), (32.8, 16.6),
        # 团③④间草地白花组
        (55.2, 15.2), (57.6, 15.2),
        # 西转角石阶两侧白花对
        (21.0, 20.5), (26.8, 20.5),
        # 看海长椅草坪白花组
        (11.5, 23.0), (13.0, 23.2),
        (16.0, 28.0), (17.2, 28.2),
        # 坡脚与海堤边白花组
        (42.5, 34.4), (44.0, 34.2),
        (49.5, 34.7), (57.8, 34.7),
        (55.8, 29.2), (57.2, 29.0),
    ]
    for i, (fx, fy) in enumerate(flower_groups):
        items.append(dict(name=f"白花组_{i+1}", file=V2 + "flower_white.png", x=fx, y=fy, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False))

    # 18. 对齐格子并生成 art 清单
    snapped_items = [OV2.snapped(it, it["file"], BY_ART) for it in items]
    art = [OV2.make_art_entry(it, it["file"], BY_ART) for it in snapped_items]

    # 19. 地点（保留原全部点位键，西侧看海长椅不动）
    g.spots = {
        "看海的长椅": [16, 19],
        "长椅·1": [13.5, 16.5],
        "长椅·2": [14.5, 16.5],
        "长椅·3": [17.5, 16.5],
        "长椅·4": [18.5, 16.5],
        "观景台": [46.0, 20.5],
    }

    # 20. 补杂物区（全在开阔可走草地上，避开黑松林、道路、海堤、树干、摆件与点位）
    g.debris_zones = [
        {"kind": "land", "rect": [7, 24, 5, 3]},
        {"kind": "land", "rect": [12, 19, 4, 2]},
        {"kind": "land", "rect": [57, 30, 4, 2]},
        {"kind": "land", "rect": [66, 10, 2, 3]},
        {"kind": "land", "rect": [60, 31, 3, 2]},
    ]

    OV2.export_v2(
        g, GL, (44, 2), art,
        heights=[],
        ground={
            "grass_tex": V2 + "tex_grass.png",
            "dirt_tex": V2 + "tex_dirt.png",
            "stone_tex": V2 + "tex_plaza.png",
            "tex_world": 256.0,
            "tex_aspect": 1.5,
            "tex_mirror": True,
            "overlay": True,
        },
        version="v2_20261124_r4",
        default_area="coast",
    )


if __name__ == "__main__":
    main()
