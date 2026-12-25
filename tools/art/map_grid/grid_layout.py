# 地图格子布局的通用工具（2026-11-06）：每张图写一份布局脚本，用这里的画法按格子定每一格是什么，
# 再出两样东西：每格属性图（PNG，给人看）和格子数据（JSON，build_graybox.gd 读它搭灰盒场景）。
# 只有农场能锄地种植（用户 2026-11-06 定），别的图 farm=False。
import json
import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
FONT = "Microsoft YaHei, sans-serif"
T = 10

# 格子种类：名字、颜色、地面（地图格式的地面编号）、能走、能放东西、能钓鱼、区域、说明
# walk: True 能走 / False 挡路；place: 能放东西（只看草地这类软地面；路、广场留空不让放）
CATS = {
    "g": ("草地", "#b9dc8c", "grass", True, True, False, "", ""),
    "y": ("捕虫草地（高草）", "#86bd5c", "lush", True, False, False, "meadow", "高草割了会再长；草里刷可调查的草丛"),
    "d": ("土路", "#dcbb7a", "dirt", True, False, False, "", ""),
    "s": ("石板路、广场", "#cdc6b8", "stone", True, False, False, "", ""),
    "t": ("石阶", "#a9a296", "stone", True, False, False, "", "上下坎的地方"),
    "a": ("沙滩", "#ecdcae", "dirt", True, True, False, "coast", ""),
    "n": ("别人家的菜园、花圃、稻田", "#cfe6a0", "soil", True, False, False, "", "玩家不能种"),
    "m": ("节日、早市用地", "#efe0b0", "stone", True, False, False, "", "平时空着"),
    "o": ("门前格、出口格", "#f3e4bd", "grass", True, False, False, "", "保证进得了门、出得了图"),
    "h": ("浅水", "#a9d3ef", "pond", False, False, True, "waterside", "岸边一圈，不能走（用户 2026-11-09 改），站在岸上对着它能钓"),
    "w": ("深水（河、池塘）", "#5d9fd6", "river", False, False, True, "waterside", ""),
    "W": ("海", "#7fb6e0", "sea", False, False, True, "coast", ""),
    "B": ("桥", "#a8763e", "river", True, False, True, "waterside", "站在桥上能钓"),
    "f": ("林子（装饰，砍不动）", "#4f7a46", "grass", False, False, False, "forest", "地图边上一圈"),
    "c": ("能砍的树", "#6f9e4f", "grass", False, False, False, "forest", "砍了慢慢长回来；树是摆的东西"),
    "b": ("灌木、石头", "#7f9a52", "grass", False, False, False, "forest", "装饰，砍不动"),
    "R": ("礁石、岩石", "#9a978c", "grass", False, False, False, "", ""),
    "k": ("坎、石垣、山崖", "#8a6a4a", "grass", False, False, False, "", ""),
    "S": ("店铺", "#d08a3c", "grass", False, False, False, "town", "前店后住"),
    "J": ("住家", "#6a8ab0", "grass", False, False, False, "town", ""),
    "P": ("公共建筑", "#c0504d", "grass", False, False, False, "town", ""),
    "K": ("工坊、棚子", "#8a62a0", "grass", False, False, False, "town", ""),
    "E": ("空屋（预留）", "#b9b9b9", "grass", False, False, False, "town", ""),
    "x": ("门", "#2b1d12", "grass", False, False, False, "town", "走过去进屋"),
    "p": ("设施、装饰（告示板、水井、长椅……）", "#7a5a3a", "grass", False, False, False, "", ""),
    # 立在石板路、广场上的设施（2026-11-16 委托告示板挪到广场）：同上一种，只是底下照铺石板，不在石板中间冒出一小块草地
    "u": ("设施、装饰（告示板、水井、长椅……）", "#7a5a3a", "stone", False, False, False, "", "立在石板上的设施"),
    "T": ("装饰树", "#2f5a36", "grass", False, False, False, "", "砍不动"),
    "v": ("隐藏地点、隐藏小路", "#f1e7bd", "grass", True, False, False, "", "外面看着不显眼"),
    "r": ("芦苇", "#c9c27a", "lush", True, False, False, "waterside", "能走，不能放东西"),
    "O": ("温泉池", "#a8dcd9", "pond", False, False, False, "", "不能钓鱼；泡温泉的玩法以后定"),
    # 云隐温泉（2026-11-12 重做）：地面都记“泥地”（火山砂砾），泉池、沉积、钙华由 tools/art/onsen_v2/onsen_ground.gd 另画；只看不泡的都挡路
    # 四种源泉池（2026-11-15 主管定）：地面记“温泉”（地图格式的温泉水，通用地面层按泥路铺底），登记成水面，站在岸上对着能钓温泉鱼
    # （runtime/clear_world.gd 的 FISHING_POOLS 把这张图的水都算温泉）；池子照旧挡路、不能泡，样子仍由 onsen_ground.gd 盖在上面画。
    "G": ("火山砂砾地", "#bdb09c", "dirt", True, False, False, "", "岩石、砂砾为主的地面，人走的地方"),
    "Y": ("硫磺、钙华沉积（烫）", "#ebdd8c", "dirt", False, False, False, "", "白黄色结晶，不能走"),
    "V": ("喷气孔", "#f4f1e8", "dirt", False, False, False, "", "一直冒白汽"),
    "M": ("冒泡泥泉", "#8f8274", "dirt", False, False, False, "", "灰泥咕嘟冒泡"),
    "Q": ("源泉池·乳白", "#dfe9ec", "hotspring", False, False, True, "", "太烫不能泡，站在岸上能钓温泉鱼"),
    "U": ("源泉池·碧蓝", "#5fbfd6", "hotspring", False, False, True, "", "太烫不能泡，站在岸上能钓温泉鱼"),
    "Z": ("源泉池·翠绿", "#6fc79a", "hotspring", False, False, True, "", "太烫不能泡，站在岸上能钓温泉鱼"),
    "H": ("源泉池·赭红", "#c4875c", "hotspring", False, False, True, "", "铁质泉，太烫不能泡，站在岸上能钓温泉鱼"),
    "C": ("钙华台阶、池边岩", "#f0e6cf", "dirt", False, False, False, "", "池边天然的白色层层台阶"),
    "D": ("汤畑木槽（引水降温）", "#8a6440", "dirt", False, False, False, "", "一排排木槽，水流过冒热气"),
    "j": ("木栈道", "#b9895a", "dirt", True, False, False, "", "架在热地上的木板路"),
    "F": ("竹篱", "#9bb46e", "dirt", False, False, False, "", ""),
    "A": ("足汤", "#9ed8d2", "dirt", False, False, False, "", "泡脚的浅池，四周坐人"),
    # 室内（2026-11-07，村民住家、店铺、学校等的色块室内，布局见 maps_interiors.py）
    "#": ("墙", "#5a4636", "stone", False, False, False, "town", "室内的墙"),
    "_": ("室内地面", "#e2cfa8", "stone", True, False, False, "town", "屋里能走的地面，别人家里不能放东西"),
    "=": ("柜台", "#9a5f2e", "stone", False, False, False, "town", "店主营业时站在柜台后面"),
    "L": ("家具（床、桌、柜子、炉子）", "#b88d5e", "stone", False, False, False, "town", "挡路"),
}


def _in_poly(px, py, pts):
    hit, j = False, len(pts) - 1
    for i in range(len(pts)):
        (xi, yi), (xj, yj) = pts[i], pts[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def wavy(pts, seed, amp=1.5, step=1.0):
    """海岸线（2026-11-16 用户嫌直角台阶）：把一条大致横向的折线加密，每点上下加几层不同波长的起伏，
    出来是曲折不规则、有小湾小岬的岸线。同一个 seed 每次一样。"""
    import random
    rnd = random.Random(seed)
    waves = [(rnd.uniform(15, 22), rnd.uniform(0, 6.3), 0.6), (rnd.uniform(7, 10), rnd.uniform(0, 6.3), 0.3), (rnd.uniform(3.5, 5), rnd.uniform(0, 6.3), 0.15)]
    out = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        n = max(1, int(abs(x1 - x0) / step))
        for k in range(n + (1 if i == len(pts) - 2 else 0)):
            x = x0 + (x1 - x0) * k / n
            y = y0 + (y1 - y0) * k / n
            out.append((x, y + amp * sum(a * math.sin(x / wl * 6.283 + ph) for wl, ph, a in waves)))
    return out


def _seg(px, py, a, b):
    (ax, ay), (bx, by) = a, b
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy))) if dx or dy else 0
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


class Grid:
    def __init__(self, map_id, title, w, h, farm=False, area="field"):
        self.id, self.title, self.w, self.h, self.farm, self.area = map_id, title, w, h, farm, area
        self.g = [["g"] * w for _ in range(h)]
        self.labels, self.dashed, self.doors, self.exits, self.spots = [], [], [], [], {}

    # ---------- 画 ----------
    def paint(self, code, test, only=None):
        for y in range(self.h):
            for x in range(self.w):
                if (only is None or self.g[y][x] in only) and test(x + 0.5, y + 0.5):
                    self.g[y][x] = code

    def poly(self, code, pts, only=None):
        self.paint(code, lambda x, y: _in_poly(x, y, pts), only)

    def rect(self, code, x, y, w, h, only=None):
        self.paint(code, lambda px, py: x <= px < x + w and y <= py < y + h, only)

    def ellipse(self, code, cx, cy, rx, ry, only=None):
        self.paint(code, lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1, only)

    def line(self, code, pts, width, only=None):
        self.paint(code, lambda x, y: min(_seg(x, y, pts[i], pts[i + 1]) for i in range(len(pts) - 1)) <= width / 2, only)

    def cell(self, code, x, y):
        self.g[y][x] = code

    def building(self, code, x, y, w, h, name, note=None, door=None, to="", door_text=""):
        """房子占 x..x+w、y..y+h；door 是门所在的格（房子最下一排或最上一排），门外一格是门前格。"""
        self.rect(code, x, y, w, h)
        self.labels.append([name, x + w / 2, y + h / 2 + 0.3, 6])
        if note:
            self.labels.append([note, x + w / 2, y + h / 2 + 2.0, 4.5])
        if door:
            dx, dy = door
            self.g[dy][dx] = "x"
            front = dy + 1 if dy == y + h - 1 else dy - 1
            self.g[front][dx] = "o"
            self.doors.append({"at": [dx, dy], "to": to or ("room_" + name), "point": "进门", "text": door_text or name})

    def river(self, pts, width, shallow=True):
        """河：中间深水，两岸各一格浅水。"""
        if shallow:
            self.line("h", pts, width + 2, only=set("gyd"))
        self.line("w", pts, width)

    def pond(self, cx, cy, rx, ry):
        self.ellipse("h", cx, cy, rx + 1, ry + 1, only=set("gy"))
        self.ellipse("w", cx, cy, rx, ry)

    def trees(self, code, pts):
        for x, y in pts:
            self.g[int(y)][int(x)] = code

    def exit(self, cells, to, text, arrive):
        for x, y in cells:
            self.g[y][x] = "o"
        xs, ys = [c[0] for c in cells], [c[1] for c in cells]
        self.exits.append({"at": [min(xs), min(ys)], "size": [max(xs) - min(xs) + 1, max(ys) - min(ys) + 1], "to": to, "text": text, "arrive": arrive})

    def label(self, text, x, y, size=5):
        self.labels.append([text, x, y, size])

    def edge_bushes(self, rate=40):
        """林子边上撒一圈灌木和石头（装饰，挡路）。"""
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] == "g" and any(0 <= y + dy < self.h and 0 <= x + dx < self.w and self.g[y + dy][x + dx] == "f"
                                               for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                    if (x * 7349 + y * 1931) % 100 < rate:
                        add.append((x, y))
        for x, y in add:
            self.g[y][x] = "b"

    def tidy(self, start):
        """从 start 走得到的才算能走；走不到的零碎格改成灌木。返回改了多少格。
        浅水 2026-11-09 起不能走，这里仍把它当通路算（各图布局是浅水能走时定的，重跑布局不多出灌木）；
        被浅水围住、走不到的零碎格由 build_map_art.gd 在场景里封上（只改挡路，不改能放置，地图指纹不变）。"""
        walk = {k for k, v in CATS.items() if v[3]} | {"h"}
        seen, todo = {start}, [start]
        while todo:
            x, y = todo.pop()
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < self.w and 0 <= ny < self.h and (nx, ny) not in seen and self.g[ny][nx] in walk:
                    seen.add((nx, ny))
                    todo.append((nx, ny))
        n = 0
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] in walk and (x, y) not in seen and self.g[y][x] not in "hBW":
                    self.g[y][x] = "b"
                    n += 1
        self.reach = seen
        return n

    # ---------- 收边（2026-11-15 地图检查 地图-05、20、21） ----------
    def _reach(self, start):
        """从 start 走得到的格 → 步数（同 tidy，浅水算通路）。"""
        from collections import deque
        walk = {k for k, v in CATS.items() if v[3]} | {"h"}
        dist, todo = {start: 0}, deque([start])
        while todo:
            x, y = todo.popleft()
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < self.w and 0 <= ny < self.h and (nx, ny) not in dist and self.g[ny][nx] in walk:
                    dist[(nx, ny)] = dist[(x, y)] + 1
                    todo.append((nx, ny))
        return dist

    def _near(self, x, y, codes, r=1):
        return any(0 <= y + dy < self.h and 0 <= x + dx < self.w and self.g[y + dy][x + dx] in codes
                   for dy in range(-r, r + 1) for dx in range(-r, r + 1))

    def _cover(self, x, y):
        """封口用什么：海边、沙地用礁石，挨着装饰林的接成林子，别的用灌木。"""
        if self.g[y][x] == "a" or self._near(x, y, "WR"):
            return "R"
        return "f" if self._near(x, y, "f") else "b"

    def seal(self, start):
        """户外图收边（2026-11-15 地图检查）：
        1. 地图最边上一圈能走、又不是出口的格（草地、沙地、路通到图边）封成林子、灌木或礁石；再往里一两格按格子散列参差封一些，
           边缘是不规则的一条林缘，不是一条直线（地图-05、20）；
        2. 两边都是装饰林、灌木、礁石，中间只剩一格宽的缝（人挤得过去、画面上和两边重叠）封上（地图-21）；
           挨着能砍的树（c）的不封——能砍树 2×2 树丛中间的一格走道是故意的。
        出口、门前、点位一格内、补杂物区、隐藏小路不封；封了会把别处隔开（能走到的格不止少这一格）的不封。返回封了几格。"""
        keep = set()
        forest_only = set()
        for e in self.exits:
            for dx in range(-1, e["size"][0] + 1):
                for dy in range(-1, e["size"][1] + 1):
                    keep.add((e["at"][0] + dx, e["at"][1] + dy))
        for d in self.doors:
            keep |= {(d["at"][0] + dx, d["at"][1] + dy) for dx in (-1, 0, 1) for dy in (-2, -1, 0, 1, 2)}
        for p in self.spots.values():
            keep |= {(int(p[0]) + dx, int(p[1]) + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
        for z in getattr(self, "refill", []) or []:
            x0, y0, w, h = z["rect"]
            # 补杂物区里不封；四周 3 格只用林子封：灌木、礁石整个底面挡、图比一格大，会压进区里（区里每格都要能走），林子只挡树干那格
            keep |= {(x, y) for x in range(x0, x0 + w) for y in range(y0, y0 + h)}
            forest_only |= {(x, y) for x in range(x0 - 3, x0 + w + 3) for y in range(y0 - 3, y0 + h + 3)}
        # 量步数的几个点：起点、每个出口的落脚点、每个门口（村民和玩家常走的两头）
        anchors = [tuple(start)] + [(int(e["arrive"][0]), int(e["arrive"][1])) for e in self.exits]
        for d in self.doors:
            dx, dy = d["at"]
            anchors += [(dx, dy + 1), (dx, dy - 1)]
        base = self._reach(start)
        anchors = [a for a in dict.fromkeys(anchors) if a in base]
        dists = {a: self._reach(a) for a in anchors}
        n = 0

        def try_seal(x, y, code):
            nonlocal n
            if (x, y) in keep or (x, y) not in dists[anchors[0]] or (x, y) in anchors:
                return False
            if (x, y) in forest_only:
                code = "f"
            old = self.g[y][x]
            self.g[y][x] = code
            new = {}
            for a in anchors:
                r = self._reach(a)
                # 不能把别处隔开，也不能把近道封掉（从起点、出口、门口到任何一格多走 6 步以上都不封）
                if len(r) != len(dists[a]) - 1 or any(dd > dists[a][c] + 6 for c, dd in r.items()):
                    self.g[y][x] = old
                    return False
                new[a] = r
            dists.update(new)
            n += 1
            return True

        edge_ok = set("gyadst")
        soft = set("gya")
        border = [(x, 0) for x in range(self.w)] + [(x, self.h - 1) for x in range(self.w)] + \
                 [(0, y) for y in range(1, self.h - 1)] + [(self.w - 1, y) for y in range(1, self.h - 1)]
        for x, y in border:
            if self.g[y][x] not in edge_ok:
                continue
            # 路通到图边：边上那格的路收住；路顺着图边走（左右都是路）的不封，免得把路截断
            if self.g[y][x] in "dst":
                along = [(x, y - 1), (x, y + 1)] if x in (0, self.w - 1) else [(x - 1, y), (x + 1, y)]
                if self._near(x, y, "o", 2) or all(0 <= ax < self.w and 0 <= ay < self.h and self.g[ay][ax] in "dst" for ax, ay in along):
                    continue
            # 两格内有房子的不封：房子和图边之间的通道本来就窄，封掉一格，摆上的灌木图底面一压就过不去（樱坂村长家东边）
            if self._near(x, y, "SJPKEx", 2):
                continue
            if not try_seal(x, y, self._cover(x, y)):
                continue
            # 往里再封 0～2 格：厚度沿着图边缓慢起伏（两条正弦叠起来，相位按地图编号定），林缘是一段段鼓出、凹进，不是一条直线
            ix, iy = (1 if x == 0 else -1 if x == self.w - 1 else 0), (1 if y == 0 else -1 if y == self.h - 1 else 0)
            t = y if ix else x
            ph = (sum(map(ord, self.id)) % 97) / 7.0 + (0 if ix else 3.1) + (1.7 if (x == self.w - 1 or y == self.h - 1) else 0)
            extra = max(0, min(2, int(round(0.9 + 1.0 * math.sin(t / 4.7 + ph) + 0.6 * math.sin(t / 1.9 + ph * 2.3)))))
            if self.area == "town":
                extra = 0  # 村子图只收最外一圈：往里加厚会把房前屋后的近道封掉（樱坂去村长家绕远）
            for depth in range(1, extra + 1):
                qx, qy = x + ix * depth, y + iy * depth
                if not (0 <= qx < self.w and 0 <= qy < self.h) or self.g[qy][qx] not in soft or not try_seal(qx, qy, self._cover(qx, qy)):
                    break
        solid = set("fbR")
        # 村子图不封缝：房前屋后、篱笆边的一格窄道多是有意留的近道（樱坂东边那条通村长家）
        for _ in range(0 if self.area == "town" else 3):
            changed = False
            for y in range(1, self.h - 1):
                for x in range(1, self.w - 1):
                    if self.g[y][x] not in soft or self._near(x, y, "cv"):
                        continue
                    lr = self.g[y][x - 1] in solid and self.g[y][x + 1] in solid
                    ud = self.g[y - 1][x] in solid and self.g[y + 1][x] in solid
                    # 只封真正能穿过去的缝：另外两侧都能走（林缘的凹口一头是林子，人挤不过去，不封，免得林缘的花、石头连成一整排灌木）
                    walkable = set("gyadst")
                    if lr and not (self.g[y - 1][x] in walkable and self.g[y + 1][x] in walkable):
                        lr = False
                    if ud and not (self.g[y][x - 1] in walkable and self.g[y][x + 1] in walkable):
                        ud = False
                    if not (lr or ud):
                        continue
                    sides = {self.g[y][x - 1], self.g[y][x + 1]} if lr else {self.g[y - 1][x], self.g[y + 1][x]}
                    code = "f" if sides == {"f"} else "R" if sides == {"R"} else "b"
                    changed |= try_seal(x, y, code)
            if not changed:
                break
        return n

    # ---------- 输出 ----------
    def counts(self):
        c = {}
        for row in self.g:
            for k in row:
                c[k] = c.get(k, 0) + 1
        return c

    def export(self, start, notes, png=True):
        # 野外图：能砍的树重新规划、划补杂物区（2026-11-13，tools/art/map_grid/wild_wood.py）
        import wild_wood
        wild_wood.plan(self, start)
        # 户外图收边：图边、林边一格缝（2026-11-15 地图检查，见 seal）
        if self.id in wild_wood.WILD_MAPS | {"shop_street", "sakurazaka", "furinkoji"}:
            self.sealed = self.seal(tuple(start))
            print(f"{self.id} 收边封了 {self.sealed} 格")
        out = ROOT / "tools" / "art" / "map_grid" / "layouts"
        out.mkdir(parents=True, exist_ok=True)
        codes = {}
        for k in {k for row in self.g for k in row}:
            name, color, ground, walk, place, fish, area, _ = CATS[k]
            codes[k] = {"name": name, "color": color.lstrip("#"), "ground": ground, "walk": walk, "place": place, "fish": fish,
                        "area": area or self.area, "till": self.farm and k in "gdy"}
        data = {"id": self.id, "title": self.title, "size": [self.w, self.h], "farm": self.farm, "start": list(start),
                "rows": ["".join(r) for r in self.g], "codes": codes, "doors": self.doors, "exits": self.exits,
                "spots": self.spots, "labels": self.labels, "dashed": self.dashed}
        # 指定树种的能砍林子（2026-11-12）：{"x,y": 树种}，x、y 是这一片的最左、最上格；出图脚本和运行时的野树挑法都先查这张表
        if getattr(self, "wood", None):
            data["wood"] = self.wood
        # 装饰林按片指定树种（2026-11-22 商店街重做）：[{name, poly}]，出图脚本按片挑树
        if getattr(self, "forests", None):
            data["forests"] = self.forests
        # 逐件手摆的东西（2026-11-22 商店街）：[名字, 脚底 x 格, 脚底 y 格, 翻转?]
        if getattr(self, "dressing", None):
            data["dressing"] = self.dressing
        # 补杂物区（野外会话 runtime/wild_debris.gd 读 debris_zones）：land 补杂草、高草、小石头、树枝；beach 海边；cave、gravel 只该补小石头
        if getattr(self, "refill", None):
            data["debris_zones"] = self.refill
        (out / f"{self.id}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
        if png:
            self._png(notes)

    def _png(self, notes):
        top = 56
        c = self.counts()
        rows = [k for k in CATS if k in c]
        leg_h = 30 + len(rows) * 21 + len(notes) * 20 + 20
        W, H = self.w * T, top + self.h * T + leg_h
        p = [f'<rect width="100%" height="100%" fill="#fff"/>',
             f'<text x="12" y="34" font-size="16" font-weight="bold" font-family="{FONT}">{self.title} · 每格属性图 · {self.w}×{self.h} 格'
             f'{"（农场，能锄地）" if self.farm else "（这张图不能锄地种植）"}</text>']
        for y in range(self.h):
            for x in range(self.w):
                p.append(f'<rect x="{x*T}" y="{y*T+top}" width="{T}" height="{T}" fill="{CATS[self.g[y][x]][1]}"/>')
        for i in range(self.w + 1):
            p.append(f'<line x1="{i*T}" y1="{top}" x2="{i*T}" y2="{top+self.h*T}" stroke="#000" stroke-opacity="{0.2 if i % 8 == 0 else 0.06}"/>')
        for j in range(self.h + 1):
            p.append(f'<line x1="0" y1="{j*T+top}" x2="{self.w*T}" y2="{j*T+top}" stroke="#000" stroke-opacity="{0.2 if j % 8 == 0 else 0.06}"/>')
        for e in self.exits:
            for dx in range(e["size"][0]):
                for dy in range(e["size"][1]):
                    p.append(f'<rect x="{(e["at"][0]+dx)*T+1}" y="{(e["at"][1]+dy)*T+top+1}" width="{T-2}" height="{T-2}" fill="#fff" stroke="#c0392b" stroke-width="2"/>')
        for r, color in self.dashed:
            p.append(f'<rect x="{r[0]*T}" y="{r[1]*T+top}" width="{(r[2]-r[0])*T}" height="{(r[3]-r[1])*T}" fill="none" stroke="#{color}" stroke-width="2" stroke-dasharray="6,4"/>')
        for text, x, y, size in self.labels:
            fs = max(9, size * 2)
            w = sum(fs * (0.6 if ch.isascii() else 1.0) for ch in text) + 6
            p.append(f'<rect x="{x*T - w/2:.1f}" y="{y*T+top-fs:.1f}" width="{w:.1f}" height="{fs+5}" rx="3" fill="#ffffffd0"/>'
                     f'<text x="{x*T:.1f}" y="{y*T+top+1:.1f}" font-size="{fs}" text-anchor="middle" font-family="{FONT}">{text}</text>')
        ly = top + self.h * T + 16
        cols = [(12, "颜色"), (50, "是什么"), (300, "能走"), (350, "能放东西"), (430, "能钓鱼"), (490, "格数"), (545, "说明")]
        for x, n in cols:
            p.append(f'<text x="{x}" y="{ly+12}" font-size="12.5" font-weight="bold" font-family="{FONT}">{n}</text>')
        for i, k in enumerate(rows):
            name, color, _, walk, place, fish, _, note = CATS[k]
            y = ly + 32 + i * 21
            p.append(f'<rect x="12" y="{y-11}" width="24" height="13" fill="{color}" stroke="#444" stroke-width="0.6"/>')
            for x, v in [(50, name), (300, "能" if walk else "不能"), (350, "能" if place else "不能"), (430, "能" if fish else "—"), (490, str(c[k])), (545, note)]:
                col = "#2e7d32" if v == "能" else "#9a9a9a" if v in ("不能", "—") else "#1e1e1e"
                p.append(f'<text x="{x}" y="{y}" font-size="12.5" fill="{col}" font-family="{FONT}">{v}</text>')
        for i, n in enumerate(notes):
            p.append(f'<text x="12" y="{ly + 40 + len(rows)*21 + i*20}" font-size="12.5" font-family="{FONT}">{n}</text>')
        out = ROOT / "docs" / "gameplay" / "map_sketches" / f"{self.id}_cells"
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">' + "".join(p) + "</svg>"
        out.with_suffix(".svg").write_text(svg, encoding="utf-8")
        subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={out.with_suffix('.png')}", f"--window-size={W},{H}",
                        out.with_suffix(".svg").as_uri()], capture_output=True, timeout=60)
        out.with_suffix(".svg").unlink()
        print("ok", self.id, "能走", len(self.reach), "零碎格", getattr(self, "pockets", 0))
