"""野外图的能砍树和补杂物区（2026-11-13，地图与世界会话；用户 11-13 确认、主管派，照星露谷：每张户外图固定区域摆固定的能砍树，
划出每天补草补石头的区域；“要设计得好一点，不要太突兀，海边别放一堆松树”）。

grid_layout.Grid.export 对 WILD_MAPS 里的图在导出前调 plan(g, start)，改格子、写 g.wood（每片树种）和 g.refill（补杂物区）：
1. 成片的能砍林子（连着 10 格以上）拆成 2×2 的小树丛、中间留一格走道，林子里头的树也够得着；一片林子一种树（拆开的小丛同一种）。
   海边的图不留成片的松林，林子整片拆掉改成零星几对。
2. 空地上另补几小片、几排树：离路 2～5 格、离林子边（装饰林、灌木、岩石、崖、房子）至少空一格（“能砍的树不贴着林子边摆”），
   离点位、出入口、门、捕虫采集点和翻石点（runtime/clear_farm_map.gd 的表）至少 3 格；片和片之间至少空 4 格。
3. 树种按地方（MAP_SPECIES，照 docs/gameplay/物品重新设计.md 的“野外长在哪”，樱、柳、樟 2026-11-12 换成柿树、桤木、白桦）：
   离河、池塘两格内的是桤木（海水不算）；别的在这张图的表里按位置挑。装饰树不动、和能砍的不同种（已有规矩）。
4. 补杂物区：能走的草地、沙滩上找几块空地（4×3 以上、离点位和出入口远），kind 是 grass（补杂草、树枝、小石头）、
   beach（海边：漂流木、贝壳、小石头，不补杂草）、cave（洞里：小石头）、gravel（云隐温泉的火山砂砾地：小石头）。每天补什么、补多少归野外会话（clear_world.refill_zones 读）。
已有布局里写死的 g.wood（御岳参道柿树林、拜殿银杏林、千年杉林三片）照用，海边的除外。
"""
import re
from pathlib import Path

WILD_MAPS = {"cicada_forest", "mirror_lake", "reed_boardwalk", "bamboo_grove", "aoba_gorge", "kyokyoku_trail", "cedar_forest", "star_crater",
             "jizo_path", "hinata_slope", "tadokoro_ranch", "misake", "bus_stop", "cloud_onsen", "sea_slope", "shiomi_harbor", "shionone_beach",
             "underground_stream"}
COAST = {"sea_slope", "shiomi_harbor", "shionone_beach"}
CAVE = {"underground_stream"}
MAP_SPECIES = {
    "cicada_forest": ["oak", "oak", "chestnut", "zelkova"], "mirror_lake": ["zelkova", "maple", "oak"], "reed_boardwalk": ["zelkova", "chestnut"],
    "bamboo_grove": ["maple"], "aoba_gorge": ["maple", "maple", "cedar", "birch"], "kyokyoku_trail": ["cedar", "pine", "birch"],
    "cedar_forest": ["cedar", "cedar", "pine"], "star_crater": ["cedar", "pine", "birch"], "jizo_path": ["pine", "cedar", "chestnut"],
    "hinata_slope": ["chestnut", "persimmon"], "tadokoro_ranch": ["chestnut", "persimmon", "zelkova"], "misake": ["ginkgo", "zelkova", "persimmon"],
    "bus_stop": ["persimmon", "ginkgo"], "cloud_onsen": ["maple", "birch"], "sea_slope": ["pine", "persimmon"], "shiomi_harbor": ["pine"],
    "shionone_beach": ["pine"]}
GROUND = set("gy")          # 能长树、能补杂物的软地面
PATH = set("dstmo")         # 路、石阶、节日用地、门前
FRESH = set("wh")           # 河、池塘（海 W 不算）
SHAPES = [[(0, 0), (1, 0)], [(0, 0), (1, 0), (2, 0)], [(0, 0), (1, 0), (2, 0), (3, 0)], [(0, 0), (1, 0), (0, 1), (1, 1)],
          [(0, 0), (1, 0), (2, 0), (1, 1)], [(0, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1)]]
COAST_SHAPES = [[(0, 0)], [(0, 0), (1, 0)], [(0, 0), (1, 1)]]


def _h(*a):
    v = 2166136261
    for c in "|".join(str(x) for x in a).encode("utf-8"):
        v = ((v ^ c) * 16777619) & 0xFFFFFFFF
    return v


def _map_points(map_id):
    """runtime/clear_farm_map.gd 里落在这张图上的捕虫、采集、翻石、草丛点（格坐标）。"""
    root = Path(__file__).resolve().parents[3]
    text = (root / "runtime" / "clear_farm_map.gd").read_text(encoding="utf-8")
    out = [(int(x) // 16, int(y) // 16) for m, x, y in re.findall(r'\["(\w+)", (\d+), (\d+)\]', text) if m == map_id]
    # 村民数据里的节日站位 [图, x, y, 朝向] 和村民地点 {area, at}（世界坐标）也避开，免得树压在站位上
    vtext = (root / "config" / "villagers.json").read_text(encoding="utf-8")
    out += [(int(float(x)) // 16, int(float(y)) // 16) for m, x, y in re.findall(r'\[\s*"(\w+)",\s*([\d.]+),\s*([\d.]+)', vtext) if m == map_id]
    out += [(int(float(x)) // 16, int(float(y)) // 16) for m, x, y in re.findall(r'"area":\s*"(\w+)",\s*"at":\s*\[\s*([\d.]+),\s*([\d.]+)', vtext) if m == map_id]
    return out


def _comps(g, code):
    seen, out = set(), []
    for y in range(g.h):
        for x in range(g.w):
            if g.g[y][x] != code or (x, y) in seen:
                continue
            st, cells = [(x, y)], []
            seen.add((x, y))
            while st:
                cx, cy = st.pop()
                cells.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < g.w and 0 <= ny < g.h and (nx, ny) not in seen and g.g[ny][nx] == code:
                        seen.add((nx, ny))
                        st.append((nx, ny))
            out.append(cells)
    return out


def _near(g, x, y, codes, r):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            nx, ny = x + dx, y + dy
            if 0 <= nx < g.w and 0 <= ny < g.h and g.g[ny][nx] in codes:
                return True
    return False


def plan(g, start):
    if g.id not in WILD_MAPS:
        return
    from grid_layout import CATS
    walk = {k for k, v in CATS.items() if v[3]} | {"h"}
    fixed = dict(getattr(g, "wood", None) or {})
    coast = g.id in COAST
    if coast:
        fixed = {}
    keep_pts = set(_map_points(g.id))
    for p in g.spots.values():
        keep_pts.add((int(p[0]), int(p[1])))
    for e in g.exits:
        keep_pts.add((int(e["arrive"][0]), int(e["arrive"][1])))
        keep_pts.add(tuple(e["at"]))
    for d in g.doors:
        keep_pts.add((d["at"][0], d["at"][1] + 1))
    before = [row[:] for row in g.g]
    # 1. 成片的林子拆成 2×2 小树丛（写死树种的照写死的）；海边整片拆掉
    forced = {}
    for cells in _comps(g, "c"):
        x0, y0 = min(c[0] for c in cells), min(c[1] for c in cells)
        species = fixed.get("%d,%d" % (x0, y0))
        if coast:  # 海边原有的林子、零散单棵都清掉，下面只零星点几处
            for x, y in cells:
                g.g[y][x] = "g"
            continue
        if len(cells) < 10:
            if species:
                for c in cells:
                    forced[c] = species
            continue
        if not species:
            lst = MAP_SPECIES.get(g.id, ["zelkova"])
            species = lst[_h(g.id, "林", x0, y0) % len(lst)]
        for x, y in cells:
            # 每三行一带，带和带之间小丛错开一格（像砌砖），不排成整齐的竖行；少数小丛按位置空掉，林子里有几块小空地
            band = (y - y0) // 3
            col = (x - x0 + band * 2) // 3
            if (x - x0 + band * 2) % 3 == 2 or (y - y0) % 3 == 2 or _h(g.id, "空", band, col) % 7 == 0:
                g.g[y][x] = "g"
            else:
                forced[(x, y)] = species
    # 拆开后走不到的走道格还原成树（被装饰林、水围住的）
    reach = _reach(g, start, walk)
    for y in range(g.h):
        for x in range(g.w):
            if before[y][x] == "c" and g.g[y][x] == "g" and (x, y) not in reach and not coast:
                g.g[y][x] = "c"
    # 2. 空地上补几小片、几排
    open_cells = sum(1 for y in range(g.h) for x in range(g.w) if g.g[y][x] in GROUND)
    target = max(3, min(6 if coast else 12, open_cells // (260 if coast else 170)))
    placed = []

    def ok(x, y):
        if not (2 <= x < g.w - 2 and 2 <= y < g.h - 2) or g.g[y][x] not in GROUND or (x, y) not in reach:
            return False
        if coast and _near(g, x, y, set("aW"), 1):
            return False
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if g.g[y + dy][x + dx] not in GROUND and g.g[y + dy][x + dx] != "c":
                    return False
        if any(abs(px - x) <= 3 and abs(py - y) <= 3 for px, py in keep_pts):
            return False
        if any(abs(px - x) < 4 and abs(py - y) < 4 for px, py in placed):
            return False
        return True

    seeds = []
    for y in range(2, g.h - 2):
        for x in range(2, g.w - 2):
            if g.g[y][x] in GROUND and _near(g, x, y, PATH, 5) and not _near(g, x, y, PATH, 1):
                seeds.append((_h(g.id, "种", x, y), x, y))
    seeds.sort()
    n = 0
    shapes = COAST_SHAPES if coast else SHAPES
    for _, x, y in seeds:
        if n >= target:
            break
        shape = shapes[_h(g.id, "形", x, y) % len(shapes)]
        cells = [(x + dx, y + dy) for dx, dy in shape]
        if not all(ok(cx, cy) for cx, cy in cells):
            continue
        for cx, cy in cells:
            g.g[cy][cx] = "c"
        placed += cells
        n += 1
    # 3. 每片树种：写死的照写；离河、池塘两格内是桤木；别的按位置在表里挑
    g.wood = {}
    for cells in _comps(g, "c"):
        x0, y0 = min(c[0] for c in cells), min(c[1] for c in cells)
        species = next((forced[c] for c in cells if c in forced), None)
        if not species:
            if any(_near(g, x, y, FRESH, 2) for x, y in cells):
                species = "alder"
            else:
                lst = MAP_SPECIES.get(g.id, ["zelkova"])
                species = lst[_h(g.id, "片", x0, y0) % len(lst)]
        g.wood["%d,%d" % (x0, y0)] = species
    # 4. 补杂物区
    g.refill = _refill(g, keep_pts, reach)


def _reach(g, start, walk):
    sx, sy = int(start[0]), int(start[1])
    seen, todo = {(sx, sy)}, [(sx, sy)]
    while todo:
        x, y = todo.pop()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < g.w and 0 <= ny < g.h and (nx, ny) not in seen and g.g[ny][nx] in walk:
                seen.add((nx, ny))
                todo.append((nx, ny))
    return seen


def _refill(g, keep_pts, reach):
    kinds = {"land": GROUND, "beach": set("a")}
    if g.id in CAVE:
        kinds = {"cave": set("d")}  # 洞里的地面是土路格
    if g.id == "cloud_onsen":
        kinds = {"gravel": set("G")}  # 温泉几乎全是火山砂砾地：只补小石头
    out = []
    taken = set()
    # 场景里摆了美术后另补的挡路（灌木、石头、树干）在 walk_grids.json（上一次生成的），也避开
    import json
    wg = Path(__file__).resolve().parent / "walk_grids.json"
    walk = json.loads(wg.read_text(encoding="utf-8")).get("maps", {}).get(g.id) if wg.exists() else None
    if walk is not None and (len(walk) != g.h or len(walk[0]) != g.w):
        walk = None
    for kind, codes in kinds.items():
        good = [[g.g[y][x] in codes and (x, y) in reach and (walk is None or walk[y][x] == ".")
                 and not any(abs(px - x) <= 2 and abs(py - y) <= 2 for px, py in keep_pts)
                 for x in range(g.w)] for y in range(g.h)]
        cands = []
        for h in (5, 4, 3):
            for w in (8, 6, 5, 4):
                for y in range(1, g.h - h):
                    for x in range(1, g.w - w):
                        if all(good[yy][xx] for yy in range(y, y + h) for xx in range(x, x + w)):
                            cands.append((-(w * h), _h(g.id, kind, x, y), x, y, w, h))
        cands.sort()
        n = 0
        for _, _, x, y, w, h in cands:
            if n >= (4 if kind != "land" else 8):
                break
            box = {(xx, yy) for yy in range(y - 2, y + h + 2) for xx in range(x - 2, x + w + 2)}
            if box & taken:
                continue
            taken |= {(xx, yy) for yy in range(y, y + h) for xx in range(x, x + w)} | box
            out.append({"kind": kind, "rect": [x, y, w, h]})
            n += 1
    return out
