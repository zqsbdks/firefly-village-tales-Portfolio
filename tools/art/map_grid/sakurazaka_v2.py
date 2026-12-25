# 樱坂第二版（2026-11-24 照效果图 F:/gg_api/验收证据/20261123_户外地图效果图/樱坂/ 重做，走通用户外第二版 outdoor_v2.py + build_outdoor_v2.gd）。
# 不动的：80×64、7 栋房子和门、三个出口、主路走向、公园池塘、池塘北边两张长椅和 4 个座位点（11-11 定）、两道石垣的 7 个石阶口（11-11 定）。
# 改的：
# 1. 樱花坡道：学校门前小广场 → 3 格石板坡道过上石垣 → 45° 斜下（4 格宽）→ 过下石垣接东西主街；两边樱花成对、路灯成对；
# 2. 东西主街改 3 格石板路；各家门前小路 2 格土路；邮务站、村务所和村长家门前铺石板；
# 3. 两道石垣改成整齐的灰石矮墙（商店街第一版 ledge 套件），7 个口子各一座石阶，石阶口两边路灯成对、墙下树篱和花坛；
# 4. 学校操场：土操场、矮栅栏、单杠、攀爬架、沙坑、两个小球门；
# 5. 研究住处：两块方正实验田（竹篱）、捕虫网架和观察箱；柏木家门口石水缸；诊所门前候诊长椅、盆栽；邮务站红邮筒、自行车架；
#    村长家、村务所门前一对盆栽（用修剪黄杨）和花坛；
# 6. 公园：池边柳树、东边凉亭、池塘南边矮栅栏，两张长椅原位不动；
# 7. 四边成片山毛榉林（树冠叠一半、轮廓弯曲），北林缘一排绣球、杜鹃；樱花只做装饰树，这张图不放能砍的树。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/sakurazaka_v2.py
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
SAKURA = VC + "img_272x288_4e475173.png"
# 房子：布局代码、左、上、宽、高、门格、去哪
HOUSES = [
    ("P", 24, 4, 20, 10, "小学校", (34, 13)),
    ("J", 66, 8, 8, 7, "柏木家", (70, 14)),
    ("P", 50, 25, 12, 10, "诊所", (56, 34)),
    ("J", 8, 25, 10, 7, "研究住处", (13, 31)),
    ("P", 57, 47, 12, 9, "村务所", (63, 55)),
    ("J", 70, 50, 8, 7, "村长家", (74, 56)),
    ("P", 13, 47, 10, 7, "邮务站", (18, 53)),
]
# 樱花参道每行最左一格（4 格宽）：22～23、24～25（石阶）、32～33（石阶）直下，其余 45° 斜下，到 38 行接下石阶 x47～49
AVENUE = {22: 34, 23: 34, 24: 35, 25: 35, 26: 36, 27: 37, 28: 38, 29: 39, 30: 40, 31: 41, 32: 41, 33: 41,
          34: 42, 35: 43, 36: 44, 37: 45, 38: 46}
AVENUE_STAIRS = [(24, 35), (32, 41)]   # 参道中间两段石阶：（上一行, 最左一格）
POND = [(31.2, 55.5), (31.8, 53.6), (33.4, 52.4), (35.6, 52.0), (37.2, 52.9), (38.8, 53.3), (40.6, 52.3), (42.8, 52.1),
        (44.6, 53.0), (45.4, 54.6), (44.6, 56.0), (44.2, 57.4), (42.4, 57.2), (40.8, 57.9), (38.6, 57.6), (36.8, 56.6),
        (34.8, 57.4), (33.0, 57.6), (31.8, 56.8)]
UPPER_WALL = (20, 21)        # 上石垣两行
LOWER_WALL = (39, 40)        # 下石垣两行
UPPER_STAIRS = [12, 34, 69]  # 石阶口最左一格（3 格宽）
LOWER_STAIRS = [12, 47, 54, 70]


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


def edge_forest(g, polys, keep, avoid=()):
    """四边成片山毛榉林：大小两种交错、镜像穿插，树根 2.6～3.2 格一棵、行距 1.7 格，树冠叠一半左右。"""
    rng = random.Random(20261124)
    mask = np.zeros((H, W), dtype=bool)
    for y in range(H):
        for x in range(W):
            if g.g[y][x] == "g" and any(_in_poly(x + 0.5, y + 0.5, p) for p in polys):
                mask[y, x] = True
    items = []
    row = 0
    y = 1.4
    while y <= H + 0.5:
        x = 0.8 + (1.4 if row % 2 else 0.0) + rng.uniform(-0.3, 0.3)
        while x <= W - 0.3:
            cx, cy = int(x), min(H - 1, int(round(y)) - 1)
            ok = 0 <= cx < W and 0 <= cy < H and mask[cy, cx] and all(abs(cx - kx) > 2 or abs(cy - ky) > 2 for kx, ky in keep)
            # 石垣伸进林子：紧贴石垣上下的那几行不种树，墙面清楚地伸进林子
            if cy in (18, 19, 22, 23, 24, 25, 37, 38, 41, 42, 43, 44):
                ok = False
            # 南边房子门前那几段、石垣下第二排只种小树（树冠低，不挡门前石板、不压石垣）
            big = rng.random() < 0.62 and cy < 57 and cy not in (26, 27, 45, 46)
            hw, hh = (2.7, 5.5) if big else (2.0, 4.2)
            if ok and any(x - hw < ax1 and x + hw > ax0 and y - hh < ay1 and y > ay0 + 2.5 for ax0, ay0, ax1, ay1 in avoid):
                ok = False               # 树冠不压房子（房子后面的树照种，被房子挡住）
            if ok and 30.0 < x < 38.0 and y <= 4.5:
                ok = False               # 学校钟楼后面不种（钟楼高出屋顶）
            if ok:
                items.append(dict(
                    name=f"林子树_{len(items)}",
                    file=SS + ("forest_beech_big.png" if big else "forest_beech_small.png"),
                    x=round(x, 2), y=float(round(y)), kind="forest", node="林子",
                    flip_h=rng.random() < 0.5,
                ))
            x += rng.uniform(2.6, 3.2)
        y += 1.6
        row += 1
    return mask, items


def main():
    g = GL.Grid("sakurazaka", "樱坂", W, H, area="town")

    # ---------- 地面：路 ----------
    # 东西主街：3 格石板（y 44～46），两头出口
    g.rect("s", 0, 44, W, 3)
    # 学校门前小广场
    g.rect("s", 29, 14, 12, 3)
    # 樱花坡道：上段直下（x34～36），上石阶，坡道 45° 斜下（4 格宽），下段直下（x47～49），下石阶，喇叭口接主街
    g.rect("s", 34, 17, 3, 3)
    # 参道 4 格宽：石阶段（直下两行）和 45° 平段交替，从上石阶一直斜到下石阶
    for y, x0 in AVENUE.items():
        g.rect("s", x0, y, 4, 1)
    g.rect("s", 47, 41, 3, 3)
    # 地藏小路下来的山路（2 格土路）：x12～13 直下 → 上石阶 x12～14 → 拐东沿 y22～23 接坡道
    g.rect("d", 12, 0, 2, 20)
    g.rect("d", 12, 22, 3, 2)
    g.rect("d", 14, 22, 20, 2)
    # 研究住处门前 → 实验田中间 → 下石阶 → 主街
    g.rect("d", 13, 32, 2, 7)
    g.rect("d", 12, 41, 3, 3)
    # 柏木家门前 → 上石阶 → 一路下到下石阶 → 主街
    g.rect("d", 70, 15, 2, 5)
    g.rect("d", 70, 22, 2, 17)
    g.rect("d", 70, 41, 3, 3)
    # 诊所门前 → 下石阶 → 主街
    g.rect("d", 55, 35, 2, 4)
    g.rect("d", 54, 41, 3, 3)
    # 邮务站：主街西段往南的土路，门前一片石板
    g.rect("d", 10, 47, 2, 7)
    g.rect("s", 10, 54, 16, 2)
    # 村务所、村长家：村务所西边土路往南，两家门前一条石板
    g.rect("d", 55, 47, 2, 9)
    g.rect("s", 55, 56, 24, 2)
    g.rect("d", 78, 47, 1, 9)

    # ---------- 学校操场 ----------
    g.rect("d", 46, 5, 18, 11)

    # ---------- 石垣（两行挡路）与石阶 ----------
    for xs, rows, stairs in ((range(0, W), UPPER_WALL, UPPER_STAIRS), (range(0, W), LOWER_WALL, LOWER_STAIRS)):
        for y in rows:
            for x in xs:
                g.g[y][x] = "k"
        for sx in stairs:
            for y in rows:
                for x in range(sx, sx + 3):
                    g.g[y][x] = "t"

    # ---------- 房子 ----------
    roofs, bare, items = [], [], []
    for code, left, top, fw, fh, name, door in HOUSES:
        g.building(code, left, top, fw, fh, name, None, door)
        rp = WLD + f"house_{name}.png"
        hx, hy = left + fw / 2.0, float(top + fh)
        items.append(dict(name=name, file=rp, x=hx, y=hy, kind="house", node="房子", snap=False))
        roofs.append([left, top, fw, fh])
        bare.extend(OV2.house_bare_cells(g, rp, hx, hy, left, top, fw, fh))

    # ---------- 公园池塘（位置不动） ----------
    # 手绘那样的不规则池塘：深水轮廓弯弯曲曲，外面一圈浅水；岸边石块、芦苇、睡莲成组摆
    g.poly("w", POND, only=set("g"))
    ring = [(x, y) for y in range(1, H - 1) for x in range(1, W - 1) if g.g[y][x] == "g"
            and any(g.g[y + dy][x + dx] == "w" for dy in (-1, 0, 1) for dx in (-1, 0, 1))]
    for x, y in ring:
        g.g[y][x] = "h"
    # 凉亭前的石板：池塘东岸 x47～54、第 57～58 行，接村务所门前石板
    g.rect("s", 47, 57, 8, 2, only=set("g"))
    # 池塘北边两张长椅（11-11 定，原位）
    for x in (33, 40):
        g.rect("p", x, 49, 3, 1, only=set("g"))

    # ---------- 出口 ----------
    g.exit([(0, 44), (0, 45), (0, 46)], "bus_stop", "终点站", [2, 45.5])
    g.exit([(79, 44), (79, 45), (79, 46)], "shop_street", "流萤商店街", [77, 45.5])
    g.exit([(11, 0), (12, 0), (13, 0)], "jizo_path", "地藏小路", [12.5, 2])

    # ---------- 四边林子 ----------
    keep = [(10, 14), (27, 55), (9, 50), (73, 36), (25, 60)]    # 野花点、草丛点、柏木家小路下石阶的路灯离林缘留空
    polys = [
        # 北：y0～3，地藏小路口留开
        [(0, 0), (11, 0), (11, 5.2), (8, 6.4), (4, 5.6), (0, 6)],
        [(14, 0), (80, 0), (80, 6), (76, 6.6), (73, 5.6), (66, 5.4), (64, 4.0), (46, 4.0), (44, 3.6), (24, 3.6), (22, 5.6), (18, 6.4), (14, 5.6)],
        # 西：x0～5
        [(0, 5), (4.5, 4.5), (6.0, 9), (5.2, 15), (6.2, 20), (0, 20)],
        [(0, 22), (5.8, 22), (6.4, 27), (5.0, 33), (6.0, 38), (0, 38)],
        [(0, 41), (4.5, 41), (3.6, 43), (0, 43)],
        [(0, 50.5), (3.4, 50.5), (5.6, 53), (5.0, 57), (6.6, 61), (0, 61)],
        # 东：x76～79（村长家那一段只剩两格）
        [(80, 5), (75.4, 5.5), (74.6, 10), (75.8, 16), (75.0, 20), (80, 20)],
        [(80, 22), (74.8, 22), (75.6, 28), (74.4, 33), (75.6, 38), (80, 38)],
        [(80, 41), (75.6, 41), (76.4, 43), (80, 43)],
        [(80, 50.5), (78.2, 50.5), (78.2, 55), (80, 55)],
        # 南：y59～63
        [(0, 61), (6, 60.4), (10, 60.2), (14, 61.2), (26, 61.3), (28, 62.3), (80, 62.3), (80, 64), (0, 64)],
    ]
    avoid = []
    for code, left, top, fw, fh, name, door in HOUSES:
        iw, ih = OV2.size_cells(WLD + f"house_{name}.png")
        avoid.append((left + fw / 2 - iw / 2, top + fh - ih, left + fw / 2 + iw / 2, top + fh))
    fmask, forest = edge_forest(g, polys, keep, avoid)
    cover = OV2.forest_cover(H, W, forest, lambda p: p)
    for y, x in zip(*np.nonzero(fmask & cover)):
        if g.g[y][x] == "g":
            g.g[y][x] = "f"
    items += forest
    # 石垣两头伸进林子：贴墙那几行不种树，改种一丛丛林缘灌木（灌木格挡路）
    for fy in (19.0, 24.0, 38.0, 43.0):
        for fx in (1.8, 5.2, 76.6, 79.6):
            cy = int(fy) - 1
            cells = [(cx, cy) for cx in range(int(fx - 1.5), int(fx + 1.5) + 1) if 0 <= cx < W]
            if all(g.g[y_][x_] in "gf" for x_, y_ in cells):
                items.append(dict(name=f"林缘灌木_{fx}_{fy}", file=VC + "bush_dense_h116.png", x=fx, y=fy, kind="prop",
                                  node="林缘灌木", snap=False, flip_h=fx > 40))
                for x_, y_ in cells:
                    g.g[y_][x_] = "b"

    # ---------- 石垣：灰石矮墙横条 + 石阶件 ----------
    LEDGE = SS + "ledge_straight_loop.png"
    STAIR = SS + "ledge_stairs.png"
    stair_w = 465 / 64.0
    for nm, rows, stairs in (("上石垣", UPPER_WALL, UPPER_STAIRS), ("下石垣", LOWER_WALL, LOWER_STAIRS)):
        bottom = float(rows[-1] + 1)
        x = 0.0
        for i, sx in enumerate(stairs):
            cx = sx + 1.5
            left = cx - stair_w / 2
            if left > x:
                items.append(dict(name=f"{nm}_{i}", file=LEDGE, x=x, y=bottom, strip=True, length_px=round((left - x) * 64.0),
                                  start_px=round(x * 64.0 * 1.3) % 642, kind="wall", layer="摆设", node="石垣", snap=False, shadow=False))
            items.append(dict(name=f"{nm}石阶_{i}", file=STAIR, x=left, y=bottom, strip=True, length_px=465.0, start_px=0.0,
                              kind="wall", layer="摆设", node="石垣", snap=False, shadow=False))
            x = left + stair_w
        items.append(dict(name=f"{nm}_末", file=LEDGE, x=x, y=bottom, strip=True, length_px=round((W - x) * 64.0),
                          start_px=round(x * 64.0 * 1.3) % 642, kind="wall", layer="摆设", node="石垣", snap=False, shadow=False))

    def add(name, f, x, y, kind="prop", node=None, **kw):
        if f == V2 + "iron_lamp.png" and g.g[int(round(y)) - 1][int(x)] not in "g":
            return                       # 路灯只立在草地上（田里、路上不立）
        it = dict(name=name, file=f, x=x, y=y, kind=kind, **kw)
        if node:
            it["node"] = node
        items.append(it)

    fills = []

    def garden_plot(tag, x0, y0, w, h, gate_idx):
        x1, y1 = x0 + w, y0 + h
        fills.append(dict(name=f"{tag}翻土地", file=WLD + "garden_furrow.png", layer="贴地",
                          cells=[[cx, cy] for cy in range(y0, y1) for cx in range(x0, x1)], period=64.0, edge_dark=0.15))
        for side, xx in (("西", x0), ("东", x1)):
            for k, yy in enumerate(range(y0 + 2, y1 + 1, 2)):
                add(f"{tag}竖篱{side}", WLD + "garden_fence_v.png", float(xx), float(yy), kind="fence", node="围栏", snap=False)
        for k, cx in enumerate(range(x0, x1, 2)):
            add(f"{tag}横篱北", WLD + "garden_fence_h.png", float(cx + 1), float(y0), kind="fence", node="围栏", snap=False)
            add(f"{tag}小门" if k == gate_idx else f"{tag}横篱南", WLD + ("garden_fence_gate.png" if k == gate_idx else "garden_fence_h.png"),
                float(cx + 1), float(y1), kind="fence", node="围栏", snap=False)
        for px, py in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            add(f"{tag}角柱", WLD + "garden_fence_post.png", float(px), float(py), kind="fence", node="围栏", snap=False)
        add(f"{tag}农具", WLD + "garden_tools.png", float(x1) - 1.5, float(y1) - 1.2, node="设施", snap=False, scale=0.2)

    # ---------- 石阶口两边路灯成对（墙上一侧）----------
    LAMP = V2 + "iron_lamp.png"
    for nm, rows, stairs in (("上", UPPER_WALL, UPPER_STAIRS), ("下", LOWER_WALL, LOWER_STAIRS)):
        ly = float(rows[0]) - 1.0     # 灯脚离石垣草沿一格
        for sx in stairs:
            # 两个石阶口挨得近（坡道口和诊所口）就只在两头各立一盏，中间不挤两盏
            if (nm, sx) in (("下", 12), ("上", 69), ("下", 47), ("下", 54)):
                continue                 # 实验田竹篱边、柏木家和诊所门前不立灯（灯会挡房子正面）
            if not any(0 < sx - o <= 8 for o in stairs if (nm, o) != ("下", 54)):
                add(f"{nm}石阶路灯", LAMP, sx - 0.5, ly, node="设施", snap=False)
            if not any(0 < o - sx <= 8 for o in stairs if (nm, o) != ("下", 54)):
                add(f"{nm}石阶路灯", LAMP, sx + 3.5, ly, node="设施", snap=False)

    # ---------- 樱花参道：两侧成排樱花，树冠叠一半连成花廊 ----------
    # 参道上的樱花归“林子”（成片种、树冠互相叠），西边离路一格、东边离路一格，每两行一棵、两边错开
    for nm, cx, cy, fl in ([("参道樱花", 30, 18, False), ("参道樱花", 41, 18, True)]
                           + [("参道樱花西", AVENUE[r] - 2, r, False) for r in (26, 28, 30, 33, 35, 37)]
                           + [("参道樱花东", AVENUE[r] + 5, r, True) for r in (27, 29, 31, 34)]
                           + [("参道樱花外", 30, 30, True), ("参道樱花外", 34, 34, False), ("参道樱花外", 32, 26, True)]):
        add(nm, SAKURA, cx + 0.5, cy + 1.0, kind="tree", node="林子", flip_h=fl, sway=2.0)
    # 参道中间两段石阶（石板石阶踏步，贴地）
    for top, left in AVENUE_STAIRS:
        for dx in range(4):
            add("参道石阶", V2 + "cliffkit/SM_stone_k3.png", left + dx + 0.5, top + 2 + 2.0, kind="flat", layer="贴地", node="贴地",
                snap=False, shadow=False)
    # 参道口：主街南边一对樱花接着参道
    for cx in (43, 54):
        add("参道樱花", SAKURA, cx + 0.5, 49.0, kind="tree", node="林子", flip_h=cx > 48, sway=2.0)
    # 主街路灯：成对、隔 12 格一对（北侧一盏、南侧一盏对着）
    # 路南边的灯不能压到邮务站、村务所的房顶，所以对子放在房子之间的空当
    # 路北边三行就到下石垣，灯会压墙，所以主街的灯都立在路南边，等距一排
    for x in (27, 38, 46, 50, 72):
        add("主街路灯", LAMP, x + 0.5, 48.0, node="设施", snap=False)
    # 坡道口：导览地图牌、路牌
    add("导览地图牌", SS + "village_map_board.png", 43.0, 44.0, node="设施", snap=False)
    add("路牌", SS + "signpost_arrows.png", 54.5, 44.0, node="设施", snap=False)

    # ---------- 学校 ----------
    # 校门前一对花坛、一对门柱（广场两头）
    # 操场矮栅栏：北、南两边横排，东、西两边竖段；西边、南边各留一个口
    for x in range(46, 64):
        if x not in (53, 54, 55):
            add("操场矮栅栏", SS + "park_play_fence.png", x + 0.5, 16.0, kind="fence", node="围栏", snap=False)
        add("操场矮栅栏", SS + "park_play_fence.png", x + 0.5, 5.7, kind="fence", node="围栏", snap=False)
    for xx in (45.5, 64.5):
        for yy in (8.0, 11.0, 14.0):
            if xx == 45.5 and yy == 14.0:
                continue           # 西边下头留口，接学校广场
            add("操场竖栅栏", SS + "fence_picket_v.png", xx, yy, kind="fence", node="围栏", snap=False)
    # 器材：北边一排（单杠、攀爬架、沙坑），两头小球门
    add("操场跑道", WLD + "track_oval.png", 55.0, 12.8, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False)
    add("单杠", WLD + "horizontal_bar.png", 49.0, 7.5, node="设施", snap=False)
    add("攀爬架", WLD + "jungle_gym.png", 52.5, 7.6, node="设施", snap=False, scale=0.246)
    add("沙坑", SS + "park_sandbox.png", 60.5, 7.5, node="设施", snap=False)
    add("小球门", WLD + "soccer_goal.png", 56.5, 7.4, node="设施", snap=False)
    add("小球门", WLD + "soccer_goal.png", 56.5, 15.2, node="设施", snap=False)
    add("秋千", SS + "park_swing_frame.png", 49.5, 14.0, node="设施", snap=False)
    add("滑梯", SS + "park_slide.png", 61.5, 14.0, node="设施", snap=False)
    # ---------- 柏木家：门口石水缸、盆栽 ----------
    add("石水缸", SS + "water_tub.png", 73.0, 16.4, node="设施", snap=False, scale=0.245)
    add("柏木家盆栽", V2 + "flower_pot.png", 68.4, 16.0, node="设施", snap=False)

    # ---------- 研究住处：实验田、捕虫网架和观察箱 ----------
    # 整块深色翻土地（garden_furrow 平铺），竹篱四角角柱封严，朝小路那一段换小门（照风铃巷北菜园返工试样）
    # 两块田放在住处东边空地上（摆在房子正前方会挡住房子正面），小门朝南边石垣下的小路
    for tag, x0, gate in (("西实验田", 19, 0), ("东实验田", 26, 2)):
        garden_plot(tag, x0, 33, 6, 4, gate)
        g.rect("n", x0, 33, 6, 4)
    add("捕虫网架和观察箱", WLD + "bugnet_rack.png", 19.5, 31.0, node="设施", snap=False, scale=0.294)
    add("研究住处盆栽", SS + "pots_cluster.png", 21.0, 31.2, node="设施", snap=False)
    # 住处门前小路两边：矮花丛（不挡房子正面）
    for x, y in ((10.5, 34.2), (16.5, 34.2), (10.5, 36.8), (16.5, 36.8)):
        add("住处门前花坛", SS + "flowerbed_stone.png", x, y, node="设施", snap=False)
    for x, y in ((8.0, 35.6), (8.0, 38.0)):
        add("住处门前灌木", V2 + "shrub_small.png", x, y, node="灌木")

    # ---------- 诊所：候诊长椅、绿植 ----------
    add("候诊长椅", SS + "bench_back_front.png", 59.0, 36.4, node="设施", snap=False)
    add("诊所绿植", V2 + "flower_pot.png", 52.0, 35.9, node="设施", snap=False)
    add("诊所立牌", WLD + "clinic_sign.png", 53.6, 36.7, node="设施", snap=False)

    # ---------- 邮务站：红邮筒、自行车架 ----------
    add("红邮筒", SS + "mailbox_red.png", 20.8, 55.9, node="设施", snap=False)
    add("自行车架", SS + "bike_rack.png", 15.0, 55.4, node="设施", snap=False)

    # ---------- 村务所、村长家：门前一对盆栽和花坛 ----------
    for x in (61.0, 65.0):
        add("村务所盆栽", SS + "shrub_boxwood.png", x, 58.6, node="灌木", snap=False)
    for x in (72.0, 76.0):
        add("村长家盆栽", SS + "shrub_boxwood.png", x, 59.4, node="灌木", snap=False)
    add("村务所花坛", SS + "flowerbed_stone.png", 58.5, 58.4, node="设施", snap=False)
    add("村长家花坛", SS + "flowerbed_stone.png", 70.5, 58.4, node="设施", snap=False)

    # ---------- 公园：柳树、凉亭、矮栅栏、池中睡莲 ----------
    add("池边柳树", SS + "tree_willow.png", 26.5, 59.0, kind="tree", node="装饰树", sway=3.0)
    # 大凉亭（4×4.28 格，正面入口石阶）摆在池塘东岸，北边让开季节小摊那块空地，四周一圈能走；入口朝南对着石板路
    add("公园凉亭", SS + "park_pavilion_big.png", 49.5, 57.0, node="设施", snap=False)
    for i, (x, y) in enumerate(((36.0, 55.6), (41.0, 54.4), (38.6, 53.6), (42.6, 56.2))):
        add("睡莲", SS + ("lily_pads_a.png" if i % 2 == 0 else "lily_pads_b.png"), x, y, kind="flat", layer="贴地", node="贴地",
            snap=False, shadow=False)
    # 岸边石块、芦苇、花菖蒲成组（站在浅水那一圈上，不挡钓鱼的岸）
    import math
    rim = [(x, y) for y in range(H) for x in range(W) if g.g[y][x] == "h"]
    for nm, f, ang in [("池岸石", "pond_stones_a.png", 180), ("池岸芦苇", "reed_clump.png", 220), ("池岸石", "pond_stones_b.png", 265),
                       ("池岸芦苇", "cattail.png", 320), ("池岸石", "pond_stones_a.png", 10), ("池岸花菖蒲", "iris_water.png", 60),
                       ("池岸石", "pond_stones_b.png", 100), ("池岸芦苇", "reed_clump.png", 140)]:
        tx, ty = 38.3 + 9 * math.cos(math.radians(ang)), 55.0 + 5 * math.sin(math.radians(ang))
        cx, cy = min(rim, key=lambda c: (c[0] + 0.5 - tx) ** 2 + (c[1] + 0.5 - ty) ** 2)
        add(nm, SS + f, cx + 0.5, cy + 0.9, node="芦苇", snap=False, shadow=False)
    # 池南一段矮木栅
    for x in range(33, 45):
        add("池南矮木栅", SS + "park_play_fence.png", x + 0.5, 59.7, kind="fence", node="围栏", snap=False)
    # 池塘北边两张长椅（原位不动，坐的点不变）
    for x in (34.5, 41.5):
        add("公园长椅", SS + "park_bench.png", x, 799 / 16.0, node="设施", snap=False)

    # ---------- 树篱：石垣上下沿路成段，石阶口、路灯、小路留开 ----------
    def hedge(x_from, x_to, y):
        run = []
        for x in range(x_from, x_to + 1):
            if g.g[y][x] == "g":
                run.append(x)
                continue
            _flush(run, y)
            run = []
        _flush(run, y)

    def _flush(run, y):
        if len(run) < 2:
            return
        for i, x in enumerate(run):
            f = "hedge_trim_l.png" if i == 0 else ("hedge_trim_r.png" if i == len(run) - 1 else "hedge_trim_m.png")
            add("树篱", SS + f, x + 0.5, y + 1.0, node="灌木")
            g.g[y][x] = "b"

    def hedge_col(x, y_from, y_to):
        for y in range(y_from, y_to + 1):
            if g.g[y][x] == "g":
                add("树篱", SS + "hedge_trim_m.png", x + 0.5, y + 1.0, node="灌木")
                g.g[y][x] = "b"

    hedge(17, 28, 18)
    hedge(43, 50, 18)
    hedge(57, 66, 18)
    hedge(6, 10, 22)
    hedge(44, 50, 22)
    hedge(53, 58, 22)
    hedge(61, 67, 22)
    hedge(22, 29, 37)          # 两块田的小门（x19～20、x30～31）门口留开
    hedge(34, 40, 37)
    hedge(59, 67, 37)
    hedge(4, 10, 41)
    hedge(16, 22, 41)
    hedge(33, 41, 41)
    hedge(66, 68, 41)
    for x, y in ((16.0, 8.0), (67.0, 26.0), (67.0, 30.0), (67.0, 34.0)):
        add("灌木", V2 + "shrub_big.png", x, y, node="灌木")
    # 石垣下花坛：石阶口两边成对
    for fx in (25.5, 29.5, 60.5, 64.0):
        add("墙下花坛", SS + "flowerbed_stone.png", fx, 42.3, node="设施", snap=False)

    # ---------- 空草地：树团（绿叶装饰树 + 灌木 + 花），成组 ----------
    TA, TB = V2.replace("/v2/", "/spring/") + "tree_round_a.png", V2.replace("/v2/", "/spring/") + "tree_round_b.png"
    clumps = [
        # 西北：地藏小路东边
        [(TA, 16.5, 13.5, "tree"), (TB, 21.5, 16.5, "tree"), (VC + "shrub_hydrangea_h143.png", 21.5, 10.0, "灌木")],
        # 西北：小路西边林缘
        [(V2 + "shrub_big.png", 8.0, 10.0, "灌木"), (V2 + "shrub_small.png", 9.5, 10.0, "灌木"), (VC + "shrub_azalea_h132.png", 8.5, 18.0, "灌木")],
        # 研究住处和坡道之间
        [(VC + "shrub_azalea_h132.png", 29.0, 27.0, "灌木"), (VC + "shrub_hydrangea_h143.png", 22.0, 26.0, "灌木"),
         (TA, 24.5, 30.0, "tree"), (V2 + "shrub_big.png", 21.5, 30.0, "灌木"), (V2 + "shrub_small.png", 27.5, 30.0, "灌木")],
        # 诊所东边
        [(VC + "shrub_hydrangea_h143.png", 64.5, 28.0, "灌木"), (VC + "shrub_hydrangea_h143.png", 64.5, 33.0, "灌木"), (VC + "shrub_azalea_h132.png", 64.5, 25.0, "灌木")],
        # 柏木家小路东边
        [(V2 + "shrub_big.png", 73.5, 28.0, "灌木"), (V2 + "shrub_big.png", 73.5, 32.0, "灌木")],
        # 西南：邮务站西边
        [(VC + "shrub_hydrangea_h143.png", 6.5, 54.0, "灌木"), (V2 + "shrub_small.png", 8.0, 57.0, "灌木")],
        # 池塘西南、东南
        [(VC + "shrub_hydrangea_h143.png", 54.5, 53.0, "灌木")],
    ]
    for ci, cl in enumerate(clumps):
        for f, x, y, k in cl:
            if k == "tree":
                add(f"树团{ci}", f, x, y, kind="tree", node="装饰树", sway=2.0)
            else:
                add(f"树团{ci}", f, x, y, node=k)
    for fx, fy in [(19.5, 13.0), (23.5, 28.6), (27.8, 33.2), (63.2, 30.6), (8.2, 55.6), (25.5, 59.2), (49.6, 55.2), (72.2, 34.0)]:
        add("白花", V2 + "flower_white.png", fx, fy, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False)

    # ---------- 操场后面林缘一排林缘灌木（林子前排的下木） ----------
    for i, x in enumerate([47.0, 50.4, 53.8, 57.2, 60.6, 64.0]):
        add("林缘灌木", VC + "bush_dense_h116.png", x, 4.0, node="林缘灌木", flip_h=i % 2 == 1, snap=False)
    # ---------- 北林缘一排绣球、杜鹃 ----------
    for i, (x, y) in enumerate([(3.5, 7.0), (6.5, 7.0), (9.0, 7.0), (16.5, 7.0), (19.5, 7.0), (22.5, 6.0),
                                (68.5, 7.0), (71.5, 7.0), (74.5, 7.0)]):
        f = VC + ("shrub_hydrangea_h143.png" if i % 2 == 0 else "shrub_azalea_h132.png")
        add("林缘花丛", f, x, y, node="灌木")

    # ---------- snap & 导出 ----------
    snapped_items = [OV2.snapped(it, it["file"], BY_ART) for it in items]
    for it in snapped_items:
        if it.get("kind") == "tree":
            cx, cy = int(it["x"]), int(round(it["y"])) - 1
            if g.g[cy][cx] == "g":
                g.g[cy][cx] = "T"
    art = [OV2.make_art_entry(it, it["file"], BY_ART) for it in snapped_items]

    # 出口格、门前格落在路上的，地面跟着路（不在路中间露出一格草）
    for y in range(H):
        for x in range(W):
            if g.g[y][x] != "o":
                continue
            nb = [g.g[ny][nx] for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)) if 0 <= nx < W and 0 <= ny < H]
            if "s" in nb:
                g.g[y][x] = "s"
            elif "d" in nb:
                g.g[y][x] = "d"
    g.spots = {"学校门口": [34, 15], "诊所门口": [56, 36], "公园": [38, 50],
               "长椅·1": [34.0, 48.5], "长椅·2": [35.0, 48.5], "长椅·3": [41.0, 48.5], "长椅·4": [42.0, 48.5],
               "看星草坪": [27.5, 50.5], "季节小摊": [48.5, 52.0], "季节小摊后": [48.5, 50.5]}
    for t, x, y in [("操场", 55, 10.4), ("实验田", 13.5, 35.8), ("樱花公园", 30, 50.4), ("公园池塘", 38, 55.4), ("樱坂道", 42, 29)]:
        g.label(t, x, y)
    roof_open = OV2.compute_roof_open(g, roofs, bare)
    OV2.export_v2(
        g, GL, (77, 45), art,
        heights=[], houses=roofs, roof_open=roof_open, fills=fills,
        ground={"grass_tex": V2 + "tex_grass.png", "dirt_tex": V2 + "tex_dirt.png", "stone_tex": V2 + "tex_plaza.png",
                "tex_world": 256.0, "tex_aspect": 1.5, "tex_mirror": True, "overlay": True,
                "natural_water": True},
        version="v2_20261124_r1",
        default_area="town",
    )


if __name__ == "__main__":
    main()
