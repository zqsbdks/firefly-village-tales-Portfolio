# 商店街全图（2026-11-23 用户定照候选 A）· 格子数据和摆放清单。
# 地面：候选 A 读回的格子（candidate_a.py）→ G 草地 / P 石板广场 / R 土路院地 / W 水 四种，交界用一屏试做的图块套件。
#   林子、房子、围栏、石垣下面都是草地；田垄下面是土；河湾沙岸并进草地；广场、土路贴水的那一格退成草（护岸只做草—水）。
# 摆放：房子用游戏里自己的房子图（assets/map_world/spring/house_*.png，原尺寸）；围栏、石垣、田垄、林子树、院子杂物用商店街现有素材（原尺寸）；
#   神木、摊子、告示板、长椅、路灯、花盆、小树、灌木、花、石桥、码头用一屏试做照样张画的（按比例尺型号）。
# 坐标都是格：脚 = 底边中点。位置照候选 A 草图的标注（F:/gg_api/验收证据/20261122_布局候选/候选A_草图.png），逐片手摆，不用规则自动撒。
import functools, json, sys
from pathlib import Path
import numpy as np
from scipy import ndimage

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import tilelogic as TL  # noqa: E402

ROOT = HERE.parents[3]
GRID = ROOT / "art_work/screen_trial_20261123/candidate_a_grid.json"
PAIRS = [("G", "P"), ("W", "G"), ("G", "R"), ("R", "P")]
SS = "../../../../../assets/map_shop_street/spring/"     # 相对 assets 目录
MW = "../../../../../assets/map_world/spring/"
VC = "../../../../../assets/map_village_c/spring/"


def raw():
    d = json.load(open(GRID, encoding="utf-8"))
    return np.array([list(r) for r in d["grid"]])


def forest_mask(a):
    """T 连成大片的是外围林子，小块（≤6 格）是草图上的树标记。"""
    lab, n = ndimage.label(a == "T")
    big = np.zeros(a.shape, bool)
    for k in range(1, n + 1):
        m = lab == k
        if m.sum() > 6: big |= m
    return big


def build_cls():
    c = _cls0().copy()
    return clean(stair_landings(c))


@functools.lru_cache(None)
def _cls0():
    """铺石阶路面之前的地面格（土崖选崖沿行时要看崖上崖下是不是草）。"""
    a = raw()
    H, W = a.shape
    c = np.full((H, W), "G", "<U1")
    c[np.isin(a, list("pmt"))] = "P"
    c[np.isin(a, list("rf"))] = "R"
    c[np.isin(a, list("wW"))] = "W"
    c[(a == "H") & (np.arange(W)[None, :] >= 66) & (np.arange(W)[None, :] <= 70)] = "W"     # 草图上“泉川”字压在河上
    # 桥：桥下是河的那几列算水，桥头在岸上的算土路
    for y, x in zip(*np.nonzero(a == "b")):
        col = a[max(0, y - 3):min(H, y + 4), x]
        c[y, x] = "W" if np.isin(col, list("wW")).any() else "R"
    # 草图上摆件、树标记、灌木的格（长椅、告示板、小树圈）：地面跟周围八格里最多的那种（广场里的就铺石板）
    small_t = (a == "T") & ~forest_mask(a)
    for y, x in zip(*np.nonzero(np.isin(a, list("xnvc")) | small_t)):
        nb = [c[yy, xx] for yy in range(y - 1, y + 2) for xx in range(x - 1, x + 2)
              if 0 <= yy < H and 0 <= xx < W and (yy, xx) != (y, x) and a[yy, xx] not in "xnvTc"]
        if nb and nb.count("P") >= len(nb) / 2: c[y, x] = "P"
    # 广场里孤零零的草格（草图上点位标记压出来的）铺成石板
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if c[y, x] == "G" and (c[y - 1:y + 2, x - 1:x + 2] == "P").sum() >= 6: c[y, x] = "P"
    # 门前格：跟着四邻多数
    for y, x in zip(*np.nonzero(a == "e")):
        nb = [c[yy, xx] for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)) if 0 <= yy < H and 0 <= xx < W]
        c[y, x] = max(set(nb), key=nb.count)
    c = clean(c)
    c.flags.writeable = False
    return c


def stair_landings(c):
    """石阶上下各铺两行和石阶一样宽的路面（第十版：石阶宽 = 路宽 a～b 列），路面种类跟着石阶连着的那条路（石板或土路）；石阶下面那几格也算路。
    其余各列崖上、崖下贴崖那一行（E-1、E+2）是路就退成草：崖沿、崖脚都落在草上（崖图块只画了接草）。"""
    E_all = cliff_edges()
    for cdef in CLIFFS:
        E = E_all[cdef["name"]]
        for a, b in cdef["stairs"]:
            cols = range(a, b + 1)
            e = E[a]
            near = [c[y, xx] for xx in cols for y in list(range(e - 4, e - 1)) + list(range(e + 2, e + 5)) if c[y, xx] in "PR"]
            kind = "P" if near.count("P") >= near.count("R") else "R"
            for xx in cols:
                for y in range(e - 2, e + 4):
                    c[y, xx] = kind
        span = {xx for a, b in cdef["stairs"] for xx in range(a, b + 1)}
        for xx in range(cdef["x0"], cdef["x1"] + 1):
            if xx in span: continue
            for y in (E[xx] - 1, E[xx] + 2):
                if c[y, xx] in "PR": c[y, xx] = "G"
    return c


def clean(c):
    H, W = c.shape
    water = c == "W"
    near = ndimage.binary_dilation(water, np.ones((3, 3), bool)) & ~water
    c[near & np.isin(c, ["P", "R"])] = "G"                  # 广场、土路贴水退成草（护岸只有草—水一种）
    # 草、土、石板挤在一块（土路接广场的路口两角）不改格子，拼图时那一块按“草—石板”画（compose_full.py）
    for it in range(40):
        info, bad = TL.tile_grid(c, PAIRS)
        bad = [b for b in bad if b[2] != "GPR"]
        if not bad: break
        for i, j, k in bad:
            blk = c[j:j + 2, i:i + 2]
            if k == "对角":
                blk[1, 1] = blk[0, 1]                        # 对角相接：右下跟右上
            else:
                blk[(blk != "W")] = "G"                      # 水边挤了别的地形：都退成草
    info, bad = TL.tile_grid(c, PAIRS)
    print("路口三种地形的块", sum(1 for b in bad if b[2] == "GPR"), "；其余问题块", [b for b in bad if b[2] != "GPR"][:10] or "无")
    return c


# ---------------- 摆放 ----------------
HOUSES = {  # 名字: 草图里的大致中心（格）
    "高桥家": (12, 13.5), "杂货店": (26.5, 28.5), "集会所": (43.5, 28), "餐馆": (57.5, 28.5), "斗虫塔": (18, 42.5),
    "斗虫用品店": (26.5, 42.5), "铁匠铺": (11.5, 59.5), "维修铺": (24, 61.5), "博物馆": (52, 59.5), "木工坊": (83.5, 55),
}


def houses(a):
    out = []
    m = np.isin(a, list("SHBKD"))
    lab, n = ndimage.label(m)
    for k, sl in enumerate(ndimage.find_objects(lab), 1):
        if (lab[sl] == k).sum() < 12: continue
        cy, cx = (sl[0].start + sl[0].stop) / 2, (sl[1].start + sl[1].stop) / 2
        name = min(HOUSES, key=lambda nm: (HOUSES[nm][0] - cx) ** 2 + (HOUSES[nm][1] - cy) ** 2)
        out.append(dict(name=name, file=MW + f"house_{name}.png", x=cx, y=sl[0].stop + 0.0, kind="house"))
    return out


def runs(mask, axis):
    """mask 里沿 axis（1 = 横、0 = 竖）连成的段：(固定坐标, 起, 止)。"""
    out = []
    H, W = mask.shape
    if axis == 1:
        for y in range(H):
            x = 0
            while x < W:
                if mask[y, x]:
                    x0 = x
                    while x < W and mask[y, x]: x += 1
                    out.append((y, x0, x - 1))
                else: x += 1
    else:
        for x in range(W):
            y = 0
            while y < H:
                if mask[y, x]:
                    y0 = y
                    while y < H and mask[y, x]: y += 1
                    out.append((x, y0, y - 1))
                else: y += 1
    return out


# 围起来的院子（草图里棕色框）：(左, 上, 右, 下) 格，门口 (边, 起, 止)
YARDS = [
    ("高桥菜园", (4, 11, 8, 16), "picket", ("s", 0, -1)),
    ("杂货卸货院", (15, 25, 20, 33), "bamboo", ("s", 17, 19)),
    ("东岸菜园", (81, 44, 89, 48), "picket", ("s", 84, 86)),
    ("木料场", (75, 61, 90, 66), "bamboo", ("n", 83, 84)),
    ("铁匠炉场", (6, 66, 18, 70), "bamboo", ("s", 11, 12)),
]
WALLS = [  # 台地石垣：(名, 左, 右, 墙脚 y) 格。石垣件 2.5 格高（商店街现有 ledge_*），石阶件 7.27 格宽、台阶在中间
    ("北台西", 3.0, 20.9, 22.0), ("北台中", 28.1, 32.9, 22.0), ("北台东", 40.1, 63.0, 21.0), ("西南台", 3.0, 16.4, 54.0), ("西南台东", 23.6, 31.6, 54.0),
]
STAIRS = [("北台参道石阶", 24.5, 22.0), ("北台广场石阶", 36.5, 21.6), ("西南石阶", 20.0, 54.0)]   # (名, 中心 x, 墙脚 y)


def walls():
    return []                                                        # 11-23 改成土崖（cliffs），旧石垣件不用


# ---- 台地土崖（11-23 用户：石墙看不出高低差、不整齐、中间断了；改成星露谷那样的连续土崖，横的竖的都有） ----
# 件用 11-22 格子试验图第三版的暖褐土崖（art_work/screen_trial_20261123/cliff_v3/）：崖面两行高，每列一件，
# 崖沿进退一格用两列宽的错台件，石阶三列宽嵌在崖里；台地到头拐成竖着的侧崖（西侧原件，东侧左右翻并压暗一点）。
# E[x] = 第 x 列崖沿所在行（崖面占 E、E+1 两行，上面是台上，E+2 往下是台下）。
CL = "../../../../../art_work/screen_trial_20261123/cliff_v3/"
CLIFFS = [
    # 名, 起列, 止列, 崖沿基准行, 石阶起列（各占 3 列）, 西头, 东头（"side_n" 拐成往北的侧崖到第几行 / "side_s" 往南 / None 伸进林子）
    # 北高台东边就是泉川：崖一直通到河边护岸收住，不要竖着的侧崖（侧崖件只有 0.6 格宽，看着像一道深色细线）
    # 第十版（图块套件）：stairs 写石阶路的起止列（石阶宽 = 路宽，两帮各占外面一列）；西头伸到地图边，东头 river = 河边收头件。
    dict(name="北高台", x0=0, x1=65, base=19, stairs=[(23, 25), (35, 39)], west=None, east="river", seed=3),
    # 11-23 用户：南边低地像个凹坑、路穿崖、侧崖没接到底。改成一条从西边林子横贯到泉川的南台地崖（铁匠铺、维修铺、博物馆都在下面一层），
    # 不要侧崖；南北向两条路（铁匠铺那条土路、去潮风坂的石板路）各一座石阶。
    dict(name="南台地", x0=0, x1=62, base=53, stairs=[(19, 21), (41, 44)], west=None, east="river", seed=7),
]


def cliff_edges():
    return {k: dict(v) for k, v in _edges().items()}


@functools.lru_cache(None)
def _edges():
    """每条崖的 E：基准行上下错一格，每 3～6 列进退一次；石阶两帮外两列、东头三列不错台。北高台西段（参道以西）比东段低一行（照草图两段墙）。
    第十版：崖上贴崖一行（E-1）和崖脚一行（E+2）要是草（崖图块只画了接草）——这一档不行就换另一档；错台之间至少隔两列。"""
    c0 = _cls0()
    out = {}
    for cdef in CLIFFS:
        rng = np.random.default_rng(cdef["seed"])
        E = {}
        lvl, run = 0, 0
        calm = set(range(cdef["x1"] - 3, cdef["x1"] + 1))
        for a, b in cdef["stairs"]:
            calm |= set(range(a - 3, b + 4))
        ok = lambda ee, x: c0[ee - 1, x] == "G" and c0[ee + 2, x] == "G"
        for x in range(cdef["x0"], cdef["x1"] + 1):
            base = cdef["base"] + (1 if cdef["name"] == "北高台" and x < 31 else 0)
            run += 1
            if x not in calm and run >= rng.integers(3, 7) and x + 1 not in calm:
                lvl = -1 - lvl                                         # 崖沿在两档之间来回进退
                run = 0
            if x not in calm and not ok(base + lvl, x) and ok(base - 1 - lvl, x):
                lvl = -1 - lvl
                run = 0
            E[x] = base + lvl
        xs = sorted(E)
        for i in range(1, len(xs) - 1):                                # 只有一列的错台抹平（错台件两列宽，两次错台之间至少隔两列）
            x = xs[i]
            if E[xs[i - 1]] == E[xs[i + 1]] != E[x] and x not in calm: E[x] = E[xs[i - 1]]
        if E[xs[0]] != E[xs[1]]: E[xs[0]] = E[xs[1]]
        bad = [x for x in E if x not in calm and not ok(E[x], x)]
        if bad: print(cdef["name"], "崖沿或崖脚不在草上的列", bad)
        out[cdef["name"]] = E
    return out


def cliffs():
    """出崖件（贴地摆，左上角像素坐标）和崖脚影子（格）。"""
    cj = json.load(open(ROOT / "art_work/screen_trial_20261123/cliff_v3/cliff_v3.json", encoding="utf-8"))
    up = cj["up"]
    T = 64
    pieces, shades = [], []
    uses = {}

    def take(lst, key):
        k = uses.get(key, 0)
        uses[key] = k + 1
        return lst[k % len(lst)]

    for cdef in CLIFFS:
        E = cliff_edges()[cdef["name"]]
        x0, x1 = cdef["x0"], cdef["x1"]
        stairs = set(cdef["stairs"])
        end_kind = cdef["east"]
        xe = x1 - 1 if end_kind and end_kind[0] == "side_n" else x1   # 往北拐的东头留一列给转角
        x = x0
        while x <= xe:
            if x in stairs:
                pieces.append(dict(file=CL + cj["stairs"], px=x * T, py=round((E[x] - up) * T), cliff=cdef["name"]))
                x += 3
                continue
            if x + 1 <= xe and x + 1 not in stairs and E[x + 1] != E[x] and cj["step"].get(str(E[x + 1] - E[x])):
                pieces.append(dict(file=CL + take(cj["step"][str(E[x + 1] - E[x])], E[x + 1] - E[x]), px=x * T, py=round((E[x] - up) * T), cliff=cdef["name"]))
                x += 2
                continue
            pieces.append(dict(file=CL + take(cj["straight"], "s"), px=x * T, py=round((E[x] - up) * T), cliff=cdef["name"]))
            x += 1
        for xx in range(x0, xe + 1):
            shades.append((xx, E[xx] + 2))
        if end_kind:
            kind, lim = end_kind
            ey = E[xe]
            if kind == "side_n":                                      # 东头转角（西头转角左右翻）+ 往北的东侧崖
                pieces.append(dict(file=CL + cj["corner"], px=(x1 - 1) * T + T, py=round((ey - up) * T), flip=True))
                for r in range(lim, int(np.floor(ey - up)) + 1):
                    pieces.append(dict(file=CL + cj["side_w"][r % len(cj["side_w"])], px=(x1 + 1) * T - 16, py=r * T, flip=True))
            else:                                                     # 东头接往南的西侧崖（台地在东边）
                for r in range(ey, lim):
                    pieces.append(dict(file=CL + cj["side_w"][r % len(cj["side_w"])], px=(x1 + 1) * T - 16, py=r * T))
    return pieces, shades


def yard_fences(yards=None):
    """yards 不给就用本文件的 YARDS（商店街第二版的补充摆设 shop_street_decor.py 传自己的）。"""
    out = []
    for name, (x0, y0, x1, y1), kind, (side, g0, g1) in (YARDS if yards is None else yards):
        hf, vf = (SS + "fence_picket_h.png", SS + "fence_picket_v.png") if kind == "picket" else (SS + "fence_bamboo_h.png", SS + "fence_bamboo_v.png")
        hw = 2.77 if kind == "picket" else 2.73
        for yy, s in ((y0 + 0.9, "n"), (y1 + 0.9, "s")):
            x = x0 + 0.2
            while x + hw <= x1 + 1.0:
                gate = side == s and g0 >= 0 and not (x + hw <= g0 or x >= g1 + 1)
                if not gate: out.append(dict(name=f"{name}围栏", file=hf, x=x + hw / 2, y=yy, kind="fence"))
                x += hw
        for xx in (x0 + 0.5, x1 + 0.5):
            y = y0 + 1.0
            while y + 3.0 <= y1 + 1.0:
                out.append(dict(name=f"{name}围栏", file=vf, x=xx, y=y + 3.0, kind="fence"))
                y += 3.0
    return out


def fields():
    out = []
    for x in (47, 49, 51):                                   # 北台茶畦
        out.append(dict(name="北台茶畦", file=SS + "tea_row_v.png", x=x + 0.5, y=10.0, kind="crop"))
    for x in range(77, 89, 2):                               # 东岸茶园
        out.append(dict(name="东岸茶园", file=SS + "tea_row_v_l8.png", x=x + 0.5, y=34.8, kind="crop"))
    for (x, y, f) in [(83.3, 46.2, "bed_leafy"), (86.6, 46.2, "bed_tomato"), (83.3, 48.0, "bed_tomato"), (86.6, 48.0, "bed_leafy"),
                      (6.5, 13.4, "bed_leafy"), (6.5, 15.4, "bed_tomato"),
                      (34.0, 57.4, "bed_leafy"), (34.0, 59.1, "bed_tomato")]:
        out.append(dict(name="菜畦", file=SS + f + ".png", x=x, y=y, kind="crop"))
    return out


def on_cliff(x, y):
    """林子的树脚落在土崖那一条（崖沿上方 1 格到崖脚下方 1.3 格）就不种，崖面清楚地伸进林子。"""
    for E in cliff_edges().values():
        xi = int(round(x))
        if xi in E and E[xi] - 1.0 <= y <= E[xi] + 3.3: return True
    return False


def forests(a):
    """外围林子：每片一种树，交错排，树冠连成片；靠里的一圈用小一号的。"""
    big = forest_mask(a)
    lab, n = ndimage.label(big)
    species = ["hinoki", "shii", "beech", "enoki", "hinoki", "shii"]
    out = []
    rng = np.random.default_rng(5)
    H, W = a.shape
    for k in range(1, n + 1):
        m = lab == k
        ys, xs = np.nonzero(m)
        cx = xs.mean()
        sp = species[(k + int(cx // 30)) % len(species)]
        edge = m & ~ndimage.binary_erosion(m, iterations=1)          # 靠草地的一圈
        clear = ndimage.binary_dilation(np.isin(a, list("fSHBKDrpm")), np.ones((3, 7), bool), iterations=1)   # 离田、房子、路三格以内不种（树冠不盖住）
        y = ys.min() + 0.8
        row = 0
        while y < ys.max() + 2.6:                                     # 林子贴着地图边的往外多种一排，边上不露草
            off = (row % 2) * 1.15 + rng.uniform(-0.3, 0.3)
            x = xs.min() - 1.0 + off
            while x < xs.max() + 2.0:
                xi, yi = int(np.clip(round(x), 0, W - 1)), int(np.clip(round(y - 0.6), 0, H - 1))
                if m[yi, xi] and not clear[yi, xi] and not on_cliff(x, y):
                    small = edge[yi, xi] and rng.random() < 0.6 or rng.random() < 0.15
                    out.append(dict(name="林子", file=SS + f"forest_{sp}_{'small' if small else 'big'}.png",
                                    x=x + rng.uniform(-0.6, 0.6), y=y + rng.uniform(-0.35, 0.35), kind="forest"))
                x += rng.uniform(2.0, 2.7)
            y += rng.uniform(1.45, 1.9)
            row += 1
    return out


def props():
    """逐片手摆（照草图标注和样张的成组摆法）。new: 一屏试做照样张画的（objects.py 的件名）；其余为现有素材。"""
    P = []

    def add(name, src, x, y, kind="prop"):
        P.append(dict(name=name, file=src, x=x, y=y, kind=kind))

    # 北台：稻荷小祠、鸟居、参道石灯笼、樱
    add("稻荷小祠", MW + "prop_稻荷小祠.png", 24.5, 6.2)
    add("鸟居", MW + "prop_鸟居.png", 24.5, 17.6)
    for x, y in ((22.0, 11.8), (27.0, 11.8), (22.0, 19.0), (27.0, 19.0)):
        add("参道石灯笼", SS + "lantern_stone.png", x, min(y, 17.6))
    for x, y in ((18.5, 9.0), (31.5, 10.0), (32.5, 16.0)):
        add("樱", SS + "forest_ume_big.png", x, y, "tree")
    add("北池柳", VC + "tree_willow_h397.png", 63.5, 15.0, "tree")
    add("北台茶棚", SS + "wisteria_trellis.png", 45.0, 13.6)
    add("北台长椅", "new:长椅", 54.5, 9.6)
    # 广场：神木、告示板、长椅、早市、季节小摊、路灯、花
    add("神木", "new:神木", 37.0, 44.2, "tree")
    add("告示板", "new:告示板", 50.5, 38.6)
    add("长椅A", "new:长椅", 44.5, 39.6)
    add("长椅B", "new:长椅", 57.5, 49.6)
    for x, y in ((33.2, 35.4), (62.0, 35.4), (33.2, 50.6), (61.8, 50.4), (41.0, 34.0), (46.5, 34.0), (40.0, 50.4), (45.6, 50.4)):
        add("路灯", "new:路灯", x, y)
    add("集会所门口花盆", "new:花盆", 41.2, 34.6)
    add("集会所门口花盆", "new:花盆", 46.0, 34.6)
    # 餐馆河畔露天座、钓点码头
    add("河畔露天座", SS + "cafe_parasol_set.png", 61.8, 32.6)
    add("河畔码头", "new:码头", 64.6, 33.2)
    add("东岸钓点码头", "new:码头", 69.4, 46.6)
    # 桥
    add("中桥", "new:石桥", 66.6, 43.4, "flat")
    add("南桥", SS + "bridge_wood.png", 66.0, 62.2, "flat")
    # 杂货卸货院、斗虫塔前、铁匠炉场、木料场、东岸、西南花圃
    for name, f, x, y in (("木箱", "crate_stack", 16.8, 28.0), ("木桶", "barrel", 18.6, 27.6), ("木桶", "barrel", 19.4, 27.9),
                          ("板车", "handcart", 17.6, 31.2), ("麻袋", "sack_pile", 19.2, 30.4),
                          ("铁砧", "anvil_stump", 9.0, 68.6), ("淬火槽", "quench_tub", 11.0, 68.8), ("煤槽", "coal_bin", 13.2, 68.6),
                          ("柴堆", "firewood_small", 15.6, 68.4), ("磨刀轮", "grindstone", 16.8, 69.6),
                          ("原木堆", "log_pile", 78.0, 64.0), ("原木堆", "log_pile", 80.2, 64.2), ("木板摞", "plank_stack", 86.0, 64.0),
                          ("锯木架", "sawhorse", 83.0, 65.0), ("工作台", "workbench_out", 88.0, 65.6), ("工具棚", "tool_shed", 76.8, 66.2),
                          ("稻草人", "scarecrow", 88.0, 46.8)):
        add(name, SS + f + ".png", x, y)
    add("东岸菜园樱", SS + "forest_ume_big.png", 77.5, 47.0, "tree")
    # 榉（小圆冠树）、柳、樱
    for x, y, t in ((8.5, 37.0, "new:树A"), (34.5, 62.0, "new:树B"), (77.5, 19.0, "new:树A"), (87.5, 22.0, "new:树B")):
        add("榉", t, x, y, "tree")
    for x, y in ((71.2, 58.0), (57.5, 71.0)):                 # 河边柳：不压南台地崖的河边收头
        add("柳", VC + "tree_willow_h397.png", x, y, "tree")
    for x, y in ((11.5, 44.0), (18.5, 71.0)):
        add("樱", SS + "forest_ume_big.png", x, y, "tree")
    # 灌木、花
    for x, y in ((35.0, 56.8), (36.6, 56.8), (46.5, 69.0), (57.5, 69.0), (15.6, 43.2), (16.4, 17.2), (17.8, 17.2), (85.5, 38.2), (86.8, 38.2),
                 (21.4, 34.8), (33.0, 34.6), (63.0, 23.6), (50.5, 34.6), (39.8, 24.0)):
        add("灌木", "new:大灌木", x, y)
    for x, y in ((10.0, 17.4), (14.6, 17.4), (31.4, 47.6), (47.0, 56.8), (60.6, 56.8), (66.0, 70.0)):
        add("小灌木", "new:小灌木", x, y)
    for x, y in ((20.6, 23.4), (32.2, 23.4), (36.0, 50.2), (62.2, 44.8), (73.0, 37.6), (45.0, 70.6)):
        add("白花", "new:白花", x, y)
    # 出口路牌
    for x, y in ((2.5, 46.6), (93.0, 39.0), (45.5, 2.6), (43.0, 74.6)):
        add("路牌", SS + "signpost_arrows.png", x, y)
    # ---- 第二版补：空地按“成组、靠路边和房侧”补树、灌木、花、灯 ----
    # 北台：高桥家门边、参道两侧、石垣顶上一排树、北池边
    for x, y, t in ((8.6, 16.8, "new:大灌木"), (16.6, 17.0, "new:小灌木"), (20.8, 13.0, "new:白花"), (28.2, 13.0, "new:白花")):
        add("北台花木", t, x, y)
    for x, y, t in ((35.2, 8.0, "new:树A"), (29.4, 17.4, "new:树B"), (47.5, 15.8, "new:树A"), (57.0, 16.8, "new:树B"),
                    (73.8, 7.0, "new:树A"), (77.0, 13.5, "new:树B"), (72.8, 21.0, "new:树A")):
        add("北台树", t, x, y, "tree")
    for x, y in ((52.2, 16.2), (59.6, 11.0)):
        add("池边芦苇", SS + "reed_clump.png", x, y)
    for x, y in ((55.0, 12.6), (56.8, 14.2)):
        add("睡莲", SS + "lily_pads_a.png", x, y, "flat")
    for x, y in ((50.6, 11.2), (60.2, 16.6)):
        add("池边花", "new:白花", x, y)
    # 西边中段：卸货院旁、斗虫塔前后、西路两侧
    for x, y, t in ((6.0, 26.5, "new:树B"), (11.0, 31.5, "new:树A"), (5.5, 41.0, "new:树A"), (13.6, 50.0, "new:树B")):
        add("西边树", t, x, y, "tree")
    for x, y, t in ((9.0, 27.0, "new:大灌木"), (13.2, 39.6, "new:大灌木"), (21.2, 46.8, "new:小灌木"), (31.8, 46.8, "new:小灌木"),
                    (7.0, 50.4, "new:白花"), (16.0, 50.4, "new:白花")):
        add("西边花木", t, x, y)
    for x, y in ((6.0, 46.4), (14.0, 46.4), (22.6, 50.2)):
        add("路灯", "new:路灯", x, y)
    # 南边：花圃、博物馆门前、南出口路两侧
    for x, y, t in ((30.6, 69.6, "new:树A"), (37.0, 66.0, "new:树B"), (44.8, 66.4, "new:树A"), (61.0, 67.8, "new:树B")):
        add("南边树", t, x, y, "tree")
    for x, y in ((46.6, 64.6), (57.6, 64.6), (37.8, 58.6), (45.6, 58.6)):
        add("路灯", "new:路灯", x, y)
    for x, y, t in ((47.8, 64.8, "new:花盆"), (56.4, 64.8, "new:花盆"), (32.6, 58.6, "new:大灌木"), (36.6, 58.6, "new:小灌木"),
                    (49.0, 66.6, "new:白花"), (55.0, 66.6, "new:白花")):
        add("南边花木", t, x, y)
    # 河东：东路两侧、木工坊门前、茶园边
    for x, y, t in ((75.6, 30.0, "new:树B"), (91.4, 43.0, "new:树A"), (73.8, 56.6, "new:树A")):
        add("河东树", t, x, y, "tree")
    for x, y in ((76.0, 38.4), (86.0, 38.4), (76.0, 60.4)):
        add("路灯", "new:路灯", x, y)
    for x, y, t in ((79.0, 60.8, "new:大灌木"), (88.6, 60.8, "new:大灌木"), (90.0, 35.6, "new:白花"), (75.8, 36.0, "new:小灌木")):
        add("河东花木", t, x, y)
    # 广场：早市旁菜箱、集会所两侧花箱
    for x, y in ((38.6, 34.6), (49.6, 34.6)):
        add("花箱", SS + "planter_box_wood.png", x, y)
    return P


def market():
    """周六早市（每周六 8:00～14:00，风物志「天时篇」后开）和秋天的季节小摊：平时不摆，开市时才出现（11-23 用户同意）。"""
    out = []
    for x, y in ((48.0, 44.6), (52.4, 44.6), (48.0, 48.2), (52.4, 48.2)):
        out.append(dict(name="早市摊", file="new:早市摊", x=x, y=y, kind="prop"))
    for x, y in ((50.2, 44.8), (50.2, 48.4)):
        out.append(dict(name="菜箱", file=SS + "veg_crates.png", x=x, y=y, kind="prop"))
    return out


PEOPLE = [(44.0, 41.0), (52.0, 46.6), (30.0, 49.6), (60.0, 38.0), (21.0, 15.0)]


if __name__ == "__main__":
    c = build_cls()
    from collections import Counter
    print("地面", Counter("".join("".join(r) for r in c)))
    a = raw()
    print("房子", [(h["name"], h["x"], h["y"]) for h in houses(a)])
    print("林子树", len(forests(a)), "围栏", len(yard_fences()), "田", len(fields()), "摆件", len(props()))
