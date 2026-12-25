# 流萤商店街第二版（2026-11-23 用户：“直接换正式格式”，2026-11-24 改为调用通用模块 outdoor_v2.py 并合并第五版补摆）。
# 本文件只保留商店街自己的布局、房子表、摆件清单与点位；通用的格子对齐、林子遮盖、屋顶放开与导出在 outdoor_v2.py。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/shop_street_v2.py
import sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE / "screen_trial"))
import grid_layout as GL  # noqa: E402
import outdoor_v2 as OV2  # noqa: E402
import full_layout as FL  # noqa: E402
import shop_street_decor as SD  # noqa: E402

V2 = OV2.V2_ASSETS
SS = OV2.SS_ASSETS
TRIAL_ASSETS = HERE / "screen_trial" / "assets"
# 房子：布局代码、占地宽高（格）、门在占地左边第几格、去哪
HOUSES = {"杂货店": ("S", 12, 10, 5, ""), "斗虫用品店": ("S", 8, 8, 3, ""), "餐馆": ("S", 12, 10, 5, ""),
          "高桥家": ("J", 7, 6, 3, ""), "铁匠铺": ("S", 12, 10, 5, ""), "维修铺": ("S", 7, 6, 3, ""),
          "集会所": ("P", 12, 11, 5, ""), "木工坊": ("K", 14, 9, 6, ""), "斗虫塔": ("P", 5, 8, 1, "bug_tower_1f"),
          "博物馆": ("P", 13, 8, 6, "museum_1f")}
EXITS = {"W": ("sakurazaka", "樱坂"), "E": ("farm_formal", "农场"), "N": ("furinkoji", "风铃巷"), "S": ("sea_slope", "潮风坂")}
NEW_ART = {"柳树": "tree_willow", "路灯": "iron_lamp", "神木": "tree_sacred_shinboku", "告示板": "notice_board", "长椅": "park_bench", "树A": "tree_round_a",
           "树B": "tree_round_b", "大灌木": "shrub_big", "小灌木": "shrub_small", "白花": "flower_white", "花盆": "flower_pot",
           "石桥": "bridge_stone", "码头": "dock", "菜摊": "stall_veg", "果摊": "stall_fruit"}
SPRING_V2 = {"tree_round_a", "tree_round_b", "tree_sacred_shinboku", "tree_willow"}
_, BY_ART = OV2.load_rules()
STALL_K = [0]


def res_path(f):
    """试验图里的图名 → 正式素材路径。"""
    if f.startswith("new:"):
        nm = f[4:]
        if nm == "早市摊":
            nm = "菜摊" if STALL_K[0] % 2 == 0 else "果摊"
            STALL_K[0] += 1
        if NEW_ART[nm] in SPRING_V2:
            return V2.replace("/v2/", "/spring/") + NEW_ART[nm] + ".png"
        return V2 + NEW_ART[nm] + ".png"
    p = (TRIAL_ASSETS / f).resolve()
    return "res://" + p.relative_to(ROOT).as_posix()


def snap_item(it):
    return OV2.snapped(it, res_path(it["file"]), BY_ART)


def main():
    a = FL.raw()
    cls = FL.build_cls()
    H, W = cls.shape
    g = GL.Grid("shop_street", "流萤商店街", W, H)
    code = {"G": "g", "P": "s", "R": "d", "W": "w"}
    for y in range(H):
        for x in range(W):
            g.g[y][x] = code[cls[y, x]]
    # 桥：草图上的桥格压在水上的算桥（能走、能钓）
    for y, x in zip(*np.nonzero(a == "b")):
        if cls[y, x] == "W":
            g.g[y][x] = "B"
    # 林子：草图上的林子格里，真有林子树、树冠盖住过半的才挡路
    fm = FL.forest_mask(a)
    tree_items = [snap_item(i) for i in FL.forests(a) + [i for i in FL.props() if i.get("kind") == "tree"]]
    cover = OV2.forest_cover(H, W, tree_items, res_path)
    STALL_K[0] = 0
    for y, x in zip(*np.nonzero(fm & cover)):
        if g.g[y][x] in "gd":
            g.g[y][x] = "f"
    # 石阶：石阶那几列崖面两行铺成石阶连着的路，能走；崖面其余格由 map_earth_cliff.gd 现算挡路
    E_all = FL.cliff_edges()
    heights = np.zeros((H, W), np.int8)
    for cd in FL.CLIFFS:
        E = E_all[cd["name"]]
        for x in range(cd["x0"], cd["x1"] + 1):
            heights[:E[x], x] += 1
        for a0, b0 in cd["stairs"]:
            for x in range(a0, b0 + 1):
                for y in (E[a0], E[a0] + 1):
                    g.g[y][x] = g.g[E[a0] - 1][x]
    # 摆件
    items = [snap_item(i) for i in FL.houses(a) + FL.yard_fences() + FL.fields() + FL.forests(a) + FL.props() + SD.items(FL.yard_fences)]
    items = SD.adjust(items, res_path)
    for it in items:
        if it["file"].endswith("tree_willow_h397.png"):
            it["file"] = "new:柳树"
    PLAZA_MOVE = {"神木": (46.5, 46.0), "告示板": (40.0, 45.0), "长椅A": (36.0, 36.4), "长椅B": (56.0, 51.4)}
    for it in items:
        if it["name"] in PLAZA_MOVE:
            it["x"], it["y"] = PLAZA_MOVE[it["name"]]
    for it in items:
        if it["name"] not in ("中桥", "南桥"):
            continue
        cells = [(y, x) for y in range(H) for x in range(W) if g.g[y][x] == "B" and abs(x - it["x"]) < 8 and abs(y - (it["y"] - 1)) < 5]
        rows = sorted({y for y, _ in cells})
        xs = sorted({x for _, x in cells})
        r = rows[(len(rows) - 1) // 2]
        for y, x in cells:
            if y != r:
                g.g[y][x] = "w"
        it["file"] = FL.SS + "bridge_wood.png"
        it["x"] = (xs[0] + xs[-1] + 1) / 2
        it["span"] = len(xs) + 1
        it["y"] = r + 0.5 - 56 / 64 + 128 / 64

    art, roofs, bare = [], [], []
    for it in items:
        rp = res_path(it["file"])
        w, h = OV2.size_cells(rp)
        k = it.get("kind", "prop")
        x, y = it["x"], it["y"]
        art.append(OV2.make_art_entry(it, rp, BY_ART))
        if k == "house":
            cde, fw, fh, dx, to = HOUSES[it["name"]]
            left, top = int(round(x - fw / 2)), int(round(y)) - fh
            g.building(cde, left, top, fw, fh, it["name"], None, (left + dx, top + fh - 1), to=to)
            roofs.append([left, top, fw, fh])
            bare.extend(OV2.house_bare_cells(g, rp, x, y, left, top, fw, fh))
        elif k == "fence" and h > w:
            for cy in range(max(0, int(y - h + 0.6)), min(H, int(y - 0.4) + 1)):
                if g.g[cy][int(x)] in "gd":
                    g.g[cy][int(x)] = "p"

    market = []
    MARKET_SHIFT = {48.0: 55.8, 52.4: 60.2, 50.2: 58.0}
    for it in FL.market():
        it = dict(it, x=MARKET_SHIFT.get(it["x"], it["x"]))
        rp = res_path(it["file"])
        w, _h = OV2.size_cells(rp)
        for cy in range(int(it["y"]) - 2, int(it["y"]) + 1):
            for cx in range(int(it["x"] - w / 2), int(np.ceil(it["x"] + w / 2))):
                if g.g[cy][cx] == "s":
                    g.g[cy][cx] = "m"
        _kid, rule = BY_ART.get(rp, (None, {}))
        market.append(dict(name=it["name"], file=rp, x=it["x"], y=it["y"], kind="prop", layer="摆设", node=rule.get("node", "设施"), fade=False))

    # 出口
    for side, (to, text) in EXITS.items():
        if side in "WE":
            x, xi = (0, 1) if side == "W" else (W - 1, W - 2)
            cells = [(x, y) for y in range(H) if cls[y, xi] in "RP"]
            for cx, cy in cells:
                g.g[cy][cx] = g.g[cy][xi]
        else:
            y, yi = (0, 1) if side == "N" else (H - 1, H - 2)
            cells = [(x, y) for x in range(W) if cls[yi, x] in "RP"]
            for cx, cy in cells:
                g.g[cy][cx] = g.g[yi][cx]
        if not cells:
            print("没有出口路", side)
            continue
        xs, ys = [c[0] for c in cells], [c[1] for c in cells]
        mx, my = (min(xs) + max(xs)) / 2 + 0.5, (min(ys) + max(ys)) / 2 + 0.5
        arrive = {"W": [2, my], "E": [W - 3, my], "N": [mx, 2], "S": [mx, H - 3]}[side]
        g.exit(cells, to, text, arrive)

    # 地点
    by = {it["name"]: it for it in art}
    bd = by["告示板"]
    g.spots["告示板前"] = [bd["x"], bd["y"] + 0.6]
    sk = by["神木"]
    g.spots["广场"] = [sk["x"], sk["y"] + 1.5]
    mx = sum(m["x"] for m in market) / len(market)
    my = sum(m["y"] for m in market) / len(market)
    g.spots["早市"] = [round(mx, 2), round(my + 0.6, 2)]
    g.spots["季节小摊"] = [round(sk["x"] + 5.5, 2), round(sk["y"] + 3.0, 2)]
    g.spots["季节小摊后"] = [round(sk["x"] + 5.5, 2), round(sk["y"] + 1.5, 2)]
    k = 1
    for nm in ("长椅A", "长椅B"):
        b = by[nm]
        for dx in (-0.5, 0.5):
            g.spots[f"长椅·{k}"] = [round(b["x"] + dx, 2), round(b["y"] - 1.5, 2)]
            k += 1
    for k in g.spots:
        g.spots[k] = [round(v, 1) for v in g.spots[k]]
    start = (int(sk["x"]), int(sk["y"] + 2))

    # 村中心的路全铺石板；北台公园游乐区及公园小路铺 park_path_tile.png（地面 dirt 格）
    for y in range(H):
        for x in range(W):
            if g.g[y][x] == "d":
                g.g[y][x] = "s"
    for y in range(4, 10):
        for x in range(45, 53):
            if g.g[y][x] in "gds":
                g.g[y][x] = "d"
    for y in range(7, 9):
        for x in range(53, 63):
            if g.g[y][x] in "gds":
                g.g[y][x] = "d"
    for y in range(5, 8):
        for x in range(60, 64):
            if g.g[y][x] in "gds":
                g.g[y][x] = "d"

    roof_open = OV2.compute_roof_open(g, roofs, bare)
    OV2.export_v2(
        g, GL, start, art,
        heights=heights, houses=roofs, roof_open=roof_open, market=market,
        ground={
            "dirt_tex": SS + "park_path_tile.png",
            "dirt_tex_world": 64.0,
            "dirt_tex_aspect": 1.0,
        },
        version="v2_20261123", default_area="town",
    )


if __name__ == "__main__":
    main()
