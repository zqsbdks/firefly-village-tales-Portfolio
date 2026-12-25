# 御岳（清源神社＋惊蛰宫遗址）第二版（2026-11-24 照效果图 F:/gg_api/验收证据/20261123_户外地图效果图/清源神社/ 重做，走通用户外第二版 outdoor_v2.py + build_outdoor_v2.gd）。
# 格子底子沿用现有布局 layouts/misake.json（房子、出口、主路、河、池塘、门、地点、能砍树、补杂物区、大障碍都不动），只改：
#   - 零散灌木格 b 收掉（大障碍角落附近的保留），能砍树只留 wood 表里那一格；
#   - 林子按种下的树实际遮盖重算 f（只种一种树：椎树），边缘林子保持原来 3～10 格厚；
#   - 拜殿南边石垣只留最下一行挡路，石垣中间参道铺石板；
#   - 摆设：参道两侧石灯笼成对、两座鸟居、狛犬一对、拜殿前香资箱、绘马架和结签架对称、手水舍（出水口静止）、社务所门前护身符台、
#     节日用地外侧收起的摊位木架、四角路灯、神木、惊蛰宫遗址（石地面＋断柱、柱础、碎瓦、倒梁、断灯笼），河上的桥照旧；
#   - 空草地按 1080p 一屏不超过约 6×6 格空地自动补成组的树团、灌木花丛（避开路、点位、节日摆设、补杂物区）。
# 用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/map_grid/misake_v2.py
import json
import random
import re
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
LAYOUT = HERE / "layouts" / "misake.json"
# 旧版布局存一份底子（第一次跑时从现有 misake.json 拷），以后重跑都从底子出发，不叠加改动
BASE = HERE / "layouts" / "misake_base_v1.json"

W, H = 144, 104
rng = random.Random(20261124)


def load_base():
    if not BASE.exists():
        BASE.write_text(LAYOUT.read_text(encoding="utf-8"), encoding="utf-8")
    return json.loads(BASE.read_text(encoding="utf-8"))


def keep_points():
    """这张图上挂着的点（村民日程、节日站位、采集捕虫点、节日摆设框），摆东西时绕开。返回 [(x, y, 半径格)]。"""
    pts = []
    vt = (ROOT / "config/villagers.json").read_text(encoding="utf-8")
    for m in re.finditer(r'\[\s*"misake",\s*([-\d.]+),\s*([-\d.]+)', vt):
        pts.append((float(m.group(1)) / 16, float(m.group(2)) / 16, 1.2))
    gd = (ROOT / "runtime/clear_farm_map.gd").read_text(encoding="utf-8")
    for m in re.finditer(r'\["misake",\s*([-\d.]+),\s*([-\d.]+)', gd):
        pts.append((float(m.group(1)) / 16, float(m.group(2)) / 16, 1.5))
    fd = json.loads((ROOT / "config/festival_decor.json").read_text(encoding="utf-8"))

    def walk(o):
        if isinstance(o, dict):
            if o.get("map") == "misake" and "rect" in o:
                x, y, w, h = o["rect"]
                for yy in range(int(y), int(y + h)):
                    for xx in range(int(x), int(x + w + 0.99)):
                        pts.append((xx + 0.5, yy + 0.5, 1.0))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(fd)
    return pts


class G:
    pass


def main():
    base = load_base()
    rows = [list(r) for r in base["rows"]]
    g = GL.Grid("misake", "御岳", W, H, area="field")
    g.g = rows
    g.doors = base["doors"]
    g.exits = base["exits"]
    g.spots = base["spots"]
    g.labels = base["labels"]
    g.debris_zones = base["debris_zones"]
    wood = dict(base["wood"])
    big = base.get("big_obstacles", [])
    base_f = np.array([[c == "f" for c in r] for r in rows])

    pts = keep_points()
    # 北边林缘加厚：每列林子下沿往下再长 2 行（第二轮：原来只看得到一排树干）
    for x in range(W):
        r0 = next((y for y in range(1, 30) if not base_f[y, x]), None)
        if r0 is None or r0 > 20:
            continue
        for y in (r0, r0 + 1):
            near_path = any(rows[yy][xx] in "sdotBx" for yy in range(y - 1, y + 3) for xx in range(x - 2, x + 3) if 0 <= xx < W and 0 <= yy < H)
            if rows[y][x] == "g" and not near_path and not any(zx <= x < zx + zw and zy <= y < zy + zh for zx, zy, zw, zh in [z["rect"] for z in base["debris_zones"]]):
                base_f[y, x] = True
                rows[y][x] = "f"
    for v in g.spots.values():
        pts.append((v[0] + 0.5, v[1] + 0.5, 2.0))
    for d in g.doors:
        pts.append((d["at"][0] + 0.5, d["at"][1] + 1.5, 1.5))
    for e in g.exits:
        pts.append((e["arrive"][0] + 0.5, e["arrive"][1] + 0.5, 2.0))
    nook = set()
    for b in big:
        nook.add(tuple(b["cell"]))
        for w_ in b.get("walls", []):
            nook.add((w_[0], w_[1]))
        if b.get("chest"):
            nook.add(tuple(b["chest"]["cell"]))
            nook.add(tuple(b["chest"]["stand"]))
    debris = [z["rect"] for z in g.debris_zones]

    def near_point(x, y, r=0.0):
        for px, py, pr in pts:
            if (px - x) ** 2 + (py - y) ** 2 < (pr + r) ** 2:
                return True
        return False

    def in_debris(cx, cy, pad=0):
        return any(x - pad <= cx < x + w + pad and y - pad <= cy < y + h + pad for x, y, w, h in debris)

    def near_code(cx, cy, codes, r):
        for yy in range(cy - r, cy + r + 1):
            for xx in range(cx - r, cx + r + 1):
                if 0 <= xx < W and 0 <= yy < H and rows[yy][xx] in codes:
                    return True
        return False

    # ---------- 1. 格子整理 ----------
    for y in range(H):
        for x in range(W):
            c = rows[y][x]
            if c == "b":   # 零散灌木格全收掉（大障碍角落的围挡由 big_obstacles 的 walls 自己挡、自己画）
                rows[y][x] = "g"
            if c == "c" and f"{x},{y}" not in wood:
                rows[y][x] = "g"
    # 拜殿南边石垣：只留最下一行（54）挡路，上两行成草地；中间参道铺石板，两头石阶格并进石垣
    for y in (52, 53):
        for x in range(12, 64):
            if rows[y][x] == "k":
                rows[y][x] = "g"
        for x in range(35, 41):
            rows[y][x] = "s" if 36 <= x <= 39 else "g"
    for x in range(35, 41):
        rows[54][x] = "s" if 36 <= x <= 39 else "k"
    # 两座鸟居：柱子按图实际位置挡路（规则表 pillars），原来的柱子格改回地面
    for y in (57, 91):
        for x in (35, 40):
            rows[y][x] = "g"

    # 神木的装饰树格、祭坛最上一行图盖不满，交给规则表按图挡路
    for y in range(H):
        for x in range(W):
            if rows[y][x] == "T":
                rows[y][x] = "g"
    for x in range(93, 98):
        if rows[41][x] == "p":
            rows[41][x] = "g"
    # 本殿与拜殿之间铺一段石板相连（原来中间只有一小块石板）
    for y in range(29, 33):
        for x in range(36, 40):
            if rows[y][x] == "g":
                rows[y][x] = "s"
    # 手水舍底下和前面铺石板，接到参道（原来的设施格 42..45×47..49）
    for y in range(47, 50):
        for x in range(40, 46):
            if rows[y][x] in "gp":
                rows[y][x] = "s"
    for y in (48, 49):
        for x in (43, 44):
            rows[y][x] = "u"

    items = []

    def add(name, f, x, y, **kw):
        d = dict(name=name, file=f, x=float(x), y=float(y))
        d.update(kw)
        items.append(d)
        return d

    # ---------- 2. 林子（只种椎树，大小两种交错镜像，冠叠一半） ----------
    forest_items = []
    idx = 0
    row = 0
    y = 1.0
    while y <= H:
        x = 0.8 + (1.4 if row % 2 else 0.0)
        while x <= W:
            jx = x + rng.uniform(-0.5, 0.5)
            cx, cy = int(jx), int(y) - 1
            # 树冠（左右约 2.6 格、往上约 5.5 格）不压房子、能砍的树、遗址
            near_thing = any(rows[yy][xx] in "EPJ" for yy in range(max(0, int(y) - 6), min(H, int(y) + 1))
                             for xx in range(max(0, int(jx - 2.6)), min(W, int(jx + 2.6) + 1)))
            near_thing = near_thing or any(abs(int(k_.split(",")[0]) + 0.5 - jx) < 5.2 and abs(int(k_.split(",")[1]) + 1 - y) < 5.5 for k_ in wood)
            if 0 <= cx < W and 0 <= cy < H and base_f[cy, cx] and not near_thing:
                big_t = rng.random() < 0.62
                forest_items.append(dict(
                    name=f"林子树_{idx}", file=SS + ("forest_shii_big.png" if big_t else "forest_shii_small.png"),
                    x=round(jx, 2), y=float(y), kind="forest", node="林子", flip_h=rng.random() < 0.5, fade=True, snap=False))
                idx += 1
            x += rng.uniform(2.4, 3.2)
        y += rng.choice([1.0, 2.0, 2.0])
        row += 1
    pt_cells = {(int(px), int(py)) for px, py, pr in pts if pr <= 1.5}
    cover = OV2.forest_cover(H, W, forest_items, lambda p: p)
    for yy in range(H):
        for xx in range(W):
            if base_f[yy, xx]:
                rows[yy][xx] = "f" if cover[yy, xx] and (xx, yy) not in pt_cells else "g"
    items += forest_items

    # ---------- 3. 能砍的树（wood 表每格一棵，位置不动） ----------
    for key, sp in wood.items():
        wx, wy = map(int, key.split(","))
        rows[wy][wx] = "c"
        add(f"能砍的树_{wx}_{wy}", WLD + f"wildtree_{sp}.png", wx + 0.5, wy + 1.0 - 2.0 / 16.0,
            kind="wild_tree", node="能砍的树", item_id=f"wild_tree_{sp}", sway=3.0, fade=True, snap=False)

    # ---------- 4. 房子（位置同旧图） ----------
    houses = [("本殿", 37.0, 29.0), ("朝仓家", 19.0, 28.0), ("拜殿", 37.5, 41.0), ("社务所", 22.0, 46.0),
              ("神乐殿", 50.0, 46.0), ("神官住处", 84.5, 51.0)]
    for nm, hx, hy in houses:
        add(nm, WLD + f"house_{nm}.png", hx, hy, kind="house", node="房子", snap=False)
    add("神木", WLD + "tree_sacred.png", 48.0, 34.0, kind="tree", node="装饰树", flip_h=True, fade=True, snap=False)

    # ---------- 5. 清源神社摆设（以参道 x=38 为轴对称） ----------
    add("香资箱", WLD + "saisen_box.png", 38.0, 41.9, kind="prop", node="设施", snap=False)
    add("绘马架", WLD + "ema_rack.png", 32.0, 44.0, kind="prop", node="设施", snap=False)
    add("结签架", WLD + "omikuji_rack.png", 44.0, 44.0, kind="prop", node="设施", snap=False)
    for lx in (34.5, 41.5):
        add("拜殿前石灯笼", WLD + "prop_石灯笼.png", lx, 46.0, kind="prop", node="设施", snap=False)
    add("手水舍", WLD + "temizuya.png", 44.0, 50.0, kind="prop", node="设施", snap=False,
        parts=[["temizuya_water", [44, 86.0], [8.6, 1], 0.0]])
    add("护身符台", WLD + "omamori_stand.png", 17.5, 48.0, kind="prop", node="设施", snap=False)
    # 石垣（只画最下一行）＋石垣口一对石灯笼
    add("石垣西", WLD + "wall_stone.png", 12.0, 55.0, strip=True, length_px=23 * 64.0, start_px=0.0,
        kind="wall", layer="摆设", node="石垣", snap=False, shadow=False)
    add("石垣东", WLD + "wall_stone.png", 41.0, 55.0, strip=True, length_px=23 * 64.0, start_px=300.0,
        kind="wall", layer="摆设", node="石垣", snap=False, shadow=False)
    for lx in (33.5, 42.5):
        add("石垣口石灯笼", WLD + "prop_石灯笼.png", lx, 53.0, kind="prop", node="设施", snap=False)
        rows[52][int(lx)] = "p"
    # 二之鸟居（石垣口南）、一之鸟居（参道南头）
    add("二之鸟居", WLD + "prop_鸟居.png", 38.0, 58.0, kind="prop", node="另摆", snap=False)
    add("一之鸟居", WLD + "prop_鸟居.png", 38.0, 92.0, kind="prop", node="另摆", snap=False)
    # 狛犬一对（二之鸟居外，面对面）
    add("狛犬左", WLD + "komainu.png", 33.0, 60.0, kind="prop", node="设施", snap=False)
    add("狛犬右", WLD + "komainu.png", 43.0, 60.0, kind="prop", node="设施", snap=False, flip_h=True)
    for kx in (32, 43):
        rows[59][kx] = "p"
    # 参道两侧石灯笼：从二之鸟居下一直排到一之鸟居上，每 3 行一对、成对等距（第二轮：原来每 4 行一对只有 7 对）
    for y0 in range(60, 92):
        for lx in (34, 41):
            if rows[y0][lx] == "p":
                rows[y0][lx] = "g"
    for y0 in range(60, 86, 3):
        for lx in (34, 41):
            rows[y0][lx] = "p"
            add("参道石灯笼", WLD + "prop_石灯笼.png", lx + 0.5, y0 + 0.95, kind="prop", node="设施", snap=False)
    # 节日用地：外侧一排收起的摊位木架（平时靠边），四角路灯
    # 第三轮：广场外侧边一排 5 个紧挨着（大小按比例尺 festival_stand，缩放 0.23），避开东边两张长椅那两行
    for sx in (21.2, 58.6):
        for i in range(5):
            add("收起的摊位木架", SS + "produce_stand.png", sx, 73.5 + i * 1.55, kind="prop", node="设施", snap=False, flip_h=sx > 40, scale=0.23)
    # 节日用地外侧路灯：西边立在原来的设施格 (18, 66/76/85) 上，东边对称立在河岸草地
    for ly in (66, 76, 85):
        add("节日用地路灯", V2 + "iron_lamp.png", 18.5, ly + 1.0, kind="prop", node="设施", snap=False)
    # 东边贴河放不下，路灯立在广场里面的两个角上
    for ly in (66, 85):
        add("节日用地路灯", V2 + "iron_lamp.png", 58.5, ly + 1.0, kind="prop", node="设施", snap=False)
        rows[ly][58] = "p"
    # 长椅成对：东边原有两张；西边原有一张，再补一张对齐
    rows[80][15] = rows[80][16] = rows[80][17] = "p"
    for bx, by in ((16.5, 72.0), (16.5, 81.0), (57.5, 71.0), (57.5, 82.0)):
        add("长椅", V2 + "park_bench.png", bx, by, kind="prop", node="设施", snap=False, scale=0.266)
    # 广场外侧竖绿篱（第三轮：长件 9 格＋6 格两段，整条格子在摆件上自己涂挡路），两头放木花箱
    # 东边广场一直铺到河岸（x=61 好几行是浅水），绿篱立在广场最外一列 x=60 上
    for side, x0 in (("西", 19), ("东", 60)):
        assert all(rows[y][x0] in "gm" for y in range(68, 83)), (side, x0)
        add(f"广场{side}绿篱", SS + "hedge_v_l9.png", x0 + 0.5, 77.0, kind="prop", node="篱笆", snap=False, block=[0, -8, 1, 9])
        add(f"广场{side}绿篱", SS + "hedge_v_l6.png", x0 + 0.5, 83.0, kind="prop", node="篱笆", snap=False, block=[0, -5, 1, 6])
    for fx, fy in ((20.5, 66.0), (20.5, 86.0), (60.5, 66.0), (60.5, 86.0)):   # 广场四个削圆的角上
        if rows[int(fy) - 1][int(fx)] == "g":
            add("广场花箱", SS + "planter_box_wood.png", fx, fy, kind="prop", node="设施", snap=False)
            rows[int(fy) - 1][int(fx)] = "p"

    # ---------- 6. 惊蛰宫遗址：石地面＋四周断柱柱础、里面碎瓦倒梁、长草 ----------
    seen = set()
    comps = []
    for yy in range(H):
        for xx in range(W):
            if rows[yy][xx] == "E" and (xx, yy) not in seen:
                st = [(xx, yy)]
                seen.add((xx, yy))
                comp = []
                while st:
                    c = st.pop()
                    comp.append(c)
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        n = (c[0] + dx, c[1] + dy)
                        if 0 <= n[0] < W and 0 <= n[1] < H and n not in seen and rows[n[1]][n[0]] == "E":
                            seen.add(n)
                            st.append(n)
                comps.append(comp)
    for ci, comp in enumerate(comps):
        cs = set(comp)
        add(f"遗址地面_{ci}", WLD + "ruin_floor.png", 0, 0, fill=[list(c) for c in sorted(comp)],
            edge_dark=0.22, edge_px=1.5, lip=3.0, tint=[1.18, 1.22, 1.06], kind="flat", layer="贴地", node="遗址", snap=False, shadow=False)
        x0c, x1c = min(c[0] for c in comp), max(c[0] for c in comp)
        y0c, y1c = min(c[1] for c in comp), max(c[1] for c in comp)
        # 上下两边一圈矮石墙，断成几段，缺口露出地面
        for wy in (y0c + 1.0, y1c + 1.0):
            x = float(x0c)
            while x < x1c + 1:
                seg = min(rng.choice([2, 3, 4, 5]), x1c + 1 - x)
                if seg >= 1.5:
                    add("遗址矮墙", WLD + "wall_stone.png", x, wy, strip=True, length_px=seg * 64.0, start_px=float(rng.randrange(0, 600)),
                        kind="wall", layer="摆设", node="石垣", snap=False, shadow=False)
                x += seg + rng.choice([1, 1, 2])
        busy = set()

        flat_busy = set()

        def put(name, f, x, y, node, flat=False, **kw):
            c = (int(x), int(y) - 1)
            if flat:
                if c in flat_busy or c in busy:
                    return
                flat_busy.add(c)
            else:
                if any((c[0] + dx, c[1] + dy) in busy for dx in (-2, -1, 0, 1, 2) for dy in (-1, 0, 1)):
                    return
                busy.add(c)
            if flat:
                add(name, f, x, y, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False, **kw)
            else:
                add(name, f, x, y, kind="prop", node=node, snap=False, **kw)
        # 左右两边：断石柱、大石块错落
        for ex in (x0c, x1c):
            for ey in range(y0c + 3, y1c - 2, 2):
                if rng.random() < 0.3:
                    continue
                r_ = rng.random()
                if r_ < 0.4:
                    put("断石柱", WLD + "gate_post_stone.png", ex + 0.5, ey + 1.0, "设施")
                elif r_ < 0.7:
                    put("遗址石块", SS + "boulder_mid.png", ex + 0.5, ey + 1.0, "大石", flip_h=rng.random() < 0.5)
                else:
                    put("遗址柱", WLD + "prop_断柱.png", ex + 0.5, ey + 0.95, "断柱")
        edge = []
        edge = [c for c in comp if any((c[0] + dx, c[1] + dy) not in cs for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        # 碎瓦、倒梁离边上的柱子至少隔一格，彼此也隔开
        inner = [c for c in comp if all((c[0] + dx, c[1] + dy) in cs for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2))]
        # 里面：一排排立着的断石柱和空柱础（原来殿里的柱子位置），中间长草、蕨、灌木，散着碎石
        for c in comp:
            x, y = c
            if not (x0c + 2 <= x <= x1c - 2 and y0c + 3 <= y <= y1c - 2):
                continue
            if (x - x0c) % 4 == 2 and (y - y0c) % 4 == 3 and rng.random() < 0.6:
                f = rng.choice([WLD + "gate_post_stone.png", WLD + "prop_柱础.png", WLD + "prop_断柱.png"])
                put("殿柱残迹", f, x + 0.5, y + 1.0 if "gate_post" in f else y + 0.95, "断柱" if "prop_" in f else "设施")
        for c in comp:
            x, y = c
            if not (x0c + 1 <= x <= x1c - 1 and y0c + 2 <= y <= y1c - 1):
                continue
            r_ = rng.random()
            if r_ < 0.09 and not (y0c + 3 <= y <= y1c - 2):
                r_ = 0.5   # 离矮墙太近只放贴地的草和碎石
            if r_ < 0.05:
                put("遗址灌木", V2 + "shrub_small.png", x + 0.5, y + 1.0, "灌木")
            elif r_ < 0.09:
                put("遗址石块", WLD + "rock_grass.png", x + 0.5, y + 1.0, "大石", flip_h=rng.random() < 0.5)
            elif r_ < 0.34:
                put("遗址草丛", rng.choice([WLD + "grass_clump_1.png", WLD + "grass_clump_2.png", WLD + "fern_clump.png", SS + "tuft_grass_long.png"]),
                    x + 0.5, y + 0.9, None, flat=True, flip_h=rng.random() < 0.5)
            elif r_ < 0.42:
                put("碎石", rng.choice([WLD + "small_stone_1.png", WLD + "small_stone_2.png", SS + "tuft_moss_stone.png"]), x + 0.5, y + 0.9, None, flat=True)
        rng.shuffle(inner)
        picked = []
        for c in inner:
            if len(picked) >= max(1, len(inner) // 22):
                break
            if all(abs(c[0] - q[0]) >= 4 or abs(c[1] - q[1]) >= 2 for q in picked):
                picked.append(c)
        inner = picked + [c for c in inner if all(abs(c[0] - q[0]) >= 4 or abs(c[1] - q[1]) >= 2 for q in picked)]
        for c in picked:
            put("碎瓦", WLD + "prop_碎瓦.png", c[0] + 0.5, c[1] + 0.95, "碎瓦", flip_h=rng.random() < 0.5)
        if len(comp) >= 60 and inner:
            c = inner[-1]
            put("倒梁", WLD + "prop_倒梁.png", c[0] + 0.5, c[1] + 0.95, "倒梁", flip_h=rng.random() < 0.5)
    # ⑩石灯笼列：原来的设施格上摆断了的石灯笼
    for y0 in (36, 39):
        for x0 in range(99, 117, 3):
            if rows[y0][x0] == "p":
                add("断石灯笼", WLD + "ruin_石灯笼_3.png", x0 + 0.5, y0 + 0.95, kind="prop", node="设施", snap=False, flip_h=(x0 + y0) % 2 == 1)
    add("祭坛", WLD + "prop_祭坛.png", 95.5, 45.0, kind="prop", node="设施", snap=False)

    # ---------- 7. 桥（照旧图位置和缩放） ----------
    BR = WLD + "bridge_h.png"
    add("断桥西段", BR, 0, 0, span=1, pos=[-0.25, 36.333], node_scale=0.4539, length_px=916.5, cap=213, kind="flat", layer="桥码头", node="桥")
    add("断桥东段", BR, 0, 0, span=1, pos=[7.75, 36.333], node_scale=0.4539, length_px=775.5, cap=213, kind="flat", layer="桥码头", node="桥")
    add("侧院木桥", BR, 0, 0, span=1, pos=[60.75, 37.5], node_scale=0.68085, length_px=705.0, cap=213, kind="flat", layer="桥码头", node="桥")
    add("山脚木桥", BR, 0, 0, span=1, pos=[60.75, 91.0], node_scale=0.68085, length_px=705.0, cap=213, kind="flat", layer="桥码头", node="桥")
    VB = VC + "img_256x473_e14bd987.png"
    add("山门桥西", VB, 0, 0, span=1, pos=[104.0, 57.75], length_px=416.0, vertical=True, kind="flat", layer="桥码头", node="桥")
    add("山门桥东", VB, 0, 0, span=1, pos=[108.5, 57.75], length_px=352.0, vertical=True, kind="flat", layer="桥码头", node="桥")
    # 西边峡谷崖顶（岩顶按格铺）
    kcells = [[x, y] for y in range(H) for x in range(0, 12) if rows[y][x] == "k"]
    add("峡谷岩顶", WLD + "rock_top.png", 0, 0, fill=kcells, edge_dark=0.35, edge_px=2.0, lip=6.0,
        kind="flat", layer="贴地", node="岩", snap=False, shadow=False)

    # ---------- 8. 池塘、河边 ----------
    for i, (px, py) in enumerate([(56.5, 20.5), (59.0, 23.0), (55.0, 24.5), (60.5, 26.0)]):
        add(f"睡莲_{i}", SS + ("lily_pads_a.png"), px, py, kind="flat", layer="贴地", node="设施", snap=False, shadow=False)
    for i, (rx, ry) in enumerate([(51.5, 21.0), (51.5, 27.0), (64.5, 18.0), (60.5, 49.0), (66.5, 75.0)]):
        if rows[int(ry) - 1][int(rx)] == "g":
            add(f"水边芦苇_{i}", SS + "reed_clump.png", rx, ry, kind="prop", node="灌木", snap=False)

    # ---------- 9. 装饰树（圆冠小树，和能砍的银杏、榉、柿不同种）照效果图位置 ----------
    occupied = []  # (x0, y0, x1, y1) 已摆东西的脚底框

    def foot_free(x, y, w=1.0, bw=0.9, bh=1.2):
        cx, cy = int(x), int(y) - 1
        for xx in range(int(x - w / 2), int(x + w / 2 + 0.99)):
            if not (0 <= xx < W and 0 <= cy < H) or rows[cy][xx] != "g":
                return False
            if (xx, cy) in nook:
                return False
        if in_debris(cx, cy, 1) or near_point(x, y - 0.5, 0.8):
            return False
        if near_code(cx, cy, "sdtoBxmEPJn", 1):
            return False
        for o in occupied:
            if x - bw < o[2] + 0.3 and o[0] - 0.3 < x + bw and y - bh < o[3] + 0.3 and o[1] - 0.3 < y:
                return False
        return True

    def tree(x, y, tag="装饰树"):
        if not foot_free(x, y, 1.0, 2.3, 5.0):
            return False
        if any(abs(int(k_.split(",")[0]) + 0.5 - x) < 6.5 and abs(int(k_.split(",")[1]) + 1 - y) < 5 for k_ in wood):
            return False   # 能砍的树单独几棵，不和装饰树混
        for o in tree_block:
            if x - 2.3 < o[2] and o[0] < x + 2.3 and y - 5.0 < o[3] and o[1] < y:
                return False
        f = SS + ("tree_round_a.png" if rng.random() < 0.5 else "tree_round_b.png")
        add(tag, f, x, float(round(y)), kind="tree", node="装饰树", flip_h=rng.random() < 0.5, fade=True, sway=2.0)
        occupied.append((x - 2.3, y - 5.0, x + 2.3, y))
        return True

    def shrub(x, y, f=None):
        f = f or rng.choice([VC + "shrub_hydrangea_h143.png", VC + "shrub_azalea_h132.png", V2 + "shrub_small.png"])
        sw_, sh_ = OV2.size_cells(f)
        if not foot_free(x, y, 1.0, sw_ / 2, sh_):
            return False
        add("灌木花丛", f, x, float(round(y)), kind="prop", node="灌木")
        occupied.append((x - sw_ / 2, y - sh_, x + sw_ / 2, y))
        return True

    def flower(x, y):
        cx, cy = int(x), int(y) - 1
        if 0 <= cx < W and 0 <= cy < H and rows[cy][cx] == "g" and not near_point(x, y - 0.5, 0.3):
            add("白花", V2 + "flower_white.png", x, y, kind="flat", layer="贴地", node="贴地", snap=False, shadow=False)

    for o in items:
        if o.get("kind") in ("house", "prop", "wild_tree", "tree") and "fill" not in o and "span" not in o:
            # 按图的实际大小占地（灌木、树冠不压上去）
            sw, sh = OV2.size_cells(o["file"])
            k_ = float(o.get("scale", 0.25)) / 0.25
            occupied.append((o["x"] - sw * k_ / 2, o["y"] - sh * k_, o["x"] + sw * k_ / 2, o["y"]))
    occupied += [(12, 53.4, 35, 55), (41, 53.4, 64, 55)]   # 石垣
    tree_block = []
    for o in items:
        if o.get("strip"):
            occupied.append((o["x"], o["y"] - 1.5, o["x"] + o["length_px"] / 64.0, o["y"]))
        elif o.get("kind") == "forest":
            sw, sh = OV2.size_cells(o["file"])
            tree_block.append((o["x"] - sw * 0.4, o["y"] - sh, o["x"] + sw * 0.4, o["y"]))

    def tree_row(x, y, n=3):
        """2～3 棵一排成组：先试整排，至少放得下 2 棵才种。"""
        n_ok = 0
        for i in range(n):
            if foot_free(x + i * 5.0, y, 1.0, 2.3, 5.0) and not any(
                    x + i * 5.0 - 2.3 < o[2] and o[0] < x + i * 5.0 + 2.3 and y - 5 < o[3] and o[1] < y for o in tree_block):
                n_ok += 1
            else:
                break
        if n_ok < 2:
            return False
        got = sum(1 for i in range(n_ok) if tree(x + i * 5.0, y))
        return got >= 1

    effect_trees = [(16.5, 14), (22.5, 14), (28.5, 15), (45.5, 16), (11.5, 24), (13.5, 34), (16.5, 36),
                    (57.5, 38), (59.5, 48)]
    # 第二轮：神社院子补树团（池塘西岸、本殿两侧、院子北沿），本殿拜殿之间石板路两边一对矮灌木
    effect_trees += [(49.5, 21), (45.5, 23), (26.5, 21), (33.5, 21), (42.5, 20), (53.5, 33), (55.5, 50)]
    for sx_ in (34.5, 41.5):
        shrub(sx_, 31.0, V2 + "shrub_small.png")
    for tx, ty in effect_trees:
        tree(tx, ty)
    # 第二轮：神社院子（石垣以北、池塘以西）按 3 格网格逐点试，过得了检查的成团种（树挨着配灌木）
    for ty in range(16, 52, 3):
        for tx in range(12, 58, 3):
            jx, jy = tx + 0.5 + rng.choice([-1, 0, 1]), ty + rng.choice([0, 1])
            if tree(jx, jy):
                shrub(jx + 2.3, jy + 0.0) or shrub(jx - 2.3, jy + 1.0)

    # 北边林缘一排绣球、杜鹃（三丛一组，组间留空）
    k = 0
    for x in range(12, 140, 2):
        col = [yy for yy in range(1, 30) if not base_f[yy, x] and base_f[yy - 1, x]]
        if not col:
            continue
        yy = col[0]
        k += 1
        if k % 5 in (3, 4):
            continue
        shrub(x + 0.5, yy + 1.0, VC + ("shrub_hydrangea_h143.png" if k % 2 else "shrub_azalea_h132.png"))
    # 中间大林子南沿、西沿成组花丛
    for x in range(70, 104, 3):
        col = [yy for yy in range(46, 95) if base_f[yy, x] and not base_f[yy + 1, x]]
        if col:
            shrub(x + 0.5, col[-1] + 2.0, VC + "shrub_hydrangea_h143.png")

    # ---------- 10. 空草地补成组的树团、灌木花丛（一屏 1080p 不留超过约 6×6 的空草地） ----------
    def open_cell(xx, yy):
        if rows[yy][xx] != "g" or in_debris(xx, yy):
            return False
        for o in occupied:
            if o[0] - 0.5 <= xx + 0.5 <= o[2] + 0.5 and o[1] - 3 <= yy + 0.5 <= o[3] + 0.5:
                return False
        return True

    for it_ in range(400):
        opn = np.array([[open_cell(xx, yy) for xx in range(W)] for yy in range(H)])
        # 7×7 全空的方块
        s = opn.astype(int).cumsum(0).cumsum(1)
        best = None
        N = 6
        for yy in range(N, H):
            for xx in range(N, W):
                tot = s[yy, xx] - s[yy - N, xx] - s[yy, xx - N] + s[yy - N, xx - N]
                if tot == N * N:
                    best = (xx - N // 2, yy - N // 2)
                    break
            if best:
                break
        if not best:
            break
        cx0, cy0 = best
        kind = it_ % 3
        ok = False
        # 方块里从中心往外找一处放得下的（绕开点位、路）
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (2, 1), (-2, -1), (1, 2), (-1, -2), (2, -2), (-2, 2)):
            bx, by = cx0 + dx, cy0 + dy
            if kind == 0:
                ok = tree_row(bx + 0.5, by + 1.0)
                if ok:
                    shrub(bx - 2.0, by + 2.0)
            else:
                ok = shrub(bx + 0.5, by + 1.0)
                if ok:
                    shrub(bx + 2.0, by + 1.0) or shrub(bx - 1.0, by + 2.0)
                    flower(bx - 0.6, by + 1.3)
                    flower(bx + 1.2, by + 1.8)
            if ok:
                break
        if not ok:
            # 整块放不下（点位太密），标掉中心一格，换下一个
            occupied.append((cx0 - 1, cy0 - 1, cx0 + 1, cy0 + 1))
    print("空地补摆完，循环", it_)

    # 立在石板广场里的设施格（长椅、路灯）底下照铺石板，不冒出一小块草地
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if rows[y][x] == "p" and sum(rows[y + dy][x + dx] in "msu" for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 2                     and sum(rows[y + dy][x + dx] == "g" for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) == 0:
                rows[y][x] = "u"

    # ---------- 11. 导出 ----------
    snapped_items = [OV2.snapped(it, it["file"], BY_ART) if "fill" not in it and "span" not in it else it for it in items]
    art = [OV2.make_art_entry(it, it["file"], BY_ART) for it in snapped_items]
    g.wood = wood
    roofs = []
    bare = []
    for nm, hx, hy in houses:
        cx, cy = int(hx), int(hy) - 1
        xs = [x for x in range(W) if rows[cy][x] in "PJ" and abs(x - cx) < 9]
        top = cy
        while top > 0 and rows[top - 1][cx] in "PJ":
            top -= 1
        roofs.append((min(xs), top, max(xs) - min(xs) + 1, cy - top + 1))
        bare += OV2.house_bare_cells(g, WLD + f"house_{nm}.png", hx, hy, *roofs[-1])
    OV2.export_v2(
        g, GL, base["start"], art,
        heights=[],
        roof_open=OV2.compute_roof_open(g, roofs, bare),
        ground={
            "grass_tex": V2 + "tex_grass.png",
            "dirt_tex": V2 + "tex_dirt.png",
            "stone_tex": V2 + "tex_plaza.png",
            "tex_world": 256.0,
            "tex_aspect": 1.5,
            "tex_mirror": True,
            "overlay": True,
        },
        version="v2_20261124",
        default_area="field",
    )
    # 大障碍原样带回布局
    d = json.loads(LAYOUT.read_text(encoding="utf-8"))
    d["big_obstacles_note"] = base.get("big_obstacles_note", "")
    d["big_obstacles"] = big
    LAYOUT.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
