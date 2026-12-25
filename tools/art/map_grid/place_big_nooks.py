"""固定大障碍的小角落（2026-11-17 主管：障碍要真正挡住东西；同日又说方方正正的框太假，要借地形、轮廓错落）。
找法：在野外布局里找天然的凹处——一小块草地（8～14 格）四周大多已经被林子、崖、水、岩石挡住，只剩少数缺口；
障碍堵在朝南的开口上，其余缺口补上不规则的密灌木、岩块、倒木（画的时候各带一点随机偏移，不排成一条线），
宝箱放在最里面、靠着林子的那一格（半藏在后面）。写进布局 JSON 的 big_obstacles（walls、chest），runtime/clear_world.gd 读。
用法：python tools/art/map_grid/place_big_nooks.py   （改 PLAN 后重跑；会覆盖这几张图原有的 big_obstacles）
"""
import json, math, random

LAYOUT = "tools/art/map_grid/layouts/%s.json"
## 成图里每格能不能走（tools/qa/big_obstacles/dump_walk.gd 导出；布局格子的林子边和成图有出入，按成图算）。地图改过要重导。
REAL = json.load(open("tools/art/map_grid/nook_walk.json", encoding="utf-8"))
with open("config/outdoor_scale.json", encoding="utf-8") as source:
    ruler = json.load(source)
SIZE = {kind: round(ruler[model + "_tiles"][0]) for kind, model in ruler["obstacle_models"].items()}
NATURAL = set("fkwhbcTR")  # 天然挡路的地形：林子、崖、水、浅水、灌木岩石、树、大岩
POCKET = (8, 14)  # 角落里面几格
MAX_WALLS = 9  # 最多补几格墙（越少越像天然的）
## 布局格子和成图有出入的地方：千年杉林东边 100 列往后成图里是林子（布局里还画成草地），不往那边放。
MAX_X = {"cedar_forest": 98}
# 每处：图、障碍、宝箱里的东西 [物品, 最少, 最多]（暂定），找位置时靠近哪（可空）
PLAN = [
    ("cicada_forest", "boulder", [["copper_ore", 5, 8], ["quartz", 1, 2]], None),
    ("cedar_forest", "ancient_root", [["thunder_wood", 8, 12], ["gold_ore", 3, 4]], (86, 72)),
    ("aoba_gorge", "obsidian_boulder", [["gold_ore", 5, 8], ["relic_08_3", 1, 1]], None),
    ("misake", "thunder_log", [["lightning_wood", 3, 5], ["relic_08_3", 2, 2]], None),
    ("star_crater", "meteorite", [["ore_02_1", 5, 8], ["diamond", 1, 1]], None),
]
N8 = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]


def load(area):
    d = json.load(open(LAYOUT % area, encoding="utf-8"))
    rows, codes = d["rows"], d["codes"]
    H, W = len(rows), len(rows[0])
    inside = lambda x, y: 0 <= y < H and 0 <= x < W
    real = REAL[area]
    walk = lambda x, y: inside(x, y) and real[y][x] != "0"  # 2 是被树冠盖住但能走，照样算缺口
    grass = lambda x, y: inside(x, y) and real[y][x] == "1" and rows[y][x] in ("g", "y")  # 角落、开口、墙要摆在看得见的草地上
    return d, rows, codes, H, W, walk, grass


def try_mouth(x, y, w, env):
    """开口在 (x..x+w-1, y)：往北长出一块草地当角落，看要补几格墙。返回 None 或方案。"""
    d, rows, codes, H, W, walk, grass = env
    foot = [(x + i, y) for i in range(w)]
    if not all(grass(*c) for c in foot): return None
    if not all(walk(x + i, y + 1) and walk(x + i, y + 2) for i in range(w)): return None
    seeds = [(x + i, y - 1) for i in range(w)]
    if not all(grass(*c) for c in seeds): return None
    pocket = set(seeds)
    shelter = lambda c: sum(1 for dx, dy in N8 if not walk(c[0] + dx, c[1] + dy))
    # 往北、往两边长，优先长进周围挡得多的格（凹处深处）
    while len(pocket) < POCKET[1]:
        edge = {(cx + dx, cy + dy) for cx, cy in pocket for dx, dy in ((1, 0), (-1, 0), (0, -1))}
        edge = [c for c in edge if c not in pocket and grass(*c) and c[1] < y and abs(c[0] - (x + w / 2)) <= w / 2 + 3 and y - c[1] <= 5]
        if not edge: break
        best = max(edge, key=lambda c: (shelter(c), -abs(c[0] - (x + w / 2))))
        if shelter(best) < 2 and len(pocket) >= POCKET[0]: break
        pocket.add(best)
    if len(pocket) < POCKET[0]: return None
    # 缺口：角落四周（含斜角）能走、又不是开口和角落本身的格，要补墙；开口两侧也要挡
    ring = {(cx + dx, cy + dy) for cx, cy in pocket for dx, dy in N8} - pocket - set(foot)
    gaps = sorted(c for c in ring if walk(*c))
    for c in [(x - 1, y), (x + w, y)]:
        if walk(*c) and c not in gaps: gaps.append(c)
    if len(gaps) > MAX_WALLS or any(not grass(*c) for c in gaps): return None
    blocked = sum(1 for c in ring if not walk(*c))
    if blocked < len(ring) * 0.55: return None
    # 天然的边要是林子、崖、水这些，不贴房子
    # （成图里挡路、布局里是草地的，是林子边的树、灌木这些摆设，也算天然）
    if any(0 <= c[1] < H and 0 <= c[0] < W and not walk(*c) and rows[c[1]][c[0]] not in NATURAL and not codes.get(rows[c[1]][c[0]], {}).get("walk", False) for c in ring): return None
    deepest = max(pocket, key=lambda c: (y - c[1], shelter(c)))
    # 开箱时站的格：宝箱上下左右挨着的角落格里离开口最近的
    stand = min([c for c in pocket if abs(c[0] - deepest[0]) + abs(c[1] - deepest[1]) == 1], key=lambda c: -c[1], default=None)
    if stand is None: return None
    return {"pocket": pocket - {deepest}, "gaps": gaps, "chest": deepest, "stand": stand, "blocked": blocked, "ring": len(ring)}


def place(area, kind, near):
    env = load(area)
    d, rows, codes, H, W, walk, grass = env
    w = SIZE[kind]
    spots = [s[1] for s in (d["spots"] if isinstance(d["spots"], list) else d["spots"].items())]
    ents = [e["arrive"] for e in d["exits"]] + [d.get("start", [0, 0])]
    best = None
    for y in range(8, H - 3):
        for x in range(3, W - w - 3):
            if MAX_X.get(area) and x + w + 2 > MAX_X[area]: continue
            if any(math.dist((x, y), s) < 6 for s in spots): continue
            plan = try_mouth(x, y, w, env)
            if plan is None: continue
            far = min(math.dist((x, y), e) for e in ents)
            score = -len(plan["gaps"]) * 4 + plan["blocked"] + far * 0.15 - (math.dist((x, y), near) * 0.4 if near else 0)
            if best is None or score > best[0]: best = (score, x, y, plan)
    return env, best


def walls_art(area, gaps):
    """不规则的围挡：多数密灌木，夹几块岩块；横着挨着的两格偶尔放一根倒木；各带一点偏移。"""
    rng = random.Random(area)
    out, used = [], set()
    for c in sorted(gaps, key=lambda c: (c[1], c[0])):
        if c in used: continue
        right = (c[0] + 1, c[1])
        if right in gaps and right not in used and rng.random() < 0.3:
            out += [[c[0], c[1], "log", 8, rng.randint(-2, 2)], [right[0], right[1], "", 0, 0]]  # 倒木占两格，第二格不另画
            used |= {c, right}
            continue
        out.append([c[0], c[1], "hedge" if rng.random() < 0.65 else "wall_rock", rng.randint(-4, 4), rng.randint(-3, 3)])
        used.add(c)
    return out


for area, kind, items, near in PLAN:
    env, best = place(area, kind, near)
    if best is None: raise SystemExit("找不到天然的角落：%s" % area)
    _, x, y, plan = best
    w = SIZE[kind]
    entry = {"n": 1, "kind": kind, "cell": [x, y], "walls": walls_art(area, plan["gaps"]),
             "chest": {"cell": list(plan["chest"]), "stand": list(plan["stand"]), "items": items}}
    raw = open(LAYOUT % area, encoding="utf-8").read()
    new = raw[:raw.index('"big_obstacles": [')] + '"big_obstacles": [\n  ' + json.dumps(entry, ensure_ascii=False) + '\n ]\n}\n'
    json.loads(new)
    open(LAYOUT % area, "w", encoding="utf-8", newline="").write(new)
    rows = env[1]
    print(area, kind, "cell", x, y, "角落", len(plan["pocket"]), "补墙", len(plan["gaps"]), "天然挡", plan["blocked"], "/", plan["ring"])
    for yy in range(y - 7, y + 3):
        line = ""
        for xx in range(x - 6, x + w + 7):
            c = (rows[yy][xx] if REAL[area][yy][xx] == "1" else ("~" if REAL[area][yy][xx] == "2" else "@")) if 0 <= yy < len(rows) and 0 <= xx < len(rows[0]) else " "
            if (xx, yy) in plan["gaps"]: c = "#"
            elif x <= xx < x + w and yy == y: c = "X"
            elif (xx, yy) == plan["chest"]: c = "$"
            elif (xx, yy) in plan["pocket"]: c = "."
            line += c
        print("   ", line)
