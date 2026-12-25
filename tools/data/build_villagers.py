# 生成 config/villagers.json：56 名村民的关系、地点、屋子开门时间、每天的日程规则、店铺柜台、节日站位、交往与婚后去处、斗虫档位。
# 做法见 docs/gameplay/村民日程设计.md；日常时段、开门时间、婚后工作和斗虫档位为开发定（用户 2026-11-09 授权），其余待定范围见 content_notice。
# 地点从地图布局读（tools/art/map_grid/layouts/*.json 的地点、门口，室内 room_*.json 的点位），另加的地点写在 CUSTOM，都检查能走。
# 用法：python -X utf8 tools/data/build_villagers.py          生成
#       python -X utf8 tools/data/build_villagers.py --check  只检查现有文件是不是最新
import colorsys
import hashlib
import re
import json
import zlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "config" / "villagers.json"
LAYOUTS = ROOT / "tools" / "art" / "map_grid" / "layouts"
TILE = 16


def h(hh, mm=0):
    return hh * 60 + mm


# ---------------------------------------------------------------- 名册
ROSTER = json.loads((ROOT / "config" / "npc_roster.json").read_text(encoding="utf-8"))
PEOPLE = ROSTER["people"]
BY_NAME = {p["name"]: p["id"] for p in PEOPLE}
HOUSEHOLDS = [x["id"] for x in ROSTER["households"]]


def N(name):
    return BY_NAME[name]


# ---------------------------------------------------------------- 地图：能走的格、地点
GRIDS = {}
POINTS = {}
RAW_ROWS = {}
# 2026-11-09 起能不能站以场景为准（用户：浅水不能走、摆设要有碰撞）：tools/art/map_grid/build_map_art.gd 把浅水、摆设底面、
# 树干墙脚、封上的零碎格算好写进 walk_grids.json（"#" 挡路、"." 能走）。这里把各图的格子串改成按它：挡路的格记成 "#"，
# 布局里挡路、场景里能走的格（树冠、屋顶底下）记成 "+"（算能走）；原来的格子代码留在 RAW_ROWS（centroid 用）。
_WALK_FILE = ROOT / "tools" / "art" / "map_grid" / "walk_grids.json"
WALK_GRIDS = json.loads(_WALK_FILE.read_text(encoding="utf-8")).get("maps", {}) if _WALK_FILE.exists() else {}


def _load_layout(path):
    d = json.loads(path.read_text(encoding="utf-8"))
    codes = d["codes"]
    walk = {k for k, v in codes.items() if v["walk"]}
    w, hgt = d["size"]
    RAW_ROWS[d["id"]] = d["rows"]
    rows = d["rows"]
    art = WALK_GRIDS.get(d["id"])
    if art and len(art) == hgt and all(len(r) == w for r in art):
        rows = ["".join("#" if a == "#" else (c if c in walk else "+") for c, a in zip(r, ar)) for r, ar in zip(rows, art)]
    GRIDS[d["id"]] = (w, hgt, rows, walk | {"+"})
    pts = {}
    for name, at in d["spots"].items():
        pts[name] = (at[0] * TILE, at[1] * TILE)
    for e in d["exits"]:
        pts[e.get("arrive_name", "从%s来" % e["text"])] = (e["arrive"][0] * TILE, e["arrive"][1] * TILE)
    for door in d["doors"]:
        fx, fy = door["at"][0], door["at"][1] + 1
        if fy >= hgt or d["rows"][fy][fx] not in walk:
            fy -= 2
        name = door["text"] + "门口"
        pts.setdefault(name, ((fx + 0.5) * TILE, (fy + 0.5) * TILE))
    POINTS[d["id"]] = pts
    return d


for f in sorted(LAYOUTS.glob("*.json")):
    _load_layout(f)


def walkable(area, px, py):
    if area == "farm":
        # 农场的格子在场景里（walk_grids.json 有就按它），测试里核对（tests/clear_farm/test_clear_farm_villagers.gd）
        grid = WALK_GRIDS.get("farm")
        x, y = int(px // TILE), int(py // TILE)
        return grid is None or (0 <= y < len(grid) and 0 <= x < len(grid[y]) and grid[y][x] == ".")
    if area == "home":
        return 16 <= px < 304 and 32 <= py < 208
    w, hgt, rows, walk = GRIDS[area]
    x, y = int(px // TILE), int(py // TILE)
    return 0 <= x < w and 0 <= y < hgt and rows[y][x] in walk


def snap(area, tx, ty):
    """格子坐标 (tx, ty) 附近最近的能走格的中心（世界单位）。"""
    w, hgt, rows, walk = GRIDS[area]
    start = (int(tx), int(ty))
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop(0)
        if 0 <= x < w and 0 <= y < hgt and rows[y][x] in walk and rows[y][x] != "o":
            return ((x + 0.5) * TILE, (y + 0.5) * TILE)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in seen and 0 <= nx < w and 0 <= ny < hgt:
                seen.add((nx, ny))
                todo.append((nx, ny))
    raise SystemExit(f"{area} {tx},{ty} 附近没有能走的格")


def centroid(area, code):
    w, hgt, _, walk = GRIDS[area]
    rows = RAW_ROWS[area]
    cells = [(x, y) for y in range(hgt) for x in range(w) if rows[y][x] == code]
    return (sum(c[0] for c in cells) / len(cells), sum(c[1] for c in cells) / len(cells))


# 布局里没有、日程要用的地点（格子坐标；落在走不了的格上就挪到最近的能走格）
CUSTOM = {
    "misake/惊蛰宫拜殿前": (107, 35), "misake/钟楼下": (133, 29), "misake/宝物殿前": (83, 25),
    "misake/惊蛰宫庭院": (125, 50), "misake/山门": (107, 56),
    "tadokoro_ranch/田里": centroid("tadokoro_ranch", "n"), "cicada_forest/苗圃": centroid("cicada_forest", "n"),
    "hinata_slope/药草坡": (21, 13), "hinata_slope/捕虫草地": (26, 16),
    "bus_stop/马戏团空地": centroid("bus_stop", "m"), "shop_street/节日用地": centroid("shop_street", "m"),
    # 室外摊的店主站在摊子后面一格（玩家在摊前按 E 开店）
    "shiomi_harbor/鱼具摊后": (40, 36), "shop_street/早市后": (46, 50),
}
# 花井餐馆的作息名沿用旧编号。六桌按布置顺序，每桌两凳，站位在凳前的通行格。
restaurant = json.loads((LAYOUTS / "room_restaurant.json").read_text(encoding="utf-8"))
dining_stools = [item for item in restaurant["furniture"] if item[:2] == ["p", "seating/restaurant_stool"]]
bar_stools = [item for item in restaurant["furniture"] if item[:2] == ["f", "seating/restaurant_bar_stool"]]
assert len(dining_stools) == 12 and len(bar_stools) == 4
for number, stool in enumerate(dining_stools, 1):
    front = (int(stool[2]), int(stool[3]))
    CUSTOM[f"room_restaurant/座位{number}"] = front
    if number > 6:
        CUSTOM[f"room_restaurant/背对座{number - 6}"] = front
for number, stool in enumerate(bar_stools, 1):
    CUSTOM[f"room_restaurant/吧台座{number}"] = (stool[2], stool[3] + 1)
for key, (tx, ty) in CUSTOM.items():
    area, name = key.split("/", 1)
    POINTS[area][name] = snap(area, tx, ty)
if "museum_1f" in POINTS:
    # 一楼大厅南侧长椅前的通行格，正式读书姿势交美术。
    POINTS["museum_1f"]["长椅旁"] = snap("museum_1f", 17, 16)
# 农场和自己家（配偶住进来以后）：家门口东边的院子、屋里
POINTS["farm"] = {"院子": (792.0, 328.0)}
POINTS["home"] = {"家里": (220.0, 120.0)}

AREA_NAMES = {
    "shop_street": "流萤商店街", "sakurazaka": "樱坂", "furinkoji": "风铃巷", "tadokoro_ranch": "田所牧场", "cicada_forest": "蝉时雨森林",
    "shiomi_harbor": "汐见港", "shionone_beach": "潮音滩", "misake": "御岳", "hinata_slope": "日向坡", "bamboo_grove": "月影竹林",
    "cloud_onsen": "云隐温泉", "bus_stop": "终点站", "sea_slope": "潮风坂", "jizo_path": "地藏小路", "kyokyoku_trail": "九曲山道",
    "reed_boardwalk": "芦花栈道", "cedar_forest": "千年杉林", "mirror_lake": "天镜湖", "star_crater": "落星山·星见湖", "aoba_gorge": "青叶峡",
    "underground_stream": "伏流洞", "farm": "农场", "home": "自己家",
    "museum_1f": "博物馆一楼", "museum_2f": "博物馆二楼",  # 2026-11-13 流萤村博物馆（地图会话 c49bf158b）
}
for f in sorted(LAYOUTS.glob("room_*.json")):
    d = json.loads(f.read_text(encoding="utf-8"))
    AREA_NAMES[d["id"]] = d["title"]

PLACES = {"offmap/海上": {"name": "海上（看不到）", "area": "", "at": [0, 0]}}


def P(key):
    """登记一个地点（“图/点位名”），返回编号。"""
    if key in PLACES:
        return key
    area, name = key.split("/", 1)
    if area not in POINTS or name not in POINTS[area]:
        raise SystemExit(f"没有这个地点：{key}")
    px, py = POINTS[area][name]
    # 温泉池里的“泡汤处N”是水格，只有村民能站（runtime/villager_routes.gd 的 villager_only），不挪
    if not walkable(area, px, py) and not name.startswith(("泡汤处", "男汤·", "女汤·")):
        # 布局里有的地点画在水边、摆设上（如河边洗布处），人站到旁边最近的能走格
        px, py = snap(area, px / TILE, py / TILE)
    PLACES[key] = {"name": f"{AREA_NAMES[area]}·{name}", "area": area, "at": [round(px, 1), round(py, 1)]}
    return key


# ---------------------------------------------------------------- 日程规则
# home：在家做自己的事（村民生活改造 2026-11-12），比干站着“在家”高、比睡觉低，每人最多 9 条
LAYER = {"base": 0, "home": 1, "sleep": 10, "routine": 100, "rest": 200, "season": 300, "stage": 400, "unlock": 450,
         "weekly": 500, "weather": 600, "date": 700, "married": 800, "reading": 900}
OUT_OK = ["sun", "fog"]            # 闲逛：晴天、雾天
OUT_WORK = ["sun", "fog", "wind"]  # 户外干活：大风也照干
SUN = ["sun"]
BAD = ["bad"]
WIND = ["wind"]
ALL = {}


class Villager:
    def __init__(self, name, room, wake, sleep, rest=(), spouse=None, tier=3, favorites=None, bed="床边"):
        self.id = N(name)
        self.name = name
        self.room = room
        # 2026-11-09 新格局：“家里”在一楼客厅（餐馆、诊所、铁匠铺、染织工坊的客厅在二楼）；每人睡在自己卧室的“床边·<名字>”（两层的在二楼）
        self.home = P(f"{room}/家里") if "家里" in POINTS[room] else P(f"{room}_2f/家里")
        own = next((f"{a}/床边·{name}" for a in (room, room + "_2f") if f"床边·{name}" in POINTS.get(a, {})), None)
        self.bed = P(own) if own else (P(f"{room}/{bed}") if f"{bed}" in POINTS[room] else self.home)
        self.wake, self.sleep_at = wake, sleep
        self.rest = list(rest)
        self.spouse = spouse
        self.tier, self.favorites = tier, favorites or ["瓢虫", "蟋蟀", "金龟子"]
        self.rules, self.count = [], {}
        self.work = None   # 主要工作：(地点, 从, 到)，供工作地点分类；婚后保留完整的日常工作规则。
        self.work_places = set()   # 白天常待的地方（选句器“工作时”的台词按它，自己家不算）
        self.hobby_places = set()  # 爱好的地方（村民生活改造 2026-11-12；选句器“爱好”的台词按它，自己家不算）
        self.add("base", self.home, "在家", 0, 1560)
        if wake > h(6):
            self.add("sleep", self.bed, "睡觉", 0, wake)
        self.add("sleep", self.bed, "睡觉", sleep, 1560)
        ALL[self.id] = self

    def add(self, layer, place, act, frm, to, **cond):
        cond = {k: c for k, c in cond.items() if c is not None}
        # 补充台词的“工作时”指白天常待的地方（上班、上学、放学去处；退休的人是白天常坐的地方）：日常那层规则去的地方都算
        if layer == "routine" or (cond.get("work") is True and layer in ("weather", "season", "unlock")):
            self.work_places.add(place)
        if "rot" in cond and cond["rot"][1] < 2:
            cond.pop("rot")
        n = self.count.get(layer, 0)
        self.count[layer] = n + 1
        assert n < 100, (self.name, layer)
        r = {"id": f"{layer}{n}", "place": P(place), "act": act, "p": LAYER[layer] + n, "from": frm, "to": to}
        if cond:
            r["if"] = cond
        self.rules.append(r)
        return r

    # 常用的几样
    def job(self, place, act, frm, to, **cond):
        cond.setdefault("work", True)
        self.work_places.add(place)
        if self.work is None:
            self.work = (place, frm, to)
        return self.add("routine", place, act, frm, to, **cond)

    def at_home(self, act, place=None, frm=None, to=None, **cond):
        """在家做自己的事（村民生活改造）：醒着、没别的安排时在家里做这件事，不再干站着“在家”。"""
        assert self.count.get("home", 0) < 9, self.name
        return self.add("home", place or self.home, act, self.wake if frm is None else frm, self.sleep_at if to is None else to, **cond)

    def hobby(self, place, act, frm, to, **cond):
        """爱好（村民生活改造）：休闲那层的规则，地点记进 hobby_places。"""
        self.hobby_places.add(place)
        return self.add("rest", place, act, frm, to, **cond)

    def lunch(self, frm=h(12), to=h(12, 30), place=None, **cond):
        cond.setdefault("work", True)
        return self.add("routine", place or self.home, "吃午饭", frm, to, **cond)


SEATS = []


def student(v, plays, saturday_park=True, snowball=True):
    """上学日 8:00～14:00 坐在自己的座位上（每人一个），放学后去玩（plays 轮换），17:00 前到家；雨雪大风放学直接回家。"""
    SEATS.append(v.id)
    v.job(f"room_school/座位{len(SEATS)}", "上课", h(8), h(14))
    for k, (place, act, weather) in enumerate(plays):
        v.add("routine", place, act, h(14), h(17), work=True, weather=weather, rot=[k, len(plays)])
    if snowball:
        v.add("weather", "sakurazaka/公园", "打雪仗", h(14), h(15), work=True, weather=["snow"])
    if saturday_park:
        v.add("weekly", "sakurazaka/公园", "和朋友们玩", h(13), h(17), weekdays=[5], weather=OUT_OK)


def soak(v, layer, pool, frm, to, hobby=False, **cond):
    """泡温泉（用户 2026-11-12 定）：进汤屋按性别去男汤、女汤，先在更衣处换衣服、泡完回更衣处换回来，各 10 分钟；
    画面上进更衣处暗一下再亮时已经在池里（泡汤姿势图出齐前先站着）。pool 是“room_onsen_men/男汤·N”或“room_onsen_women/女汤·N”。"""
    room = pool.split("/")[0]
    # 2026-11-16：更衣处在单独的更衣室那张图（大堂 → 更衣室 → 浴场）
    changing = f"{room}_change/{'男' if room.endswith('_men') else '女'}更衣处"
    v.add(layer, changing, "换衣服", frm, frm + 10, **cond)
    v.add(layer, pool, "泡温泉", frm + 10, to - 10, **cond)
    v.add(layer, changing, "换回衣服", to - 10, to, **cond)
    if hobby:
        v.hobby_places.add(pool)


def elder(v, walk, errands, afternoon):
    """老人：上午散步、去诊所或杂货店，下午在长椅、公园坐坐，雨雪天不出门。
    walk 可以是几处轮换着去（列表，按天轮换）（2026-11-16 商店街上午有人：新玩家进村第一眼不是空街，只用各人原有的活动挪时段、地点或轮换顺序）。"""
    walks = walk if isinstance(walk, list) else [walk]
    for k, place in enumerate(walks):
        v.add("routine", place, "散步", h(8), h(10), weather=OUT_OK, rot=[k, len(walks)])
    for k, (place, act) in enumerate(errands):
        v.add("routine", place, act, h(10), h(12), weather=OUT_OK + WIND, rot=[k, len(errands)])
    for k, (place, act) in enumerate(afternoon):
        v.add("routine", place, act, h(14), h(17), weather=OUT_OK, rot=[k, len(afternoon)])


# ===== 清源神社家庭（朝仓家，御岳） =====
v = Villager("朝仓正臣", "room_asakura", h(6), h(22), rest=[3], tier=3, favorites=["萤火虫", "蜜蜂", "瓢虫"])
v.job("misake/拜殿前", "打理神社", h(7), h(12), weather=OUT_WORK)
v.add("routine", "room_shrine_office/办公桌", "处理社务", h(7), h(12), work=True, weather=BAD)
v.lunch(h(12), h(13))
v.add("routine", "misake/神木", "巡视神社", h(13), h(17), work=True, weather=OUT_WORK, rot=[0, 2])
v.add("routine", "room_shrine_office/办公桌", "处理社务", h(13), h(17), work=True, rot=[1, 2])
v.add("weather", "room_shrine_office/办公桌", "处理社务", h(13), h(17), work=True, weather=BAD)
v.add("weekly", "room_office/柜台前", "和村长商量节日", h(14), h(16), weekdays=[3])
# 村民生活改造（2026-11-12）：爱下棋；周日下午在社务所和直央下棋（守一来看）；周二晚上去云隐温泉；周五下山小聚（统一加）
v.at_home("擦器物")
v.add("weekly", "room_shrine_office/办公桌", "和直央下棋", h(14), h(16), weekdays=[6])
soak(v, "weekly", "room_onsen_men/男汤·1", h(19), h(20, 30), weekdays=[1], weather=OUT_OK + WIND)

v = Villager("朝仓直央", "room_asakura", h(6), h(22), rest=[0], spouse="work", tier=5, favorites=["萤火虫", "跳蛛", "瓢虫"])
v.job("misake/拜殿前", "协助祭祀", h(7), h(17), weather=OUT_WORK, rot=[0, 2])
v.add("routine", "misake/神木", "打扫神木一带", h(7), h(17), work=True, weather=OUT_WORK, rot=[1, 2])
v.add("weather", "room_shrine_office/柜台后", "帮社务所的忙", h(7), h(17), work=True, weather=BAD)
v.lunch(h(12), h(13))
v.add("weekly", "room_grocery/店里", "给神社采购", h(15), h(16), weekdays=[1, 4])
v.add("stage", "misake/惊蛰宫拜殿前", "顺侧院小路过来看看", h(15), h(16), repairs=[4, 99], rot=[0, 3])
v.add("weekly", "misake/神官住处门口", "和小澄说话", h(17), h(18), weekdays=[6], weather=OUT_WORK, single=[N("朝仓直央"), N("久世小澄")])
# 村民生活改造：喜欢棋局和修棋盘；周日下午和父亲下棋；周四晚上下山到广场找晴人
v.at_home("修棋盘")
v.add("weekly", "room_shrine_office/办公桌", "和父亲下棋", h(14), h(16), weekdays=[6])
v.add("weekly", "shop_street/广场", "找晴人闲聊", h(19), h(20, 30), weekdays=[3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("朝仓千夏", "room_asakura", h(6, 30), h(22), rest=[1], spouse="work", tier=4, favorites=["萤火虫", "蜜蜂", "灶马"])
# 授与所 9～17 营业（2026-11-15 地图检查 地图-03，开发定：原件日程待配置）：千夏、杏隔天轮流看柜台，
# 对方休息的那天（杏周一、千夏周二）整天看柜台；看柜台那天午饭在柜台后吃，营业时间柜台不空。
v.job("room_shrine_office/柜台后", "社务所值班", h(8), h(17), rot=[0, 2])
v.add("routine", "misake/拜殿前", "打扫拜殿", h(8), h(17), work=True, weather=OUT_WORK, rot=[1, 2])
v.lunch(h(12), h(13), rot=[1, 2])
v.lunch(h(12), h(13), place="room_shrine_office/柜台后", rot=[0, 2])
v.add("weekly", "room_shrine_office/柜台后", "替杏看柜台", h(8), h(17), work=True, weekdays=[0])
v.add("rest", "furinkoji/共用水井", "找杏聊天", h(17), h(18, 30), weather=OUT_OK, rot=[0, 2])
# 村民生活改造：爱小把戏、纸玩具和热闹；休息日（周二）放学后在公园给孩子们变纸玩具；周三、六晚上下山和姑娘们在广场
v.at_home("做纸玩具")
v.hobby("sakurazaka/公园", "给孩子们变纸玩具", h(14, 30), h(16, 30), work=False, weather=OUT_OK)
v.add("weekly", "shop_street/广场", "和姑娘们聊天", h(19), h(21), weekdays=[2, 5], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

# ===== 惊蛰宫祖孙（神官住处，御岳） =====
v = Villager("久世守一", "room_kuze", h(5, 30), h(21), tier=9, favorites=["原蜚蠊", "古马陆", "琥珀蚁", "三叶虫"])
v.add("routine", "misake/神官住处门口", "守着神官住处一带", h(9), h(16), weather=OUT_WORK)
v.add("stage", "misake/惊蛰宫拜殿前", "在拜殿守着", h(9), h(16), repaired=["ruin_03"])
v.add("stage", "misake/钟楼下", "敲晨钟", h(6), h(6, 30), repaired=["ruin_07"])
v.add("stage", "misake/钟楼下", "敲晚钟", h(18), h(18, 30), repaired=["ruin_07"])
# 村民生活改造：爱解绳结、晒干果、看棋；傍晚在门口晒干果，周三下午泡温泉，周日下午去社务所看棋
v.at_home("解绳结")
v.add("rest", "misake/神官住处门口", "晒干果", h(16), h(17), weather=OUT_OK)
soak(v, "weekly", "room_onsen_men/男汤·2", h(15), h(16, 30), weekdays=[2], weather=OUT_OK + WIND)
v.add("weekly", "room_shrine_office/柜台前", "看正臣父子下棋", h(14), h(16), weekdays=[6])

v = Villager("久世小澄", "room_kuze", h(6), h(22), spouse="work", tier=7, favorites=["古马陆", "萤火虫", "琥珀蚁"])
v.add("routine", "misake/神官住处门口", "打扫废墟前的空地", h(7), h(8), weather=OUT_WORK)
v.add("routine", "misake/神官住处门口", "守着神官住处", h(9), h(16), weather=OUT_WORK, rot=[0, 2])
v.add("routine", "misake/祭坛·试炼之窟入口", "照看遗址", h(9), h(16), weather=OUT_WORK, rot=[1, 2])
v.add("stage", "misake/惊蛰宫拜殿前", "在拜殿守着", h(9), h(16), repaired=["ruin_03"])
v.add("weekly", "room_grocery/店里", "下山买东西", h(16), h(18), weekdays=[1, 4])
v.add("weekly", "cicada_forest/古树下", "和树一起看林子", h(14), h(16), weekdays=[5], weather=OUT_OK)
v.add("weekly", "misake/神官住处门口", "和直央说话", h(17), h(18), weekdays=[6], weather=OUT_WORK, single=[N("朝仓直央"), N("久世小澄")])
v.work = ("misake/神官住处门口", h(9), h(16))
# 村民生活改造：爱独处，喜欢辨鸟叫、折纸机关；夏天夜里一个人在门口看星星；周四傍晚泡温泉
v.at_home("折纸机关")
v.add("rest", "misake/神官住处门口", "一个人看星星", h(19, 30), h(20, 30), weather=OUT_OK, seasons=["summer"])
soak(v, "weekly", "room_onsen_women/女汤·1", h(17, 30), h(18, 30), weekdays=[3], weather=OUT_OK + WIND)

# ===== 村长夫妻（村长家，樱坂） =====
v = Villager("藤野宗平", "room_mayor", h(5, 30), h(21), rest=[6], tier=3, favorites=["瓢虫", "蟋蟀", "金龟子", "独角仙"])
v.job("room_office/办公桌", "处理村务", h(8, 30), h(17))
v.lunch(h(12), h(13))
v.add("weekly", "sea_slope/看海的长椅", "和庄吉看海聊天", h(17, 45), h(19), weekdays=[1, 4], weather=OUT_OK)
v.add("rest", "sakurazaka/公园", "散步", h(9), h(11), work=False, weather=OUT_OK)
# 村民生活改造（2026-11-12）：在家写手账；周二看海延到 19:30（周五 19:00 要去小聚）；周日傍晚和春枝在公园散步
v.at_home("写手账")
v.add("weekly", "sea_slope/看海的长椅", "和庄吉看海聊天", h(19), h(19, 30), weekdays=[1], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "sakurazaka/公园", "和春枝散步", h(18, 30), h(19, 45), weekdays=[6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("stage", "misake/惊蛰宫拜殿前", "去惊蛰宫参拜", h(9), h(11), weekdays=[6], repaired=["ruin_03"], weather=OUT_OK + WIND)

v = Villager("藤野春枝", "room_mayor", h(5, 30), h(21), tier=2, favorites=["瓢虫", "蜜蜂"])
elder(v, ["sakurazaka/公园", "shop_street/广场"], [("room_clinic/柜台前", "去诊所看看"), ("room_grocery/店里", "买东西")],
      [("shop_street/广场", "在广场坐坐"), ("room_katayama/家里", "找片山文玩")])
v.add("weekly", "room_katayama/牌桌", "打牌", h(18), h(20, 30), weekdays=[2, 5])  # 2026-11-12 改到 20:30 散：春枝 21:00 睡
v.add("stage", "misake/惊蛰宫拜殿前", "去惊蛰宫参拜", h(9), h(11), weekdays=[6], repaired=["ruin_03"], weather=OUT_OK + WIND)
v.at_home("用布头做收纳")
v.add("weekly", "sakurazaka/公园", "和宗平散步", h(18, 30), h(19, 45), weekdays=[6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

# ===== 杂货店一家（杂货店后屋，商店街）：9:00～17:00，周三休 =====
SHOP_REST = {"grocery": [2], "restaurant": [1], "smithy": [6], "carpenter": [3], "bug_shop": [0], "ranch": [4], "repair": [5], "dyework": [6]}
v = Villager("松原恒介", "room_grocery", h(6), h(22), rest=SHOP_REST["grocery"], tier=3)
v.job("room_grocery/柜台后", "看店", h(8, 45), h(17))
v.lunch()
v.add("routine", "shop_street/告示板前", "看告示", h(8, 15), h(8, 45), work=True, weather=OUT_OK + WIND)  # 开店前看一眼告示板（2026-11-16 商店街上午有人：新玩家进村第一眼不是空街，只用各人原有的活动挪时段、地点或轮换顺序）
v.add("rest", "shop_street/广场", "在广场歇歇", h(17), h(18, 30), work=True, weather=OUT_OK, rot=[0, 2])
v.add("rest", "shop_street/告示板前", "看告示", h(10), h(12), work=False, weather=OUT_OK + WIND)
v.add("rest", "sakurazaka/公园", "带叶太散步", h(14), h(16), work=False, weather=OUT_OK)
# 村民生活改造（2026-11-12，暂定）：拼旧盒子、算脑筋题；周一晚饭后出来坐坐
v.at_home("拼旧盒子")
v.add("weekly", "shop_street/广场", "饭后出来坐坐", h(19), h(20, 30), weekdays=[0], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("松原纪子", "room_grocery", h(6), h(22), rest=SHOP_REST["grocery"], tier=2, favorites=["瓢虫", "蜜蜂"])
v.job("room_grocery/店里", "整理陈列", h(9), h(17))
# 替班提前 5 分钟到柜台：主店主 12:00 去吃午饭时柜台不空（2026-11-11，地图与世界检查：原来 12:00 才从店里出发，柜台空一两分钟买不了东西）
v.add("routine", "room_grocery/柜台后", "看店", h(11, 55), h(12, 30), work=True)
v.add("rest", "room_mayor/家里", "找春枝交换生活小窍门", h(15), h(16, 30), work=False)
v.at_home("听广播故事")  # 宅家：喜欢听长篇广播故事

v = Villager("松原晴人", "room_grocery", h(6, 30), h(22), rest=SHOP_REST["grocery"], spouse="work", tier=5, favorites=["独角仙", "金龟子"])
v.job("room_grocery/店里", "整理货物", h(9), h(17))
v.add("routine", "bus_stop/巴士站牌", "去终点站取货", h(13), h(15), work=True, weekdays=[0, 3])
v.add("rest", "shop_street/广场", "和悠真闲聊", h(17), h(19), weather=OUT_OK, rot=[0, 2])
v.add("weekly", "room_restaurant/吧台座2", "去餐馆找结衣", h(19), h(20), weekdays=[6], single=[N("松原晴人"), N("花井结衣")])
v.add("weekly", "shop_street/广场", "和结衣散步", h(18), h(19), weekdays=[1], weather=OUT_OK, single=[N("松原晴人"), N("花井结衣")])
# 村民生活改造：爱热闹，周一、二、四晚上在广场和悠真他们闲聊；休息日（周三）中午去餐馆尝新菜
v.at_home("整理收集的小包装")
v.add("weekly", "shop_street/广场", "晚上在广场闲聊", h(19), h(21, 30), weekdays=[0, 1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("rest", "room_restaurant/吧台座1", "去餐馆尝新菜", h(12), h(13, 30), work=False)

v = Villager("松原莉央", "room_grocery", h(6, 30), h(22), rest=SHOP_REST["grocery"], spouse="home", tier=2, favorites=["瓢虫", "蜜蜂"])
v.job("room_grocery/货架间", "记账、整理陈列", h(9), h(17))
v.add("rest", "room_carpenter/柜台前", "找真帆挑设计毛病", h(14), h(16), work=False)
v.at_home("整理旧明信片")
v.add("weekly", "shop_street/广场", "和姑娘们聊天", h(19), h(21), weekdays=[2, 5], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("松原叶太", "room_grocery", h(6, 30), h(20), rest=[5, 6], tier=4, favorites=["独角仙", "金龟子", "蟋蟀"])
student(v, [("sakurazaka/公园", "和铃、桃玩", OUT_OK), ("sakurazaka/公园", "在公园玩", OUT_OK), ("shop_street/斗虫用品店门口", "看斗虫用品店的虫", OUT_OK)])
v.add("weekly", "shop_street/斗虫用品店门口", "看大家斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND)
v.add("weekly", "misake/惊蛰宫庭院", "在庭院看斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND, repaired=["ruin_09"])
v.at_home("玩纸卡")

# ===== 餐馆一家（餐馆后屋，商店街）：11:00～23:00，周二休 =====
# 2026-11-12 村民生活改造（主管批，暂定）：晚上像居酒屋，开到 23:00。庄吾 15:00～17:00 回后屋歇（结衣顶灶台），
# 佳乃周三、周六牌局 18:00～20:30、周五唱歌 19:00～21:00 时结衣顶柜台；庄吾、佳乃 7:00 起 24:00 睡，结衣 23:00 睡。
v = Villager("花井庄吾", "room_restaurant", h(7), h(24), rest=SHOP_REST["restaurant"], tier=3, bed="家里")
v.job("room_restaurant/灶台后", "做菜", h(10), h(15))
v.add("routine", v.home, "听旧球赛转播", h(15), h(17), work=True)
v.add("routine", "room_restaurant/灶台后", "做菜", h(17), h(23), work=True)
v.add("routine", "shiomi_harbor/码头", "去港口挑鱼", h(8), h(9, 30), work=True, weekdays=[3])
v.add("routine", "shop_street/广场", "散步", h(8, 30), h(9, 45), work=True, weekdays=[0, 2, 4, 5, 6], weather=OUT_OK)  # 进后厨前在广场走走（周四去港口挑鱼）（2026-11-16 商店街上午有人：新玩家进村第一眼不是空街，只用各人原有的活动挪时段、地点或轮换顺序）
v.add("rest", "shop_street/广场", "散步", h(10), h(12), work=False, weather=OUT_OK)
v.add("rest", v.home, "听旧球赛转播", h(14), h(17), work=False)
v.add("rest", "shiomi_harbor/鱼具摊", "找庄吉聊鱼", h(14), h(16), work=False, weather=OUT_OK)
v.at_home("听旧球赛转播")

v = Villager("花井佳乃", "room_restaurant", h(7), h(24), rest=SHOP_REST["restaurant"], tier=2, favorites=["蟋蟀", "瓢虫"], bed="家里")
v.job("room_restaurant/柜台后", "招呼客人", h(11), h(23))
v.add("weekly", "room_katayama/牌桌", "打牌", h(18), h(20, 30), weekdays=[2, 5])
v.add("weekly", "room_restaurant/背对座5", "和文枝唱歌", h(19), h(21), weekdays=[4])
v.add("rest", "room_carpenter/柜台前", "找文枝聊天", h(14), h(16), work=False)
v.at_home("摆纸牌")

v = Villager("花井结衣", "room_restaurant", h(6, 30), h(23), rest=SHOP_REST["restaurant"], spouse="home", tier=2, favorites=["蜜蜂", "瓢虫"], bed="家里")
v.job("room_restaurant/灶台后", "备餐", h(10), h(22))
# 早来晚走，换班时柜台不空（2026-11-15 系统-18、地图-13 两边都修过，合并取两边都覆盖的时段）
v.add("weekly", "room_restaurant/柜台后", "替佳乃招呼客人", h(17, 45), h(21), weekdays=[2, 5])
v.add("weekly", "room_restaurant/柜台后", "替佳乃招呼客人", h(18, 45), h(21, 20), weekdays=[4])
v.add("rest", v.home, "画小菜单", h(9), h(12), work=False)
v.at_home("试做新菜", place="room_restaurant/灶台前")
v.add("rest", "room_smithy/柜台前", "找铃音聊手工", h(14), h(16), work=False)
v.add("weekly", "shop_street/广场", "和晴人散步", h(18), h(19), weekdays=[1], weather=OUT_OK, single=[N("松原晴人"), N("花井结衣")])

v = Villager("花井悠", "room_restaurant", h(6, 30), h(22), rest=[5, 6], tier=4, favorites=["蟋蟀", "灶马"], bed="家里")
student(v, [("room_restaurant/餐桌", "在店里帮忙", None), ("sakurazaka/公园", "和叶太玩", OUT_OK)], saturday_park=False, snowball=False)
v.add("rest", "room_restaurant/餐桌", "在店里帮忙", h(10), h(12), weekdays=[5])
v.add("weekly", "room_restaurant/餐桌", "在店里端菜", h(18), h(20), weekdays=[4, 5, 6])
v.at_home("画菜单小图")
v.add("weekly", "room_katayama/牌桌", "去片山家玩桌游", h(14), h(16), weekdays=[6])

# ===== 诊所家庭（诊所后屋，樱坂）：诊所 9:00～16:00，周日休（开发定（用户 2026-11-09 授权）） =====
v = Villager("水泽修吾", "room_clinic", h(6), h(22), rest=[6], tier=3)
v.job("room_clinic/诊室", "看诊", h(8, 45), h(16))
v.lunch()
v.add("rest", "sakurazaka/公园", "散步", h(10), h(12), work=False, weather=OUT_OK)
# 村民生活改造：喜欢听风声、收集普通石子；周一、三、日饭后和奈绪在公园散步（冬天改去餐馆吃热的）；周日下午去河边捡石子
v.at_home("整理石子")
v.hobby("furinkoji/河边洗布处", "捡石子、听风声", h(13), h(16), work=False, weather=OUT_OK)
v.add("weekly", "sakurazaka/公园", "饭后散步", h(19), h(20, 30), weekdays=[0, 2, 6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "room_restaurant/座位1", "吃热乎的关东煮", h(18, 30), h(19, 30), weekdays=[0, 2], seasons=["winter"])

v = Villager("水泽奈绪", "room_clinic", h(6), h(22), rest=[6], tier=2)
v.job("room_clinic/柜台后", "诊所登记", h(9), h(16))
v.lunch(h(12, 30), h(13))
v.add("rest", "room_kashiwagi/家里", "找美纪学新东西", h(14), h(16), work=False)
# 村民生活改造：在家练打节拍的小乐器（原件“想从零练一种打节拍的小乐器”）；周四晚上去柏木家跟美纪学
v.at_home("练打节拍的小乐器")
v.add("weekly", "room_kashiwagi/家里", "跟美纪学打节拍", h(19), h(20, 30), weekdays=[5])  # 周六：周四晚上柏木一家在公园看星星
v.add("weekly", "sakurazaka/公园", "饭后散步", h(19), h(20, 30), weekdays=[0, 2, 6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "room_restaurant/座位2", "吃热乎的关东煮", h(18, 30), h(19, 30), weekdays=[0, 2], seasons=["winter"])

v = Villager("水泽透", "room_clinic", h(6, 30), h(22), rest=SHOP_REST["repair"], spouse="work", tier=4, favorites=["金龟子", "蟋蟀"])
v.job("room_repair/柜台后", "修电器", h(9, 45), h(17))
v.add("rest", "room_boat/船架前", "和岩男聊修复", h(10), h(12), work=False)
# 村民生活改造：宅家，喜欢旧广播和机械结构；周三下班一个人去餐馆吃晚饭
v.at_home("拆旧收音机")
v.add("weekly", "room_restaurant/吧台座4", "一个人吃晚饭", h(18, 30), h(19, 30), weekdays=[2])

# ===== 教师家庭（柏木家，樱坂）：学校周一到周五 =====
v = Villager("柏木信彦", "room_kashiwagi", h(6), h(22), rest=[5, 6], tier=3)
v.job("room_school/讲台", "上课", h(7, 45), h(15, 30))
v.add("rest", "sakurazaka/公园", "散步", h(10), h(12), weekdays=[5], weather=OUT_OK)
# 村民生活改造（2026-11-12）：喜欢拼结构小模型、观察天气；周二、四一家在公园看星星，周四留下和史郎看到 21:00
v.at_home("拼结构小模型")
v.add("weekly", "sakurazaka/公园", "一家人看星星", h(18, 30), h(19, 40), weekdays=[1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "sakurazaka/公园", "和史郎看星", h(19, 40), h(21), weekdays=[3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "sakurazaka/公园", "看冬天的星星", h(19), h(19, 30), weekdays=[3], weather=SUN, seasons=["winter"])

v = Villager("柏木美纪", "room_kashiwagi", h(6), h(22), rest=[5, 6], tier=2)
v.job("room_school/讲台旁", "上课", h(7, 45), h(15, 30))
v.add("weekly", "room_katayama/家里", "和辰夫排纸偶戏", h(14), h(16), weekdays=[5])
# 村民生活改造：会讲故事、喜欢节奏乐器；一家看星星时讲星星的故事；周六晚上教奈绪打节拍
v.at_home("练节奏乐器")
v.add("weekly", "sakurazaka/公园", "讲星星的故事", h(18, 30), h(19, 40), weekdays=[1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "room_kashiwagi/家里", "教奈绪打节拍", h(19), h(20, 30), weekdays=[5])

v = Villager("柏木纱穗", "room_kashiwagi", h(6, 30), h(22), rest=[5, 6], spouse="home", tier=2)
v.job("room_school/教室后面", "协助校务", h(8), h(15))
# 下班直接去杂货店（2026-11-07 走路变慢后，先回家再去来不及）
v.add("weekly", "room_grocery/柜台前", "订教具", h(15), h(16, 30), weekdays=[1])
# 村民生活改造：喜欢纸上游戏和谜题；周六下午找莉央玩谜题，周日晚上和铃音在广场散步
v.at_home("编谜题")
v.hobby("room_grocery/柜台前", "找莉央玩谜题", h(14), h(16), weekdays=[5])
v.add("weekly", "shop_street/广场", "和铃音散步", h(19), h(20, 30), weekdays=[6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("柏木铃", "room_kashiwagi", h(6, 30), h(20), rest=[5, 6], tier=1, favorites=["瓢虫", "萤火虫"])
student(v, [("sakurazaka/公园", "和桃玩", OUT_OK), ("sakurazaka/公园", "和叶太玩", OUT_OK)])
v.at_home("用纸片搭小世界")
v.add("weekly", "sakurazaka/公园", "跟家里人看星星", h(18, 30), h(19, 40), weekdays=[1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

# ===== 铁匠铺家庭（铁匠铺后屋，商店街）：9:00～16:00，周日休 =====
v = Villager("黑川源藏", "room_smithy", h(5, 30), h(21), rest=SHOP_REST["smithy"], tier=7, favorites=["独角仙", "金龟子"])
v.job("room_smithy/炉子前", "打铁", h(8), h(16))
v.lunch()
v.add("rest", "room_carpenter/工作台前", "和哲夫看木料", h(14), h(16), work=False)
# 村民生活改造：周一、四收工和哲夫去餐馆喝一杯；在家磨工具
v.at_home("磨工具")
v.add("weekly", "room_restaurant/吧台座3", "收工喝一杯", h(18), h(19, 45), weekdays=[0, 3])

v = Villager("黑川铃音", "room_smithy", h(6, 30), h(22), rest=SHOP_REST["smithy"], spouse="work", tier=5, favorites=["跳蛛", "金龟子"])
v.job("room_smithy/柜台后", "看店", h(8, 45), h(16))
v.lunch()
v.add("rest", "room_dyework/染缸前", "和沙耶商量配件", h(10), h(12), work=False)
# 村民生活改造：文静，在家做小饰品；周日晚上和纱穗在广场散步
v.at_home("做小饰品")
v.add("weekly", "shop_street/广场", "和纱穗散步", h(19), h(20, 30), weekdays=[6], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("片桐岳", "room_smithy", h(5, 30), h(21), rest=SHOP_REST["smithy"], spouse="work", tier=5, favorites=["独角仙", "跳蛛"])
v.job("room_smithy/炉子前", "跟师傅打铁", h(8), h(16))
v.add("routine", "room_smithy/柜台后", "替铃音看店", h(11, 55), h(12, 30), work=True)  # 提前 5 分钟到，同杂货店（2026-11-11）
v.add("rest", "room_carpenter/工作台前", "和真帆聊手艺", h(14), h(16), work=False)
v.at_home("摆弄机械小玩具")

# ===== 木匠家庭（木工坊后屋，商店街）：8:00～17:00，周四休 =====
v = Villager("森田哲夫", "room_carpenter", h(6), h(22), rest=SHOP_REST["carpenter"], tier=3)
v.job("room_carpenter/工作台前", "做木工", h(8), h(17))
v.lunch()
v.add("rest", "shiomi_harbor/修船屋门口", "去修船屋看木料", h(10), h(12), work=False, weather=OUT_WORK)
# 村民生活改造：寡言，在家做不卖的小木玩具；周一、四收工和源藏去餐馆喝一杯
v.at_home("做小木玩具")
v.add("weekly", "room_restaurant/吧台座4", "收工喝一杯", h(18), h(19, 45), weekdays=[0, 3])

v = Villager("森田文枝", "room_carpenter", h(6), h(22), rest=SHOP_REST["carpenter"], tier=2)
v.job("room_carpenter/柜台后", "看店", h(7, 45), h(17))
v.lunch()
v.add("weekly", "room_restaurant/背对座4", "和佳乃唱歌", h(19), h(21), weekdays=[4])
v.add("rest", "room_nomura/家里", "找美穗聊天", h(17), h(18), work=False)
# 村民生活改造：喜欢搭配颜色；休息日（周四）下午去染织工坊看颜色
v.at_home("配颜色")
v.hobby("room_dyework/柜台前", "看染布的颜色", h(14), h(16), work=False)

v = Villager("森田真帆", "room_carpenter", h(6, 30), h(22), rest=SHOP_REST["carpenter"], spouse="home", tier=5, favorites=["金龟子", "蟋蟀"])
v.job("room_carpenter/工作台前", "修木器", h(8), h(17))
v.add("routine", "room_carpenter/柜台后", "替文枝看店", h(11, 55), h(12, 30), work=True)  # 提前 5 分钟到，同杂货店（2026-11-11）
v.add("rest", "furinkoji/共用水井", "和桃聊动物", h(15), h(16), work=False, weather=OUT_OK)
v.at_home("拼装小物")
v.add("weekly", "shop_street/广场", "和姑娘们聊天", h(19), h(21), weekdays=[2, 5], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

# ===== 海边渔家（滨野家，汐见港） =====
# 村民生活改造（2026-11-12，主管批）：滨野家周日休息（渔具摊周日不开）；6:00 从家出门（游戏里保证）
v = Villager("滨野庄吉", "room_hamano", h(4, 30), h(20, 30), rest=[6], tier=3, favorites=["蟋蟀", "灶马"])
v.add("routine", "shiomi_harbor/鱼具摊后", "看渔具摊", h(5, 30), h(18), weather=OUT_WORK, work=True)  # 5:30 出门，6:00 开摊时人已到（2026-11-15 系统-05）
v.add("routine", "room_hamano/家里", "补网", h(6), h(18), weather=BAD, work=True)
v.add("weekly", "sea_slope/看海的长椅", "和宗平看海聊天", h(18), h(19), weekdays=[1, 4], weather=OUT_OK)
v.add("weekly", "sea_slope/看海的长椅", "和宗平看海聊天", h(19), h(19, 30), weekdays=[1], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.at_home("修浮子、打绳结")
v.add("rest", "shiomi_harbor/鱼具摊", "和岩男聊天", h(14), h(17), work=False, weather=OUT_WORK)
v.add("weekly", "shiomi_harbor/码头", "带小凪看海、讲古", h(19), h(19, 40), weekdays=[0, 2], weather=OUT_OK, seasons=["summer"])
v.work = ("shiomi_harbor/鱼具摊后", h(6), h(18))

v = Villager("滨野凑", "room_hamano", h(4, 30), h(20, 30), rest=[6], spouse="work", tier=6, favorites=["灶马", "蟋蟀"])
v.add("routine", "shiomi_harbor/码头", "准备出海", h(6), h(6, 20), weather=SUN, work=True)  # 6:00 从家走到码头再出海（看得见他出门）
v.add("routine", "offmap/海上", "出海", h(6, 20), h(11), weather=SUN, work=True)
v.add("routine", "shiomi_harbor/码头", "卸鱼", h(11), h(13), weather=SUN, work=True)
v.add("routine", "room_boat/船架前", "帮修船屋干活", h(13), h(16), weather=SUN, rot=[0, 2], work=True)
v.add("routine", "shiomi_harbor/鱼具摊后", "在渔具摊帮忙", h(13), h(16), weather=SUN, rot=[1, 2], work=True)
v.add("routine", "shiomi_harbor/滨野家门口", "在家门口补网", h(6), h(16), weather=WIND + ["fog"], work=True)
v.add("routine", "room_hamano/家里", "补网", h(6), h(16), weather=BAD, work=True)
v.add("rest", "shiomi_harbor/码头", "和浦田实聊天", h(17), h(20), weather=OUT_WORK)
# 村民生活改造：慢性子，喜欢纸上旅行图、桌面小游戏、冷点心；周日下午去潮音滩走走
v.at_home("画纸上旅行图")
v.hobby("shionone_beach/潮池", "在海边走走", h(14), h(16), work=False, weather=OUT_OK)
v.work = ("shiomi_harbor/码头", h(11), h(16))

v = Villager("滨野小凪", "room_hamano", h(6, 30), h(20), rest=[5, 6], tier=1, favorites=["灶马", "瓢虫"])
student(v, [("shionone_beach/潮池", "在潮池看小鱼", SUN), ("sakurazaka/公园", "和铃、桃玩", OUT_OK)])
v.add("weekly", "room_boat/船架前", "和实聊叶子", h(10), h(11), weekdays=[5])
v.at_home("画贝壳")
v.add("weekly", "shiomi_harbor/码头", "跟外公看海", h(19), h(19, 40), weekdays=[0, 2], weather=OUT_OK, seasons=["summer"])

# ===== 护林员家庭（护林员小屋，蝉时雨森林） =====
v = Villager("早濑诚一", "room_forester", h(5), h(21), rest=[6], tier=6, favorites=["独角仙", "金龟子", "萤火虫"])
for k, spot in enumerate(["cicada_forest/古树下", "cicada_forest/萤火虫溪湾", "cicada_forest/苗圃"]):
    r = v.job(spot, "巡山", h(6, 30), h(16), weather=OUT_WORK, rot=[k, 3])
v.work = ("cicada_forest/古树下", h(6, 30), h(16))
v.add("weather", "room_forester/记录桌前", "整理巡山记录", h(6, 30), h(16), work=True, weather=BAD)
v.lunch(h(12), h(13))
v.add("unlock", "cedar_forest/林中池", "巡到千年杉林", h(9), h(15), work=True, rot=[2, 3], unlocked=["cedar_forest"], weather=OUT_WORK)
# 村民生活改造：古板、喜欢木笛和辨叶；周日下午和梓去云隐温泉
v.at_home("吹木笛、辨叶子")
soak(v, "rest", "room_onsen_men/男汤·5", h(13), h(15, 30), work=False, weather=OUT_OK + WIND)

v = Villager("早濑梓", "room_forester", h(6), h(22), rest=[6], tier=4, favorites=["萤火虫", "瓢虫"])
v.job("cicada_forest/苗圃", "照看苗圃", h(8), h(16), weather=OUT_WORK)
v.add("weather", "room_forester/记录桌前", "整理种源记录", h(8), h(16), work=True, weather=BAD)
v.lunch(h(12), h(13))
v.add("season", "bamboo_grove/竹林深处的笋地", "上山采种", h(9), h(12), work=True, seasons=["spring", "autumn"], rot=[0, 3], weather=OUT_WORK)
v.at_home("试奇怪的配色")
soak(v, "rest", "room_onsen_women/女汤·6", h(13), h(15, 30), work=False, weather=OUT_OK + WIND)

# 树家在蝉时雨森林，上学路远（村民不穿玩家的农场）：6:00 起，放学直接回林子
v = Villager("早濑树", "room_forester", h(6), h(22), rest=[5, 6], tier=6, favorites=["独角仙", "蟋蟀", "灶马"])
student(v, [("cicada_forest/古树下", "听林子的声音", OUT_WORK)], saturday_park=False, snowball=False)
v.add("weekly", "shop_street/斗虫用品店门口", "看大家斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND)
v.add("weekly", "misake/惊蛰宫庭院", "在庭院斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND, repaired=["ruin_09"])
v.add("weekly", "cicada_forest/古树下", "和小澄一起看林子", h(14), h(16), weekdays=[5], weather=OUT_OK)
v.at_home("记天气、画小地图")
v.add("rest", "cloud_onsen/足汤·1", "泡足汤", h(13), h(15, 30), work=False, weather=OUT_OK + WIND)  # 未成年只泡足汤（用户 11-12 定）

# ===== 农户家庭（牧场主屋，田所牧场）：牧场柜台 9:00～16:00，周五休 =====
# 村民生活改造（2026-11-12，主管批）：仁、日和周五休（和牧场柜台一起）；6:00 从家出门（游戏里保证）
v = Villager("田所仁", "room_ranch", h(5), h(21), rest=SHOP_REST["ranch"], tier=4)
v.add("routine", "tadokoro_ranch/田里", "下地干活", h(6), h(12), weather=OUT_WORK, work=True)
v.add("routine", "tadokoro_ranch/田里", "下地干活", h(13), h(17), weather=OUT_WORK, work=True)
v.add("weather", "room_ranch/分拣台前", "在屋里整理农具", h(6), h(17), weather=BAD, work=True)
v.at_home("摆弄计量工具")
v.add("weekly", "tadokoro_ranch/畜舍门口", "和澄江乘凉看星星", h(19), h(20), weekdays=[1, 3, 6], weather=OUT_OK, seasons=["summer", "autumn"])
v.work = ("tadokoro_ranch/田里", h(6), h(17))

v = Villager("田所澄江", "room_ranch", h(5), h(21), rest=SHOP_REST["ranch"], tier=2, favorites=["蟋蟀", "瓢虫"])
v.add("routine", "tadokoro_ranch/畜舍门口", "喂家畜", h(6), h(8, 45))
v.job("room_ranch/柜台后", "看牧场柜台", h(8, 45), h(16))
v.lunch()
v.add("routine", "tadokoro_ranch/畜舍门口", "收拾畜舍", h(16), h(17))
v.add("rest", "room_grocery/柜台前", "找纪子聊广播故事", h(14), h(16), work=False)
v.at_home("听恋爱广播故事")  # 宅家：喜欢追轻松的恋爱广播故事
v.add("weekly", "tadokoro_ranch/畜舍门口", "和仁乘凉看星星", h(19), h(20), weekdays=[1, 3, 6], weather=OUT_OK, seasons=["summer", "autumn"])

v = Villager("田所日和", "room_ranch", h(6, 30), h(22), rest=SHOP_REST["ranch"], spouse="home", tier=9, favorites=["独角仙", "金龟子", "跳蛛"])
v.add("routine", "tadokoro_ranch/田里", "帮家里干农活", h(7), h(12), weather=OUT_WORK, work=True)
v.add("routine", "room_ranch/柜台后", "替澄江看柜台", h(11, 45), h(12, 30), weekdays=[0, 1, 2, 3, 5, 6])  # 从田里走回来要几分钟，提前一刻钟收工（2026-11-11）
v.add("routine", "tadokoro_ranch/田里", "帮家里干农活", h(13), h(16), weather=OUT_WORK, rot=[0, 2], work=True)
v.add("routine", "tadokoro_ranch/畜舍门口", "照看家畜", h(13), h(16), weather=OUT_WORK, rot=[1, 2], work=True)
v.add("season", "tadokoro_ranch/田里", "帮家里收割", h(13), h(16), seasons=["autumn"], weather=OUT_WORK, work=True)
v.add("weekly", "shop_street/广场", "和律交换观察", h(8, 30), h(10, 30), weekdays=[5], weather=OUT_OK)
v.add("weekly", "shop_street/斗虫用品店门口", "看大家斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND)
v.add("weekly", "misake/惊蛰宫庭院", "在庭院斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND, repaired=["ruin_09"])
v.work = ("tadokoro_ranch/田里", h(7), h(16))
# 村民生活改造：热爱斗虫；在家喂养斗虫，休息日下午去斗虫用品店看新货（周四、六夜场统一加）
v.at_home("喂养斗虫")
v.hobby("room_bug_shop/柜台前", "去斗虫用品店看新货", h(13), h(15), work=False)

# ===== 染织工坊姐妹（织部染织工坊，风铃巷）：10:00～16:00，周日休 =====
v = Villager("织部沙耶", "room_dyework", h(6, 30), h(22), rest=SHOP_REST["dyework"], spouse="work", tier=4, favorites=["蜜蜂", "萤火虫"])
v.job("room_dyework/染缸前", "染布", h(9, 45), h(16))
v.add("routine", "furinkoji/河边洗布处", "洗布", h(14), h(15), work=True, weather=OUT_WORK, rot=[0, 2])
v.lunch()
v.add("season", "bamboo_grove/竹林深处的笋地", "采染料植物", h(7, 15), h(9), seasons=["spring", "autumn"], rot=[1, 3], weather=OUT_WORK)
v.add("weekly", "furinkoji/河边洗布处", "和律说话", h(17), h(18), weekdays=[2], weather=OUT_WORK, single=[N("织部沙耶"), N("南条律")])
# 村民生活改造：享受生活，喜欢酸味果物、鲜亮配色；周四晚上去餐馆喝梅酒；周日下午去云隐温泉
# （泡汤在汤屋里分男汤女汤，用户 11-12 定；户外池子太烫不泡）
v.at_home("看颜色样")
v.add("weekly", "room_restaurant/座位3", "喝梅酒", h(19), h(20, 30), weekdays=[3])
soak(v, "rest", "room_onsen_women/女汤·5", h(13), h(16, 30), hobby=True, work=False, weather=OUT_OK + WIND)

# 村民生活改造（主管批）：杏周一休息（神社朝仓三人和杏轮流休）
v = Villager("织部杏", "room_dyework", h(6, 30), h(22), rest=[0], tier=4, favorites=["萤火虫", "灶马"])
v.job("misake/拜殿前", "打扫拜殿", h(8), h(17), weather=OUT_WORK, rot=[0, 2])
v.add("routine", "room_shrine_office/柜台后", "社务所值班", h(8), h(17), work=True, rot=[1, 2])
v.add("weather", "room_shrine_office/办公桌", "帮社务所的忙", h(8), h(17), work=True, weather=BAD, rot=[0, 2])
v.lunch(h(12), h(13), place="room_shrine_office/办公桌", rot=[0, 2])
v.lunch(h(12), h(13), place="room_shrine_office/柜台后", rot=[1, 2])
v.add("weekly", "room_shrine_office/柜台后", "替千夏看柜台", h(8), h(17), work=True, weekdays=[1])
# 喜欢收集包装上的怪措辞；休息日下午去杂货店看包装；周三、六晚上和姑娘们在广场
v.at_home("抄包装上的怪话")
v.hobby("room_grocery/店里", "看包装上的字", h(14), h(16), work=False)
v.add("weekly", "shop_street/广场", "和姑娘们聊天", h(19), h(21), weekdays=[2, 5], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

# ===== 青年合租屋（风铃巷） =====
v = Villager("橘悠真", "room_shared", h(6, 30), h(22), rest=[6], spouse="work", tier=5, favorites=["蜜蜂", "蟋蟀"])
v.job("room_post/柜台后", "收发包裹", h(9), h(12))
v.add("routine", "room_restaurant/餐桌", "吃午饭", h(12), h(13), work=True)
v.add("routine", "bus_stop/巴士站牌", "去终点站接驳", h(13), h(15), work=True)
v.add("routine", "room_post/柜台后", "收发包裹", h(15), h(17), work=True)
v.add("rest", "shop_street/广场", "和晴人闲聊", h(17), h(19), weather=OUT_OK, rot=[0, 2])
# 村民生活改造：中二冒险派，喜欢明信片、路上的新发现；周二、四晚上在广场闲聊，周日上午走一条没走过的路，周日晚上在餐馆吃
v.at_home("整理明信片")
v.add("weekly", "shop_street/广场", "晚上在广场闲聊", h(19), h(21, 30), weekdays=[1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.hobby("jizo_path/路边地藏", "走一条没走过的路", h(9), h(12), work=False, weather=OUT_OK)
v.add("weekly", "room_restaurant/吧台座3", "在餐馆吃晚饭", h(18), h(19), weekdays=[6])

v = Villager("榊怜司", "room_shared", h(7, 30), h(25), rest=SHOP_REST["bug_shop"], spouse="work", tier=10, favorites=["独角仙", "跳蛛", "原蜚蠊"])
v.job("room_bug_shop/柜台后", "看斗虫用品店", h(9, 45), h(18))
# 开门前整理器材（2026-11-11：原来 12:30～13:00 在营业时间里去工作台，这半小时柜台没人、买不了东西）
v.add("routine", "room_bug_shop/工作台前", "整理器材", h(9, 15), h(9, 45), work=True)
v.add("rest", "room_katayama/家里", "和辰夫排纸偶戏", h(14), h(17), work=False)
v.at_home("做纸偶、玩游戏")  # 宅家、夜猫子（村民生活改造：1:00 睡）
# 周五晚上原来“去餐馆和佳乃说笑”并进周五小聚（村民生活改造 2026-11-12，后面统一加）

# ===== 退休夫妻（片山家，风铃巷） =====
v = Villager("片山辰夫", "room_katayama", h(5, 30), h(21), tier=3, favorites=["蟋蟀", "灶马"])
# 散步和春枝错开：辰夫单日（轮换第 0 档）在商店街广场散步，春枝双日；辰夫双日 10:00 后本来就在广场坐坐
elder(v, ["shop_street/广场", "furinkoji/地藏小祠"], [("room_clinic/柜台前", "去诊所"), ("shop_street/广场", "在广场坐坐")], [("room_katayama/家里", "做纸偶道具")])
v.add("weekly", "room_katayama/家里", "和怜司排纸偶戏", h(14), h(17), weekdays=[0])
v.add("weekly", "room_katayama/家里", "和美纪排纸偶戏", h(14), h(16), weekdays=[5])
v.at_home("琢磨模仿的段子")
v.add("weekly", "furinkoji/共用水井", "给孩子们演纸偶", h(19), h(19, 45), weekdays=[6], weather=OUT_OK, seasons=["summer", "autumn"])

v = Villager("片山文", "room_katayama", h(7, 30), h(24), tier=8, favorites=["独角仙", "金龟子", "蟋蟀"])
v.add("routine", "furinkoji/共用水井", "散步", h(8, 30), h(10), weather=OUT_OK)
v.add("routine", "room_clinic/柜台前", "去诊所", h(10), h(12), rot=[0, 2], weather=OUT_OK + WIND)
v.add("routine", "room_grocery/店里", "去杂货店", h(10), h(12), rot=[1, 2], weather=OUT_OK + WIND)
v.add("routine", "shop_street/广场", "在长椅上看人下棋", h(14), h(17), weather=OUT_OK)
v.add("weekly", "room_katayama/牌桌", "打牌", h(18), h(20, 30), weekdays=[2, 5])  # 2026-11-12 改到 20:30 散：春枝 21:00 睡
v.add("weekly", "room_katayama/家里", "和航讨论游戏", h(15), h(16, 30), weekdays=[1])
v.add("weekly", "shop_street/斗虫用品店门口", "看大家斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND)
v.add("weekly", "misake/惊蛰宫庭院", "在庭院看斗虫", h(16), h(18), weekdays=[6], weather=OUT_OK + WIND, repaired=["ruin_09"])
# 村民生活改造：夜猫子、爱牌局和棋；周日下午在牌桌和悠、航下棋，周日晚上去餐馆喝一杯跟人抬杠
v.at_home("摆牌局", place="room_katayama/牌桌")
v.add("weekly", "room_katayama/牌桌", "和悠、航下棋", h(14), h(16), weekdays=[6])
v.add("weekly", "room_restaurant/吧台座2", "喝一杯、跟人抬杠", h(20), h(22), weekdays=[6])

# ===== 研究工作住处（樱坂） =====
v = Villager("佐伯史郎", "room_research", h(7, 30), h(25), rest=[6], tier=8, favorites=["原蜚蠊", "琥珀蚁", "古马陆", "三叶虫"])
v.job("room_research/研究桌前", "整理标本", h(10), h(16))
v.add("routine", "hinata_slope/捕虫草地", "观察虫子", h(10), h(13), work=True, rot=[0, 2], weather=OUT_WORK)
v.add("weekly", "misake/祭坛·试炼之窟入口", "调查惊蛰宫废墟", h(13), h(16), weekdays=[2])
v.add("weekly", "room_school/讲台", "给学生讲虫", h(10), h(11), weekdays=[3])
v.add("stage", "misake/宝物殿前", "在宝物殿看古物", h(14), h(16), weekdays=[1, 4], repaired=["ruin_08"])
v.add("unlock", "star_crater/看星石", "夜里看星", h(20), h(23), rot=[0, 7], unlocked=["star_crater"], weather=SUN)
# 村民生活改造：夜猫子，喜欢记录普通观察、整理旧资料
v.at_home("整理旧资料")
v.add("weekly", "sakurazaka/公园", "看星星、看趋光的虫", h(20), h(23, 30), weekdays=[1, 3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "sakurazaka/公园", "看冬天的星星", h(20), h(21), weekdays=[1], weather=SUN, seasons=["winter"])
v.add("weekly", "room_restaurant/座位5", "在餐馆吃晚饭", h(18, 30), h(19, 30), weekdays=[6])
# 流萤村博物馆馆长（主管 2026-11-13 派；博物馆系统归虫子会话 docs/gameplay/博物馆.md，室内图 museum_1f 归地图会话）。
# 开馆 10:00～17:00、周一闭馆（暂定：设计里没定开馆时间，按馆长作息定），开馆时段站一楼服务台；休息日从周日改到周一，周末玩家照常能来。
# 和原来日常冲突的照这样挪：周三下午调查惊蛰宫废墟挪到周一（休息日）下午；周四上午给学生讲虫挪到开馆前 9:00～9:45；
# 工作日上午去捕虫草地停掉（夜里在公园看虫照旧）；修好宝物殿后去看古物停掉（古物搬进了博物馆）。节日照节日安排（行程自动让给节日）。
# 博物馆地图（museum_1f）合进来以前不排，生成的数据不变。
if (LAYOUTS / "museum_1f.json").exists():
    v.rest = [0]
    v.job("museum_1f/服务台", "看博物馆服务台", h(10), h(17), weekdays=[1, 2, 3, 4, 5, 6])
    v.add("weekly", "museum_1f/服务台", "看博物馆服务台", h(10), h(17), weekdays=[1, 2, 3, 4, 5, 6])
    v.add("weekly", "room_school/讲台", "给学生讲虫", h(9), h(9, 45), weekdays=[3])
    v.add("weekly", "misake/祭坛·试炼之窟入口", "调查惊蛰宫废墟", h(13), h(16), weekdays=[0])

v = Villager("南条律", "room_research", h(7, 30), h(25, 30), rest=[6], spouse="work", tier=7, favorites=["琥珀蚁", "跳蛛", "萤火虫"])
v.job("room_research/研究桌前", "整理观察记录", h(10), h(16))
v.add("routine", "hinata_slope/捕虫草地", "观察虫子", h(10), h(13), work=True, rot=[1, 2], weather=OUT_WORK)
v.add("weekly", "shop_street/广场", "和日和交换观察", h(8, 30), h(10, 30), weekdays=[5], weather=OUT_OK)
v.add("weekly", "furinkoji/河边洗布处", "和沙耶说话", h(17), h(18), weekdays=[2], weather=OUT_WORK, single=[N("织部沙耶"), N("南条律")])
v.add("stage", "misake/宝物殿前", "在宝物殿看古物", h(14), h(16), weekdays=[1, 4], repaired=["ruin_08"])
# 村民生活改造：研究狂、夜猫子；周一、三夜里去捕虫草地观察（夏天到 0:30，走回家 45 分钟）；周日和史郎在餐馆吃晚饭
v.at_home("整理标签")
v.hobby("hinata_slope/捕虫草地", "夜里观察虫子", h(20), h(22), weekdays=[0, 2], weather=OUT_OK, seasons=["spring", "autumn"])
v.hobby("hinata_slope/捕虫草地", "夜里观察虫子", h(20), h(24, 30), weekdays=[0, 2], weather=OUT_OK, seasons=["summer"])
v.add("weekly", "room_restaurant/座位6", "在餐馆吃晚饭", h(18, 30), h(19, 30), weekdays=[6])

# ===== 海边修船屋（汐见港） =====
# 村民生活改造（主管批）：浦田两人周日休息
v = Villager("浦田岩男", "room_boat", h(5, 30), h(21), rest=[6], tier=6, favorites=["灶马", "金龟子"], bed="家里")
v.job("room_boat/船架前", "修船", h(7), h(17))
v.lunch(h(12), h(13))
v.at_home("用木屑拼图案")
v.add("weekly", "shiomi_harbor/鱼具摊", "和庄吉聊天", h(14), h(17), weekdays=[6], weather=OUT_WORK)
v.add("unlock", "mirror_lake/小船码头", "划船去天镜湖", h(9), h(12), weekdays=[6], unlocked=["mirror_lake"], weather=SUN)

v = Villager("浦田实", "room_boat", h(6), h(22), rest=[6], tier=5, favorites=["瓢虫", "灶马"], bed="家里")
v.job("room_boat/船架前", "帮叔叔修船", h(7), h(12))
v.add("routine", "shiomi_harbor/码头", "搬运木料", h(13), h(16), rot=[0, 2], weather=OUT_WORK, work=True)
v.add("routine", "room_boat/船架前", "修补小船", h(13), h(16), rot=[1, 2], work=True)
v.add("rest", "shiomi_harbor/码头", "和凑聊天", h(17), h(20), weather=OUT_WORK)
v.at_home("照看盆栽")
v.hobby("shiomi_harbor/修船屋门口", "看盆栽的新叶", h(14), h(16), work=False, weather=OUT_OK)
v.add("weekly", "tadokoro_ranch/田里", "和田所仁聊种植", h(9, 30), h(11), weekdays=[6], weather=OUT_WORK)

# ===== 商店街兄妹合住（高桥家） =====
v = Villager("高桥由纪", "room_takahashi", h(6), h(22), rest=[6], tier=3)
v.job("room_shrine_office/办公桌", "整理物资和名单", h(7, 45), h(16, 30))
v.add("weekly", "room_saegusa/家里", "和航对记录", h(15), h(16), weekdays=[6])
# 村民生活改造：和哥哥一起做晚饭（原件“与兄长一起准备普通晚饭”）；在家拼纸模型
v.at_home("拼纸模型")
v.add("rest", "room_takahashi/灶台前", "和哥哥做晚饭", h(17, 30), h(18, 30))

# 村民生活改造（2026-11-12，主管批）：周日休息；夜猫子，24:00 睡；周一、周三晚上去餐馆慢慢喝（周五小聚、周六斗虫夜场在后面统一加）
v = Villager("高桥修", "room_takahashi", h(7, 30), h(24), rest=[6], tier=5, favorites=["蟋蟀", "金龟子"])
# 零工三处轮换，集会所门口（户外）排在第一档（2026-11-16 商店街上午有人：新玩家进村第一眼不是空街，只用各人原有的活动挪时段、地点或轮换顺序）
v.add("routine", "room_grocery/门边", "帮杂货店搬货", h(9), h(12), rot=[1, 3], work=True)
v.add("routine", "shiomi_harbor/码头", "在港口打零工", h(9), h(12), rot=[2, 3], weather=OUT_WORK, work=True)
v.add("routine", "shop_street/集会所门口", "帮集会所干杂活", h(9), h(12), rot=[0, 3], weather=OUT_WORK, work=True)
v.add("routine", "room_takahashi/家里", "做家务", h(13), h(17), work=True)
v.at_home("做模型")
v.add("rest", "room_takahashi/灶台前", "和由纪做晚饭", h(17, 30), h(18, 30))
v.add("weekly", "room_restaurant/吧台座1", "在餐馆慢慢喝", h(19, 30), h(22), weekdays=[0, 2])

# ===== 山麓采药家庭（三枝家，日向坡） =====
v = Villager("三枝登志", "room_saegusa", h(5, 30), h(21), tier=3, favorites=["蜜蜂", "瓢虫"])
v.add("routine", "hinata_slope/药草坡", "采草药", h(8), h(11), weather=OUT_WORK)
v.add("routine", "hinata_slope/三枝家门口", "晒花草", h(11), h(15), weather=SUN)
v.add("routine", "room_saegusa/家里", "分草药", h(8), h(15), weather=BAD)
v.add("stage", "misake/惊蛰宫拜殿前", "去惊蛰宫参拜", h(9), h(11), weekdays=[6], repaired=["ruin_03"], weather=OUT_OK + WIND)
# 村民生活改造：喜欢分辨草木气味、晒干花、吃甜点；夏秋晚上和航在家门口乘凉（春天的团子茶摊等出图）
v.at_home("整理干花")
v.add("weekly", "hinata_slope/三枝家门口", "在家门口乘凉", h(19), h(20), weekdays=[0, 2, 4], weather=OUT_OK, seasons=["summer", "autumn"])

v = Villager("三枝航", "room_saegusa", h(7, 30), h(23), rest=[5, 6], tier=5, favorites=["蟋蟀", "灶马"])
v.job("room_saegusa/家里", "做远程账务", h(9), h(17))
v.add("weekly", "room_grocery/店里", "替家里跑腿", h(15), h(16, 30), weekdays=[0, 3])
v.add("weekly", "room_katayama/家里", "和片山文讨论游戏", h(14, 30), h(15, 45), weekdays=[1])
# 村民生活改造：喜欢棋局、精细纸盒；夏秋晚上陪姨母在家门口乘凉；周日下午去片山家和文下棋
v.at_home("做精细纸盒")
v.add("weekly", "hinata_slope/三枝家门口", "陪姨母乘凉", h(19), h(20), weekdays=[0, 2, 4], weather=OUT_OK, seasons=["summer", "autumn"])
v.add("weekly", "room_katayama/牌桌", "和片山文下棋", h(14), h(16), weekdays=[6])

# ===== 普通居民家庭（野村家，风铃巷） =====
v = Villager("野村圭介", "room_nomura", h(6), h(22), rest=[6], tier=4)
v.job("shop_street/广场", "巡查道路", h(8), h(11), weather=OUT_WORK)  # 每天先巡出门就到的商店街（2026-11-16 商店街上午有人：新玩家进村第一眼不是空街，只用各人原有的活动挪时段、地点或轮换顺序）
for k, spot in enumerate(["bus_stop/回车场", "jizo_path/路边地藏", "sea_slope/看海的长椅"]):
    v.job(spot, "巡查道路", h(11), h(16, 30), weather=OUT_WORK, rot=[k, 3])
v.work = ("bus_stop/回车场", h(8), h(16, 30))
v.add("weather", "room_post/办公桌", "整理维修单", h(8), h(16, 30), work=True, weather=BAD)
# 带饭在巡查的路上吃（2026-11-07 走路变慢后，中午回家吃饭路上就要一小时）
# 村民生活改造：寡言，喜欢做小风车；周一、三晚上一家在井边乘凉；周日下午带桃去公园
v.at_home("做小风车")
v.add("weekly", "furinkoji/共用水井", "一家人乘凉", h(19), h(20, 45), weekdays=[0, 2], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("rest", "sakurazaka/公园", "带桃去公园", h(14), h(16), work=False, weather=OUT_OK)

v = Villager("野村美穗", "room_nomura", h(6), h(22), rest=[6], tier=2)
# 美穗住风铃巷，去田所牧场路远（绕过玩家农场）：打包的活 9:30～15:00
v.job("room_ranch/分拣台前", "给农产品打包", h(9, 30), h(15), weekdays=[0, 1, 2, 3, 4])
v.add("routine", "shop_street/早市后", "在早市帮各家打包", h(7, 45), h(14), weekdays=[5], flags=["saturday_market"])
v.at_home("整理家里的照片")
v.add("weekly", "furinkoji/共用水井", "一家人乘凉", h(19), h(20, 45), weekdays=[0, 2], weather=OUT_OK, seasons=["spring", "summer", "autumn"])

v = Villager("野村桃", "room_nomura", h(6, 30), h(20), rest=[5, 6], tier=1, favorites=["瓢虫", "蜜蜂"])
student(v, [("sakurazaka/公园", "和铃玩", OUT_OK), ("furinkoji/共用水井", "在井边玩", OUT_OK)])
v.add("weekly", "furinkoji/共用水井", "和真帆聊动物", h(15), h(16), weekdays=[3], weather=OUT_OK)
v.at_home("画动物")
v.add("weekly", "furinkoji/共用水井", "跟家里人乘凉", h(19), h(19, 40), weekdays=[0, 2], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.add("weekly", "sakurazaka/公园", "跟爸爸去公园", h(14), h(16), weekdays=[6], weather=OUT_OK)

# ===== 测绘员住所（久野家，风铃巷） =====
v = Villager("久野朔", "room_kuno", h(7, 30), h(23, 30), rest=[6], spouse="work", tier=6, favorites=["蟋蟀", "金龟子"])
v.job("kyokyoku_trail/观景点", "测绘山道", h(10), h(16), weather=OUT_WORK, rot=[0, 3])
v.add("routine", "bamboo_grove/湖边空地", "测绘竹林", h(8, 30), h(16), work=True, weather=OUT_WORK, rot=[1, 3])
v.add("routine", "room_kuno/家里", "整理地图", h(8, 30), h(16), work=True, rot=[2, 3])
v.add("unlock", "aoba_gorge/吊桥", "测绘青叶峡", h(9), h(15), work=True, rot=[0, 3], unlocked=["aoba_gorge"], weather=OUT_WORK)
v.add("unlock", "mirror_lake/钓台", "测绘天镜湖", h(9), h(15), work=True, rot=[2, 3], unlocked=["mirror_lake"], weather=OUT_WORK)
# 村民生活改造：独居、寡言自由，喜欢天光；周一、三去餐馆吃晚饭，周四夜里在河边看星，周日一早去观景点看天光
v.at_home("摆压纸的石头")
v.add("weekly", "room_restaurant/座位9", "吃晚饭", h(18, 30), h(19, 30), weekdays=[0, 2])
v.add("weekly", "furinkoji/河边洗布处", "一个人看星星", h(20), h(23), weekdays=[3], weather=OUT_OK, seasons=["spring", "summer", "autumn"])
v.hobby("kyokyoku_trail/观景点", "看清早的天光", h(6), h(9), work=False, weather=OUT_OK)

assert len(ALL) == 56, len(ALL)
# ---------------------------------------------------------------- 村民生活改造（2026-11-12，主管批，暂定）：大家一起的活动
# 每周五晚上在花井餐馆小聚：每人一个固定座位（桌子后面 12 个、吧台座 4 个，其余在餐桌一带）；
# 住得远、年纪大的雨雪天不来（天气写 OUT_OK + WIND 的那几位），别人下雨也来。文枝本来就周五在餐桌和佳乃唱歌，不另加。
FRIDAY_PARTY = [("藤野宗平", "座位1", h(19), h(20, 30), True), ("朝仓正臣", "座位2", h(19), h(20, 30), True),
                ("藤野春枝", "座位3", h(19), h(20, 30), True), ("松原恒介", "座位4", h(19), h(21), False),
                ("森田哲夫", "座位5", h(19), h(21), False), ("黑川源藏", "座位6", h(18, 30), h(20), True),
                ("松原莉央", "座位7", h(19), h(21), False), ("柏木纱穗", "座位8", h(19), h(21), False),
                ("森田真帆", "座位9", h(19), h(21), False), ("黑川铃音", "座位10", h(19), h(21), False),
                ("片桐岳", "座位11", h(18, 30), h(20), False), ("水泽透", "座位12", h(19), h(21), False),
                ("高桥修", "吧台座1", h(19), h(22), False), ("高桥由纪", "吧台座2", h(19), h(21), False),
                ("榊怜司", "吧台座3", h(19), h(21), False), ("橘悠真", "吧台座4", h(19), h(21), False),
                ("野村美穗", "背对座1", h(19), h(21), False), ("织部杏", "背对座2", h(19), h(21), False),
                ("织部沙耶", "背对座3", h(19), h(21), False), ("片山辰夫", "背对座4", h(19, 30), h(20, 30), True)]  # 原来站餐桌，被挤到座位3和春枝重叠（地图-23）
for name, seat, frm, to, fair_only in FRIDAY_PARTY:
    ALL[N(name)].add("weekly", f"room_restaurant/{seat}", "周五小聚", frm, to, weekdays=[4], weather=(OUT_OK + WIND) if fair_only else None)
# 斗虫夜场（斗虫会话 11-12 答复）：周四、周六 19:00～21:00，斗虫馆 21:00 关门。怜司在店里主持；
# 别人春夏秋晴雾大风天站在用品店门口围观，雨雪天和冬天进店里（斗虫馆的观众席等室内图）。
DUEL_NIGHT = [("片山文", [3], h(19), h(21)), ("田所日和", [3, 5], h(19), h(20, 30)), ("片桐岳", [3], h(19), h(20, 30)),
              ("橘悠真", [5], h(19), h(21)), ("高桥修", [5], h(19), h(21)), ("早濑梓", [5], h(19), h(20)),
              ("早濑树", [5], h(19), h(20)), ("松原恒介", [5], h(19), h(19, 45)), ("松原叶太", [5], h(19), h(19, 45))]
ALL[N("榊怜司")].add("weekly", "room_bug_shop/店里", "主持斗虫夜场", h(19), h(21), weekdays=[3, 5])
for name, days, frm, to in DUEL_NIGHT:
    v = ALL[N(name)]
    v.add("weekly", "room_bug_shop/店里", "看斗虫夜场", frm, to, weekdays=days)
    v.add("weekly", "shop_street/斗虫用品店门口", "看斗虫夜场", frm, to, weekdays=days, weather=OUT_OK + WIND, seasons=["spring", "summer", "autumn"])
# 住得远的周六下午看完斗虫不回家，先在餐馆吃晚饭再看夜场
for name, seat in [("田所日和", "座位7"), ("早濑梓", "座位8"), ("早濑树", "座位9")]:
    ALL[N(name)].add("weekly", f"room_restaurant/{seat}", "在餐馆吃晚饭", h(18), h(19), weekdays=[5])
# 三枝航的“工作时”是替家里去商店街跑腿（远程工作在家里做，算在家），见 docs/gameplay/日常对白补充/三枝航.md 开头
ALL[N("三枝航")].work_places.add("room_grocery/店里")
# 惊蛰宫修好 4 处起（本殿、回廊）：每天上午轮流有一两位老人去参拜（设计稿第八节，暂定）
for k, name in enumerate(["藤野宗平", "藤野春枝", "三枝登志", "片山辰夫", "片山文"]):
    ALL[N(name)].add("stage", "misake/惊蛰宫拜殿前", "去惊蛰宫参拜", h(10), h(11, 30), repairs=[4, 99], rot=[k, 5], weather=OUT_OK + WIND)
# 普通结局后（惊蛰宫 11 处修完，设计稿第八节，2026-11-07 主线，暂定）：两社都有日常参拜（上午老人去惊蛰宫照上一条，
# 傍晚轮流几位下班的人去两边上香）；小澄下午在庭院迎客；宗平工作日下午多和老友在樱坂公园下棋（原件：村长逐渐释然）。
for k, name in enumerate(["柏木信彦", "水泽修吾", "黑川源藏", "早濑诚一", "滨野庄吉", "片桐岳", "田所仁"]):
    ALL[N(name)].add("stage", "misake/惊蛰宫拜殿前" if k % 2 == 0 else "misake/拜殿前", "傍晚去神社上香", h(17, 30), h(18, 30), repairs=[11, 99], rot=[k, 7], weather=OUT_OK + WIND)
ALL[N("久世小澄")].add("stage", "misake/惊蛰宫庭院", "在庭院迎客", h(13), h(16), repairs=[11, 99])
for name in ["藤野宗平", "片山辰夫"]:
    ALL[N(name)].add("stage", "sakurazaka/公园", "在公园下棋", h(14), h(16, 30), repairs=[11, 99], weekdays=[0, 1, 2, 3, 4], weather=OUT_OK)
# 三年生活评价那天（第 4 年春 1 日）上午宗平到你的农场（过场在会话里演），之后回村务所。
ALL[N("藤野宗平")].add("stage", "farm/院子", "到农场做三年评价", h(8), h(10), flags=["evaluation_day"])
# 《风物志的最后一页》那天傍晚，全村到商店街广场（过场里写的那一幕）。
for pid in ALL:
    ALL[pid].add("date", "shop_street/广场", "来广场写风物志的最后一页", h(17), h(19), flags=["last_page"])
# 夏天傍晚河边、海边人多（开发定（用户 2026-11-09 授权））：几个年轻人周六去潮音滩乘凉，早濑一家周日去萤火虫溪湾看萤火虫
for name in ["松原晴人", "橘悠真", "森田真帆", "水泽透"]:
    ALL[N(name)].add("season", "shionone_beach/潮池", "傍晚去海边乘凉", h(18, 30), h(20), seasons=["summer"], weekdays=[5], weather=SUN)
for name in ["早濑诚一", "早濑梓", "早濑树"]:
    ALL[N(name)].add("season", "cicada_forest/萤火虫溪湾", "看萤火虫", h(19), h(20, 30), seasons=["summer"], weekdays=[6], weather=OUT_OK)
# 冬天户外时间缩短，18:00 前大多回家（设计稿第六节）：傍晚在外面闲逛的规则冬天只到 18:00
for v in ALL.values():
    for r in list(v.rules):
        q = r.get("if", {})
        outdoor = q.get("weather") in (OUT_OK, OUT_WORK, OUT_OK + WIND)
        if r["id"][:4] in ("rest", "week") and outdoor and r["to"] > h(18) and "seasons" not in q and not P(r["place"]).startswith("room_"):
            q["seasons"] = ["spring", "summer", "autumn"]
            r["if"] = q
            if r["from"] < h(18):
                v.add("rest" if r["id"].startswith("rest") else "weekly", r["place"], r["act"], r["from"], h(18), **dict(q, seasons=["winter"]))

# ---------------------------------------------------------------- 交往中、婚后（用户 2026-11-07：一起做）
# 恋人每周两个傍晚 18:00～21:00 在村里固定地方等玩家（餐馆、樱坂公园、商店街广场轮换，坏天气都改在餐馆）。
DATE_SPOTS = ["room_restaurant/餐桌", "sakurazaka/公园", "shop_street/广场"]
candidates = [p["id"] for p in PEOPLE if p["marriage_candidate"]]
for i, pid in enumerate(candidates):
    v = ALL[pid]
    assert v.spouse in ("work", "home"), v.name
    days = [i % 7, (i + 3) % 7]
    for j, day in enumerate(days):
        spot = DATE_SPOTS[(i + j) % 3]
        v.add("date", spot, "等你约会", h(18), h(21), weekdays=[day], rel=["dating", "engaged"],
              **({} if spot.startswith("room_") else {"weather": OUT_OK}))
        if not spot.startswith("room_"):
            v.add("date", DATE_SPOTS[0], "等你约会", h(18), h(21), weekdays=[day], rel=["dating", "engaged"], weather=BAD + WIND)
    # 婚后工作时段：开发定（用户 2026-11-09 授权）。保留全部日常工作段、天气轮换和职业下班时刻。
    v.add("married", "home/家里", "在家", 0, 1560, rel=["married"])
    if v.spouse == "home":
        v.add("married", "farm/院子", "在农场帮忙", h(8), h(17), rel=["married"], weather=OUT_OK)
    else:
        work_rules = [r for r in v.rules if not r["id"].startswith("married") and
                      (r.get("if", {}).get("work") is True or r["id"].startswith("routine"))]
        for r in sorted(work_rules, key=lambda r: r["p"]):
            cond = dict(r.get("if", {}), rel=["married"], work=True)
            place = "home/家里" if r["place"] in (v.home, v.bed) else r["place"]
            v.add("married", place, r["act"], r["from"], r["to"], **cond)
    v.add("married", "home/家里", "睡觉", v.sleep_at, 1560, rel=["married"])

# 2026-11-19：风物馆并入博物馆。轮值时间暂定，周二留给花火祭到 22:00，
# 周三留给舟宴和百鬼夜行；律是夜猫子，能在花火祭后读书。
for name, weekday, start, end in [
    ("佐伯史郎", 0, h(19), h(20, 30)), ("南条律", 1, h(22, 45), h(23, 45)),
    ("片山辰夫", 3, h(19), h(20)), ("柏木美纪", 4, h(19), h(20, 30)),
    ("久野朔", 5, h(19), h(20, 30)),
]:
    v = ALL[N(name)]
    v.add("reading", v.home, "看书", start, end, weekdays=[weekday])
    if v.spouse:
        v.add("reading", "home/家里", "看书", start, end, weekdays=[weekday], rel=["married"])
    if "museum_1f" in POINTS:
        v.add("reading", "museum_1f/长椅旁", "看书", start, end, weekdays=[weekday], flags=["museum_built"])

# ---------------------------------------------------------------- 屋子开门时间（照星露谷：各家不一样，锁门后进不去）
ROOMS = {
    # 住家：早上开门、晚上锁门（开发定（用户 2026-11-09 授权））
    "room_asakura": (h(8), h(20)), "room_kuze": (h(8), h(19)), "room_mayor": (h(8), h(20)), "room_kashiwagi": (h(8), h(20)),
    "room_hamano": (h(7), h(19)), "room_forester": (h(8), h(19)), "room_shared": (h(9), h(22)), "room_katayama": (h(8), h(21)),
    "room_research": (h(10), h(23)), "room_boat": (h(7), h(18)), "room_takahashi": (h(9), h(21)), "room_saegusa": (h(8), h(19)),
    "room_nomura": (h(8), h(20)), "room_kuno": (h(9), h(20)),
    # 前店后住：开门、锁门和店的营业时间一样（2026-11-11 主管定，玩家体验报告第 7 条：原来 8 点开门、9 点才营业，进去要干等）；
    # 营业时间照 runtime/economy_rules.gd 的 SHOPS（杂货店 9–17、铁匠铺 9–16、木工坊 8–17、牧场 9–16、花井餐馆 11–23（2026-11-12 起）、神社授与所 9–17），改那边要一起改这里。
    # 花井餐馆、神社授与所 2026-11-12 接进游戏（农牧会话），门跟着改成营业时间（餐馆原来 9–22，社务所原来 8–17）。
    "room_grocery": (h(9), h(17)), "room_restaurant": (h(11), h(23)), "room_smithy": (h(9), h(16)), "room_carpenter": (h(8), h(17)),
    "room_ranch": (h(9), h(16)), "room_dyework": (h(9), h(19)), "room_clinic": (h(8, 30), h(19)),
    # 只有店面、上班的地方：休息日锁着
    # 斗虫用品店后屋是斗虫馆（runtime/dojo_config.gd：周二到周日 13:00～21:00，周六擂台赛 18:00～21:00），门开到 21:00，
    # 不然 18:00 以后玩家进不去斗虫馆（2026-11-12 斗虫会话指出）；柜台买东西照旧 10:00～18:00（economy_rules.gd 的 ahu_insect_shop）
    "room_bug_shop": (h(10), h(21)), "room_repair": (h(10), h(17)), "room_school": (h(7, 30), h(16)), "room_office": (h(8, 30), h(17)),
    "room_post": (h(9), h(17)), "room_shrine_office": (h(9), h(17)), "room_hall": (h(9), h(21)),
}
ROOM_CLOSED = {"room_bug_shop": SHOP_REST["bug_shop"], "room_repair": SHOP_REST["repair"], "room_school": [5, 6],
               "room_office": [6], "room_post": [6]}
FESTIVAL_LOCKED = ["room_bug_shop", "room_repair", "room_school", "room_office", "room_post"]
ROOM_HOUSEHOLD = {
    "room_asakura": "home.spring_shrine", "room_kuze": "home.insect_shrine", "room_mayor": "home.mayor", "room_grocery": "home.grocery",
    "room_restaurant": "home.restaurant", "room_clinic": "home.clinic", "room_kashiwagi": "home.teacher", "room_smithy": "home.smith",
    "room_carpenter": "home.carpenter", "room_hamano": "home.fisher", "room_forester": "home.forester", "room_ranch": "home.farmer",
    "room_dyework": "home.dyework", "room_shared": "home.shared_youth", "room_katayama": "home.retired", "room_research": "home.research",
    "room_boat": "home.boat_repair", "room_takahashi": "home.shrine_clerk", "room_saegusa": "home.herbal", "room_nomura": "home.residents",
    "room_kuno": "home.surveyor",
}
assert sorted(ROOM_HOUSEHOLD.values()) == sorted(HOUSEHOLDS)
for pid, v in ALL.items():
    hid = next(p["household_id"] for p in PEOPLE if p["id"] == pid)
    assert ROOM_HOUSEHOLD[v.room] == hid, (v.name, v.room, hid)

# ---------------------------------------------------------------- 店铺：营业时间店主站柜台后面，玩家在柜台前买（用户 2026-11-06）
SHOPS = {
    "mira_grocery": ("松原杂货店", "room_grocery", ["松原恒介", "松原纪子"], SHOP_REST["grocery"], False),
    "laotie_blacksmith": ("黑川铁匠铺", "room_smithy", ["黑川铃音", "片桐岳"], SHOP_REST["smithy"], False),
    "ahu_insect_shop": ("斗虫用品店", "room_bug_shop", ["榊怜司"], SHOP_REST["bug_shop"], False),
    "azhu_workshop": ("森田木工坊", "room_carpenter", ["森田文枝", "森田真帆"], SHOP_REST["carpenter"], False),
    "suhe_ranch": ("田所牧场", "room_ranch", ["田所澄江", "田所日和"], SHOP_REST["ranch"], False),
    # 2026-11-11 主管定接进来（农牧检查报告第一节第 1 条）：花井餐馆卖只在店里点的菜和饮料（佳乃招呼客人，周二、五傍晚结衣替她），
    # 清源神社授与所卖护身符（2026-11-15 起千夏、杏隔天轮流看柜台、互相顶休息日，下雨下雪天直央也来帮忙）。
    "hanai_restaurant": ("花井餐馆", "room_restaurant", ["花井佳乃", "花井结衣"], SHOP_REST["restaurant"], False),
    "shrine": ("清源神社授与所", "room_shrine_office", ["朝仓千夏", "织部杏", "朝仓直央"], [], False),
}
shops = {}
for sid, (name, room, keepers, closed, weather) in SHOPS.items():
    shops[sid] = {"name": name, "area": room, "position": list(PLACES[P(f"{room}/柜台前")]["at"]),
                  "keeper_place": P(f"{room}/柜台后"), "keepers": [N(k) for k in keepers], "closed_weekdays": closed, "weather_closed": weather}
# 室外的摊：店主站在摊前；渔具摊雨、雪、雷雨、冰雹天不出摊（大风、雾天照开）；早市只开周六
shops["laozhou_fishing"] = {"name": "滨野渔具摊", "area": "shiomi_harbor", "position": list(PLACES[P("shiomi_harbor/鱼具摊")]["at"]),
                            "keeper_place": P("shiomi_harbor/鱼具摊后"), "keepers": [N("滨野庄吉")], "closed_weekdays": [6], "weather_closed": True, "open_weather": OUT_WORK}  # 周日休（村民生活改造 2026-11-12）
shops["saturday_market"] = {"name": "周六早市", "area": "shop_street", "position": list(PLACES[P("shop_street/早市")]["at"]),
                            "keeper_place": P("shop_street/早市后"), "keepers": [N("野村美穗")], "closed_weekdays": [0, 1, 2, 3, 4, 6], "weather_closed": False}
# 店主的规则里要真的有“站柜台”
for sid, s in shops.items():
    assert any(r["place"] == s["keeper_place"] for k in s["keepers"] for r in ALL[k].rules), sid

# ---------------------------------------------------------------- 节日（10 场，全员到场站固定位置；用户 2026-11-06、11-07）
FIESTA_ORDER = []
for hid in HOUSEHOLDS:
    FIESTA_ORDER += [p["id"] for p in PEOPLE if p["household_id"] == hid]


def stand(venues, hosts=()):
    """venues：[(地点编号, 人数比例)]；主持人站中间，其余按户排开（同户的站一起）。返回 {人: [图, x, y]}。"""
    order = [N(x) for x in hosts] + [pid for pid in FIESTA_ORDER if pid not in [N(x) for x in hosts]]
    total = sum(share for _, share in venues)
    out, start = {}, 0
    for i, (key, share) in enumerate(venues):
        count = len(order) - start if i == len(venues) - 1 else round(len(order) * share / total)
        group = order[start:start + count]
        start += count
        area = PLACES[P(key)]["area"]
        px, py = PLACES[key]["at"]
        cells = festival_cells(area, int(px // TILE), int(py // TILE), len(group))
        for pid, (x, y) in zip(group, cells):
            # 每人固定一点小偏移（不出所在的格子），不站成整整齐齐的行列（2026-11-09）
            j = zlib.crc32((key + pid).encode("utf-8"))
            out[pid] = [area, (x + 0.5) * TILE + (j % 11) - 5, (y + 0.5) * TILE + (j // 11 % 7) - 3]
    return out


def festival_cells(area, cx, cy, n, sparse=True):
    """从会场中心往外挑站位。2026-11-09 改成两格一人、隔行错开（原来隔一格斜排，56 人挤成菱形方阵、名字叠成一片）；挤不下的会场退回原来的排法。"""
    w, hgt, rows, walk = GRIDS[area]
    avoid = set()
    for y in range(hgt):
        for x in range(w):
            if rows[y][x] == "o":
                avoid |= {(x, y), (x, y - 1), (x, y + 1)}

    def keep(x, y):
        if sparse:
            return (y - cy) % 2 == 0 and (x - cx + (y - cy) // 2) % 2 == 0
        return (x + y) % 2 == (cx + cy) % 2

    seen, todo, cells = {(cx, cy)}, [(cx, cy)], []
    while todo and len(cells) < n:
        x, y = todo.pop(0)
        if rows[y][x] in walk and (x, y) not in avoid and keep(x, y):
            cells.append((x, y))
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in seen and 0 <= nx < w and 0 <= ny < hgt and rows[ny][nx] in walk:
                seen.add((nx, ny))
                todo.append((nx, ny))
    if len(cells) < n and sparse:
        return festival_cells(area, cx, cy, n, False)
    assert len(cells) == n, (area, cx, cy, n, len(cells))
    return cells


def venue_label(venues):
    """预告信里写的会场名（2026-11-10，开发定·暂定）：一般写地图名；御岳里分清源神社和惊蛰宫，两边都有就都写。"""
    names = []
    for place, _ in venues:
        area = PLACES[P(place)]["area"]
        name = "惊蛰宫" if "惊蛰宫" in place else "清源神社" if area == "misake" else AREA_NAMES[area]
        if name not in names:
            names.append(name)
    return "和".join(names)


def phase(frm, to, venues, hosts=()):
    return {"from": frm, "to": to, "venue": venue_label(venues), "center": PLACES[P(venues[0][0])]["area"] and [PLACES[venues[0][0]]["area"]] + PLACES[venues[0][0]]["at"],
            "positions": stand(venues, hosts), "_venues": venues, "_hosts": list(hosts)}


MAYOR, PRIEST = ["藤野宗平"], ["朝仓正臣"]
FESTIVALS = {
    "festival.spring_circus": {"name": "春巡回马戏团", "season": "spring", "day": 8,
                               "phases": [phase(h(10), h(18), [("bus_stop/马戏团空地", 1)], MAYOR)]},
    "festival.spring_stamp_rally": {"name": "春山巡游盖章赛", "season": "spring", "day": 19,
                                    "phases": [phase(h(9), h(15), [("shop_street/广场", 1)], MAYOR + ["田所日和", "朝仓千夏", "早濑树", "松原晴人", "橘悠真"])]},
    "festival.summer_insect_tournament": {"name": "夏斗虫大会", "season": "summer", "day": 6, "game": "bug_cup",
                                          "phases": [phase(h(9), h(17), [("shop_street/广场", 1)], MAYOR + ["榊怜司"])],
                                          "variants": [{"if": {"repairs": [11, 99]}, "phases": [phase(h(9), h(17), [("misake/惊蛰宫庭院", 1)], MAYOR + ["榊怜司"])]}]},
    "festival.spring_water_fireworks": {"name": "泉水花火祭", "season": "summer", "day": 16,
                                        "phases": [phase(h(17), h(22), [("misake/花火观赏草坪（神社）", 1)], PRIEST)],
                                        "variants": [{"if": {"repairs": [11, 99]}, "phases": [phase(h(17), h(22), [("misake/花火观赏草坪（神社）", 1), ("misake/花火观赏草坪（惊蛰宫）", 1)], PRIEST)]}]},
    "festival.sea_boat_banquet": {"name": "海上舟宴", "season": "summer", "day": 24,
                                  "phases": [phase(h(15), h(20), [("shiomi_harbor/舟宴", 1)], ["滨野庄吉"])]},
    "festival.autumn_harvest": {"name": "秋丰收祭", "season": "autumn", "day": 8, "game": "harvest",
                                "phases": [phase(h(9), h(17), [("shop_street/节日用地", 1)], MAYOR)]},
    "festival.autumn_fishing": {"name": "秋钓鱼大会", "season": "autumn", "day": 16,
                                "phases": [phase(h(9), h(17), [("shiomi_harbor/码头", 1)], ["滨野庄吉"])],
                                "variants": [{"if": {"unlocked": ["mirror_lake"]}, "phases": [phase(h(9), h(17), [("mirror_lake/钓台", 1)], ["滨野庄吉"])]}]},
    "festival.autumn_night_parade": {"name": "百鬼夜行祭", "season": "autumn", "day": 24,
                                     "phases": [phase(h(18), h(19), [("shop_street/广场", 1)], PRIEST),
                                                phase(h(19), h(22), [("bamboo_grove/湖边空地", 1)], PRIEST)]},
    "festival.winter_craft_exhibition": {"name": "冬物产与工艺展", "season": "winter", "day": 14,
                                         "phases": [phase(h(10), h(18), [("room_hall/大厅", 1)], MAYOR)]},
    "festival.year_end_prayer": {"name": "岁末祈福祭", "season": "winter", "day": 28,
                                 "phases": [phase(h(17), h(22), [("misake/拜殿前", 1)], PRIEST)],
                                 "variants": [{"if": {"repairs": [11, 99]}, "phases": [phase(h(17), h(22), [("misake/拜殿前", 1), ("misake/惊蛰宫拜殿前", 1)], PRIEST)]}]},
}

# 不按日历办的节日（2026-11-07 主线，docs/gameplay/主线设计.md）：惊蛰宫 11 处修完的第二天办一次两社联合祭典，全员在两边拜殿前。
SPECIAL_FESTIVALS = {
    "festival.joint_festival": {"name": "两社联合祭典", "season": "", "day": 0, "once": True,
                                "phases": [phase(h(9), h(18), [("misake/拜殿前", 1), ("misake/惊蛰宫拜殿前", 1)], MAYOR + PRIEST)]},
}

# ---------------------------------------------------------------- 关系表（设计稿第二节，每条有原文出处）
SRC = "docs/gameplay/村民日程设计.md 第二节（摘自 docs/design_source/npc_v4_1 的人物关系）"
RELATIONS = []


def rel(kind, names, note, source=SRC, provisional=False):
    RELATIONS.append({"kind": kind, "people": [N(x) for x in names], "note": note, "source": source, **({"provisional": True} if provisional else {})})


for hid in HOUSEHOLDS:
    members = [p["id"] for p in PEOPLE if p["household_id"] == hid]
    RELATIONS.append({"kind": "family", "people": members, "note": next(x["name"] for x in ROSTER["households"] if x["id"] == hid), "source": "config/npc_roster.json 户表"})
for place, names in [("清源神社", ["朝仓正臣", "朝仓直央", "朝仓千夏", "织部杏", "高桥由纪"]), ("惊蛰宫", ["久世守一", "久世小澄"]), ("诊所", ["水泽修吾", "水泽奈绪"]),
                     ("学校", ["柏木信彦", "柏木美纪", "柏木纱穗"]), ("研究", ["佐伯史郎", "南条律"]), ("杂货店", ["松原恒介", "松原纪子", "松原晴人", "松原莉央"]),
                     ("餐馆", ["花井庄吾", "花井佳乃", "花井结衣", "花井悠"]), ("铁匠铺", ["黑川源藏", "黑川铃音", "片桐岳"]), ("木工", ["森田哲夫", "森田文枝", "森田真帆"]),
                     ("渔", ["滨野庄吉", "滨野凑"]), ("修船", ["浦田岩男", "浦田实"]), ("渔和修船长期合作", ["滨野庄吉", "浦田岩男"]),
                     ("山林", ["早濑诚一", "早濑梓"]), ("野外碰头", ["久野朔", "早濑诚一", "三枝登志"]), ("农牧", ["田所仁", "田所澄江", "田所日和"]),
                     ("农产品包装（暂定在田所牧场，用户 2026-11-07 定）", ["野村美穗", "田所澄江"]), ("公交道路", ["野村圭介", "橘悠真"]),
                     ("材料工艺来往", ["森田哲夫", "黑川源藏", "浦田岩男"]), ("谈修复", ["水泽透", "浦田岩男"]), ("配件合作", ["黑川铃音", "织部沙耶"])]:
    rel("colleague", names, place)
# 村民之间的非家人关系（2026-11-22 换成村民文本重写的新关系网，人设 V4.2 定稿后由 Gemini 排定，好感剧情、日常台词、信件都按它写）：
# reports/villager_rewrite_20261121/总纲/关系网.md，71 条里 66 条是朋友、搭档、老友、冤家一类，5 条可婚之间的好感进 config/npc_roster.json 的 romance_edges。旧关系（原件 V4.1 和 11-07 补的 8 对、3 对“有分歧”）作废。
NEW_REL_SRC = "reports/villager_rewrite_20261121/总纲/关系网.md"
for a, b, note in [("朝仓正臣", "久世守一", "同山老友"), ("朝仓正臣", "花井庄吾", "茶汤故交"), ("朝仓直央", "三枝航", "棋局损友"),
                   ("朝仓千夏", "织部杏", "同僚挚友"), ("久世守一", "滨野庄吉", "棋牌老友"), ("久世守一", "三枝登志", "山野故交"),
                   ("久世小澄", "织部沙耶", "静友知音"), ("久世小澄", "佐伯史郎", "听声同好"), ("藤野宗平", "松原恒介", "村务搭档"),
                   ("藤野宗平", "黑川源藏", "斗嘴老友"), ("藤野宗平", "高桥由纪", "共事搭档"), ("藤野春枝", "花井佳乃", "牌友闺蜜"),
                   ("藤野春枝", "片山文", "牌桌老友"), ("藤野春枝", "水泽奈绪", "玩伴姐妹淘"), ("松原恒介", "浦田岩男", "街坊老友"),
                   ("松原纪子", "柏木美纪", "歌牌对手"), ("松原纪子", "田所澄江", "供货好友"), ("松原晴人", "橘悠真", "接驳搭档"),
                   ("松原晴人", "森田真帆", "邻里玩伴"), ("松原莉央", "黑川铃音", "手作闺蜜"), ("松原叶太", "柏木铃", "玩伴冤家"),
                   ("松原叶太", "滨野小凪", "玩伴同伙"), ("松原叶太", "片山辰夫", "忘年戏友"), ("花井庄吾", "田所仁", "食材老友"),
                   ("花井庄吾", "森田哲夫", "街坊老友"), ("花井佳乃", "野村美穗", "倾诉好友"), ("花井结衣", "织部沙耶", "茶点知音"),
                   ("花井结衣", "早濑梓", "试味同好"), ("花井结衣", "柏木纱穗", "甜点好友"), ("花井悠", "早濑树", "同龄挚友"),
                   ("花井悠", "柏木信彦", "师生解惑"), ("花井悠", "片山文", "忘年棋友"), ("水泽修吾", "片山辰夫", "冷热搭档"),
                   ("水泽修吾", "早濑诚一", "医患损友"), ("水泽奈绪", "森田文枝", "配色玩伴"), ("水泽透", "榊怜司", "声响同好"),
                   ("水泽透", "野村圭介", "校时搭档"), ("柏木信彦", "高桥修", "慢节奏茶友"), ("柏木美纪", "织部杏", "接词搭档"),
                   ("柏木纱穗", "黑川铃音", "文静闺蜜"), ("柏木铃", "野村桃", "写生挚友"), ("柏木铃", "三枝登志", "集叶忘年交"),
                   ("黑川源藏", "森田哲夫", "手艺劲敌"), ("片桐岳", "田所日和", "热血挚友"), ("片桐岳", "浦田实", "干活好友"),
                   ("森田哲夫", "浦田岩男", "匠人同行"), ("森田文枝", "织部沙耶", "色彩知音"), ("森田真帆", "橘悠真", "奇想拍档"),
                   ("森田真帆", "高桥修", "省力委托人"), ("滨野庄吉", "田所仁", "海陆老友"), ("滨野凑", "早濑树", "忘年静友"),
                   ("滨野凑", "久野朔", "山海损友"), ("滨野凑", "浦田岩男", "港边熟人"), ("滨野小凪", "野村桃", "玩伴闺蜜"),
                   ("滨野小凪", "浦田实", "邻里忘年交"), ("早濑诚一", "久野朔", "山林同道"), ("早濑诚一", "野村圭介", "严谨同好"),
                   ("早濑梓", "野村桃", "苗圃忘年交"), ("早濑梓", "三枝登志", "草木同好"), ("早濑树", "南条律", "林间静友"),
                   ("田所澄江", "野村美穗", "分拣好友"), ("田所日和", "榊怜司", "欢喜冤家"), ("田所日和", "片山文", "斗虫忘年交"),
                   ("橘悠真", "野村圭介", "接驳搭档"), ("佐伯史郎", "久野朔", "探勘搭档"), ("高桥由纪", "三枝航", "账务公事友")]:
    rel("friend", [a, b], note, source=NEW_REL_SRC)
rel("children", ["松原叶太", "花井悠", "柏木铃", "早濑树", "滨野小凪", "野村桃"], "儿童朋友圈")
for e in ROSTER["romance_edges"]:
    RELATIONS.append({"kind": "romance_" + e["direction"], "people": [e["a"], e["b"]], "note": "新关系网的好感组", "source": "config/npc_roster.json romance_edges（" + NEW_REL_SRC + "）"})
# 邻居（住同一张图）、常客、师生同学：从地图和职业推出来
by_area = {}
for pid, v in ALL.items():
    by_area.setdefault(json.loads((LAYOUTS / f"{v.room}.json").read_text(encoding="utf-8"))["exits"][0]["to"], set()).add(next(p["household_id"] for p in PEOPLE if p["id"] == pid))
for area, hs in sorted(by_area.items()):
    if len(hs) > 1:
        RELATIONS.append({"kind": "neighbor", "people": [p["id"] for p in PEOPLE if p["household_id"] in hs], "note": AREA_NAMES[area], "source": "住同一张图"})
rel("regular", ["片山文", "田所日和", "松原叶太", "榊怜司"], "常去斗虫用品店", source="设计稿第二节“结构关系”")
rel("regular", ["滨野庄吉", "滨野凑", "浦田岩男"], "滨野家常去修船屋", source="设计稿第二节“结构关系”")
rel("school", ["柏木信彦", "柏木美纪", "柏木纱穗", "松原叶太", "柏木铃", "野村桃", "滨野小凪", "花井悠", "早濑树"], "师生、同学", source="设计稿第二节“结构关系”")

# ---------------------------------------------------------------- 心愿
# 文字照原件（标题、开口的话、完成时的话）。玩法按标题后半截分四种（2026-11-07，路线第 4 步）：
#   交物 give：原件写明要交东西的 6 个（黑川铃音）；要交什么、谢礼是什么见 wish_content.py（2026-11-09，开发定，用户 2026-11-09 授权）。
#   商量 talk：整理、小小试验、换个做法、听听意见、再试一次，和原件的互动、起名；在村民窗口里选一句回答就算。
#   （整理、小小试验原件目标是给建议、帮忙核对，11-09 定成交物，2026-11-11 主管定改回商量：台词和心愿信本来就在说建议。）
#   约定 meet：留个纪念、一起挑选、闲下来的约定；答应后第二天 16:00～18:00 在 meet 那个地方见（村民到时候会走过去）。
#   在家 home：家里的小角落、今晚的小事（婚后）；对方在家时陪着待一会儿。
# 非交物的三种在好感核心里写成 wish_talk / wish_meet / wish_home 各 1（会话核对过条件才算有）。
# needs 是几组候选（物品写名字，runtime/item_names.gd 读的时候按当前物品表换编号，取第一组找得全的）。
sys.path.insert(0, str(Path(__file__).resolve().parent))
import wish_content  # noqa: E402

WISH_SOURCE = json.loads((ROOT / "docs/design_source/npc_v4_1/all_npc_odd_heart_wishes_v4_1.json").read_text(encoding="utf-8"))
ITEMS_V2 = json.loads((ROOT / "config" / "items_v2.json").read_text(encoding="utf-8"))["items"]
V2_PRICE = {}
for _it in ITEMS_V2.values():
    V2_PRICE.setdefault(_it["name"], int(_it.get("price") or 0))


def item_groups(text, v2=True):
    """“名字×数、名字×数 / 名字×数” → [{名字: 数}, ...]；要交的东西至少一组的名字都在新物品总表里（谢礼不强求，换表后找不到就不给）。"""
    groups = []
    for part in text.split(" / "):
        g = {}
        for piece in part.split("、"):
            name, n = piece.strip().rsplit("×", 1)
            g[name] = g.get(name, 0) + int(n)
        groups.append(g)
    assert not v2 or any(all(n in V2_PRICE for n in g) for g in groups), ("新物品总表里没有", text)
    return groups


def groups_value(groups):
    """按新表售价算一组要求值多少（取第一组名字都在新表里的）。"""
    g = next(g for g in groups if all(n in V2_PRICE for n in g))
    return sum(V2_PRICE[n] * q for n, q in g.items())


WISH_KIND = {"整理": "talk", "小小试验": "talk", "换个做法": "talk", "听听意见": "talk", "再试一次": "talk",
             "留个纪念": "meet", "一起挑选": "meet", "闲下来的约定": "meet", "家里的小角落": "home", "今晚的小事": "home"}
PUBLIC_SPOT = {"shop_street": "shop_street/广场", "sakurazaka": "sakurazaka/公园", "furinkoji": "furinkoji/共用水井", "misake": "misake/拜殿前",
               "shiomi_harbor": "shiomi_harbor/码头", "hinata_slope": "hinata_slope/捕虫草地", "tadokoro_ranch": "tadokoro_ranch/田里",
               "cicada_forest": "cicada_forest/古树下"}
ROOM_AREA = {}
for f in sorted(LAYOUTS.glob("room_*.json")):
    d = json.loads(f.read_text(encoding="utf-8"))
    ROOM_AREA[d["id"]] = d["exits"][0]["to"]
WISHES = {}
for pack in WISH_SOURCE["characters"]:
    rows = {}
    pid = pack["npc_id"]
    for i, w in enumerate(sorted(pack["wishes"], key=lambda w: w["required_heart"])):
        star = int(w["required_heart"])
        offer = "".join(w["dialogue"]["offer"])
        suffix = w["title"].split("·")[1] if "·" in w["title"] else ""
        kind = "give" if w["goal"]["type"] == "item" else WISH_KIND.get(suffix, "talk")
        meet = ""
        if kind == "give":
            needs = item_groups(wish_content.GIVE[(ALL[pid].name, star)])
        else:
            needs = [{"wish_" + kind: 1}]
        if kind == "meet":
            meet = "shop_street/广场" if suffix == "一起挑选" else "sea_slope/看海的长椅" if suffix == "闲下来的约定" else PUBLIC_SPOT.get(ROOM_AREA.get(ALL[pid].room), "shop_street/广场")
            assert meet in PLACES, meet
        rows[str(star)] = {"title": w["title"], "text": f"{w['title']}——{offer}", "complete": "".join(w["dialogue"]["complete"]),
                           "kind": kind, "meet": meet, "needs": needs, "source": w["id"]}
    WISHES[pid] = rows
assert sum(len(v) for v in WISHES.values()) == 370 and sorted(WISHES) == sorted(ALL)
assert len(wish_content.GIVE) == sum(1 for v in WISHES.values() for r in v.values() if r["kind"] == "give"), "交物心愿和 wish_content.GIVE 对不上"
for pid, rows in WISHES.items():
    want = [1, 3, 5, 7, 9] + ([11, 13, 15, 17, 19] if ALL[pid].spouse else [])
    assert sorted(int(k) for k in rows) == want, (ALL[pid].name, sorted(rows))

# 2026-11-22 村民新稿（用户 2026-11-21 定旧稿作废、从零重写）：标题、正文、完成的话、类型、见面地点、要交的东西都换成新稿；
# 谢礼新稿写“沿用该槽”，仍按下面的规则（心级、所交东西售价、每户梯子、店主特殊谢礼）算。
NEW_WISHES = ROOT / "data" / "villager_text" / "wishes.json"  # 由 reports/villager_rewrite_20261121/正文/心愿/ 21 份合成
if True:
    for pid, pack in json.loads(NEW_WISHES.read_text(encoding="utf-8"))["people"].items():
        assert sorted(pack["wishes"]) == sorted(WISHES[pid]), (pid, "新稿心级和槽位对不上")
        for star, w in pack["wishes"].items():
            assert w["kind"] in ("give", "talk", "meet", "home"), (pid, star)
            if w["kind"] == "give":
                assert any(all(n in V2_PRICE for n in g) for g in w["needs"]), ("新物品总表里没有", pid, star, w["needs"])
            if w["kind"] == "meet":
                assert w["meet"] in PLACES, (pid, star, w["meet"])
            WISHES[pid][star] = {"title": w["title"], "text": f"{w['title']}——{''.join(w['text'])}", "complete": "".join(w["complete"]),
                                 "kind": w["kind"], "meet": w["meet"] if w["kind"] == "meet" else "", "needs": w["needs"], "source": w["source"]}

# ---------------------------------------------------------------- 生日、礼物喜好、心愿奖励（2026-11-07，原件没给，用户授权开发侧先定，都是暂定）
# 生日：一年 112 天里错开 10 场节日和春 1 日，每人一天；礼物喜好五档（最爱 2 样、喜欢 4 样、不喜欢 2 样、讨厌 1 样，其余普通），
# 最爱按身份挑，其余按编号固定挑，都从能送的东西里选（gift_policy：作物、水果、鱼、畜产品、木材纤维干草虫果冻蔬菜料理）。
# 心愿奖励（用户：先随便给点东西，以后再换）：100G + 50G×心级，外加一样对方喜欢的东西。
GIFT_CROPS = ["turnip", "potato", "tomato", "corn", "cabbage", "carrot", "onion", "cucumber", "daikon", "sweet_potato", "eggplant", "spinach",
              "green_bean", "taro", "rice", "wheat", "edamame", "ginger", "perilla", "green_pepper"]
GIFT_SPECIAL = ["strawberry", "melon", "pumpkin", "watermelon", "cranberry", "sunflower", "starberry", "luminous_gourd", "phoenix_bean", "kappa_cucumber"]
GIFT_FRUIT = ["cherry", "peach", "apple", "persimmon"]
GIFT_ANIMAL = ["egg", "large_egg", "milk", "large_milk", "wool"]
GIFT_FISH = ["fish", "content:fish:2189cf63a6ad2ba78bdf", "content:fish:46a819e35d7738cb8743", "content:fish:5daff47f0fcc0e5e4c98"]  # 鲤鱼、香鱼、鲑鱼、鳗鱼
GIFT_LOW = ["hay", "fiber", "bitter_melon", "okra", "foxfire_pepper"]
ROLE_LOVES = [("儿童|青少年", ["strawberry", "watermelon"]), ("渔夫|外孙女", ["content:fish:2189cf63a6ad2ba78bdf", "fish"]),
              ("宫司|禰宜|祭司|守护者", ["rice", "persimmon"]), ("巫女", ["sunflower", "cherry"]), ("餐馆|主厨|备餐", ["tomato", "eggplant"]),
              ("医生|诊所", ["ginger", "perilla"]), ("农户|家畜", ["large_milk", "large_egg"]), ("斗虫|昆虫|器材", ["insect_jelly", "watermelon"]),
              ("染织|植物", ["sunflower", "cranberry"]), ("木匠|木器|木工", ["cherry", "sunflower"]), ("护林|林地|苗圃", ["peach", "persimmon"]),
              ("退休|村长", ["persimmon", "sweet_potato"]), ("杂货", ["apple", "strawberry"]), ("教师|校务", ["apple", "pumpkin"]),
              ("铁匠|金属|学徒", ["sweet_potato", "corn"]), ("渔|船", ["fish", "content:fish:46a819e35d7738cb8743"])]


def _pick(pid, tag, pool, n, taken):
    left = [x for x in pool if x not in taken]
    left.sort(key=lambda x: hashlib.sha256(f"{pid}|{tag}|{x}".encode()).hexdigest())
    return left[:n]


SEASON_INDEX = {"spring": 0, "summer": 1, "autumn": 2, "winter": 3}
FEST_DAYS = {SEASON_INDEX[f["season"]] * 28 + int(f["day"]) for f in FESTIVALS.values()}
BIRTH_DAYS = [d for d in range(2, 113) if d not in FEST_DAYS]
BIRTHDAY, GIFTS = {}, {}
for i, p in enumerate(sorted(PEOPLE, key=lambda p: hashlib.sha256(p["id"].encode()).hexdigest())):
    BIRTHDAY[p["id"]] = BIRTH_DAYS[i * len(BIRTH_DAYS) // len(PEOPLE)]
for p in PEOPLE:
    pid, role = p["id"], p["role"]
    love = next((v for k, v in ROLE_LOVES if re.search(k, role)), None) or _pick(pid, "love", GIFT_FRUIT + GIFT_SPECIAL, 2, [])
    like = _pick(pid, "like", GIFT_CROPS + GIFT_FRUIT + GIFT_ANIMAL + GIFT_SPECIAL + GIFT_FISH, 4, love)
    hate = ["bitter_melon"] if re.search("儿童|青少年", role) else _pick(pid, "hate", GIFT_LOW, 1, love + like)
    dislike = _pick(pid, "dislike", GIFT_LOW + GIFT_CROPS, 2, love + like + hate)
    GIFTS[pid] = {"love": list(love), "like": like, "dislike": dislike, "hate": hate, "provisional": True}
assert len(set(BIRTHDAY.values())) == len(PEOPLE)
# 心愿谢礼（2026-11-09，开发定，用户 2026-11-09 授权；做法见 wish_content.py 开头）：按心级的钱，交物的按所交东西售价的 1.5 倍补上，
# 外加一样对方本行的东西；几位店主照档案 §16 旧角色的心愿谢礼（含工具八折、金级升级、房子 2/3 级的开放）。
TIER_OF = {1: 0, 3: 0, 5: 1, 7: 1, 9: 2, 11: 2, 13: 2, 15: 3, 17: 3, 19: 3}
for pid, rows in WISHES.items():
    name = ALL[pid].name
    hid = next(p["household_id"] for p in PEOPLE if p["id"] == pid)
    ladder = wish_content.PERSON_TRADE.get(name) or wish_content.TRADE[hid.replace("home.", "")]
    for star, row in rows.items():
        s = int(star)
        extra = wish_content.SPECIAL.get((name, s), {})
        money = wish_content.MONEY[s]
        if row["kind"] == "give":
            money += int(round(groups_value(row["needs"]) * 1.5 / 10.0)) * 10
        reward = {"money": int(extra.get("money", money)), "items": item_groups(extra["items"], False) if extra.get("items") else []}
        if "items" not in extra:
            # 1、3 心（第一年会碰到的）每人自己的谢礼（2026-11-10，路线图 M1-06，开发定·暂定），别的心级照每户的梯子。
            early = wish_content.EARLY_TRADE.get(name)
            reward["items"] = item_groups(early[(s - 1) // 2], True) if early and s <= 3 else item_groups(ladder[TIER_OF[s]], False)
        for key in ("unlock", "note", "stamina"):
            if key in extra: reward[key] = extra[key]
        row["reward"] = reward
        if s <= 3:
            row["status"] = "开发定·暂定"
assert sum(1 for k in wish_content.SPECIAL if k[0] in {p.name for p in ALL.values()}) == len(wish_content.SPECIAL)

# ---------------------------------------------------------------- 生日、礼物喜好、配偶送礼（开发定，用户 2026-11-09 授权；数据在 tools/data/villager_gifts.py）
# 上面 11-07 暂定的 BIRTHDAY、GIFTS 只剩心愿奖励在用（心愿奖励归委托与解锁那一步改），从这里起换成正式内容。
sys.path.insert(0, str(Path(__file__).resolve().parent))
import villager_gifts  # noqa: E402

BIRTHDAY, GIFTS, SPOUSE_GIFTS, GIFT_RULES = villager_gifts.build(
    PEOPLE, {["spring", "summer", "autumn", "winter"].index(f["season"]) * 28 + int(f["day"]) for f in FESTIVALS.values()})

# ---------------------------------------------------------------- 输出
HUES = {hid: i / len(HOUSEHOLDS) for i, hid in enumerate(HOUSEHOLDS)}


def color(pid, idx):
    hid = next(p["household_id"] for p in PEOPLE if p["id"] == pid)
    r, g, b = colorsys.hsv_to_rgb(HUES[hid], 0.45 + 0.12 * (idx % 3), 0.85 - 0.1 * (idx % 2))
    return "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))


# ---------------------------------------------------------------- 节日站位（2026-11-09，照星露谷的做法：每人按身份站在会场各处做各自的事）
# 原件（docs/design_source/festival_mail_v1_4/festivals/*.md 第 12 节）给了每人本场的“岗位／活动”，没有坐标。这里按岗位、人生阶段、关系表分区：
# 主持人和有岗位的人在舞台边（会场中心往北）朝观众；小孩在观众区前排、在一小块地方来回走；家人观众、其余观众在中间朝舞台；
# 老人在西边休息区；有朋友、同事、邻居、暧昧关系的两人在东边交流区面对面。坐标是暂定，以后画会场时按摊位、舞台改。
FEST_DOCS = ROOT / "docs" / "design_source" / "festival_mail_v1_4" / "festivals"
STAGE_OF = {p["id"]: p.get("life_stage", "") for p in PEOPLE}


def fest_roles(fid):
    path = FEST_DOCS / (fid.split(".", 1)[1] + ".md")
    roles = {}
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            m = re.match(r"\| (npc\.[a-z_]+) \| [^|]+ \| ([^|]+) \|", line)
            if m and m.group(1) not in roles:
                roles[m.group(1)] = m.group(2).strip()
    return roles


def fest_layout(fid, area, cx, cy, group, hosts, key):
    roles = fest_roles(fid)
    w, hgt, rows, walk = GRIDS[area]
    avoid = set()
    for y in range(hgt):
        for x in range(w):
            if rows[y][x] == "o":
                avoid |= {(x, y), (x, y - 1), (x, y + 1)}
    used = set()

    def free(x, y):
        return 0 <= x < w and 0 <= y < hgt and rows[y][x] in walk and (x, y) not in avoid and (x, y) not in used

    def nearest(tx, ty, limit=14):
        tx, ty = max(0, min(w - 1, tx)), max(0, min(hgt - 1, ty))
        seen, todo = {(tx, ty)}, [(tx, ty)]
        while todo:
            x, y = todo.pop(0)
            if free(x, y):
                return (x, y)
            if abs(x - tx) + abs(y - ty) > limit:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in seen and 0 <= nx < w and 0 <= ny < hgt:
                    seen.add((nx, ny))
                    todo.append((nx, ny))
        return None

    def role(pid):
        return roles.get(pid, "观众")

    def is_staff(pid):
        r = role(pid)
        return pid in hosts or not any(k in r for k in ("观众", "自由交流", "家人同行", "休息"))

    staff = [pid for pid in group if is_staff(pid)]
    staff.sort(key=lambda pid: (pid not in hosts, group.index(pid)))
    rest = [pid for pid in group if pid not in staff]
    kids = [pid for pid in rest if STAGE_OF.get(pid) == "儿童"]
    elders = [pid for pid in rest if STAGE_OF.get(pid) == "老年人"]
    family = [pid for pid in rest if pid not in kids and pid not in elders and ("家" in role(pid))]
    others = [pid for pid in rest if pid not in kids and pid not in elders and pid not in family]
    pairs, single = [], []
    pool = list(others)
    friendly = {"friend", "colleague", "neighbor", "romance_mutual_ambiguous", "school"}
    while pool:
        a = pool.pop(0)
        mate = None
        for r in RELATIONS:
            if r["kind"] in friendly and a in r["people"]:
                for b in r["people"]:
                    if b != a and b in pool:
                        mate = b
                        break
            if mate:
                break
        if mate:
            pool.remove(mate)
            pairs.append((a, mate))
        else:
            single.append(a)
    # 交流区放不下的成对的人回观众区
    max_pairs = 12
    for a, b in pairs[max_pairs:]:
        single += [a, b]
    pairs = pairs[:max_pairs]
    spots, faces, wander = {}, {}, {}
    # 会场点要是在栈桥、小路这种窄地方（秋钓鱼大会在码头上），有岗位的人留在会场点，其余的人去岸上最近的一片空地（5×5 都能站），面朝会场点
    def open_center():
        seen, todo = {(cx, cy)}, [(cx, cy)]
        while todo:
            x, y = todo.pop(0)
            if all(free(x + dx, y + dy) for dx in range(-2, 3) for dy in range(-2, 3)):
                return (x, y)
            if abs(x - cx) + abs(y - cy) > 40:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in seen and 0 <= nx < w and 0 <= ny < hgt:
                    seen.add((nx, ny))
                    todo.append((nx, ny))
        return (cx, cy)

    ox, oy = open_center()
    plaza = abs(ox - cx) + abs(oy - cy) <= 2
    sx, sy = (cx, cy - 4) if plaza else (cx, cy)
    if plaza:
        ox, oy = cx, cy

    def toward(x, y):
        dx, dy = sx - x, sy - y
        if abs(dy) >= abs(dx):
            return "up" if dy < 0 else "down"
        return "left" if dx < 0 else "right"

    def put(pid, tx, ty, face):
        c = nearest(tx, ty)
        if c is None:
            c = nearest(cx, cy, 40)
        used.add(c)
        spots[pid], faces[pid] = c, face
        return c

    # 舞台边：主持人正中，其余左右排开，朝观众
    for i, pid in enumerate(staff):
        dx = 0 if i == 0 else ((i + 1) // 2) * 2 * (1 if i % 2 else -1)
        put(pid, sx + dx, sy - (1 if abs(dx) > 6 else 0), "down" if plaza else ("up" if oy < sy else "down"))
    # 观众区：小孩前排，家人观众、其余观众往后，隔行错开，朝舞台（上）
    audience = kids + family + single
    slot = 0
    for pid in audience:
        r, k = divmod(slot, 9)
        dx = [0, -2, 2, -4, 4, -6, 6, -8, 8][k] + (1 if r % 2 else 0)
        c = put(pid, ox + dx, oy - 1 + r, "up" if plaza else "?")
        if not plaza:
            faces[pid] = toward(c[0], c[1])
        slot += 1
        if pid in kids:
            alt = nearest(c[0] + 2, c[1]) or nearest(c[0] - 2, c[1])
            if alt is not None:
                used.add(alt)
                wander[pid] = [alt]
    # 再挑几个大人观众在会场里慢慢走动（像星露谷每场有八九个人走来走去）：隔三个挑一个，最多 4 个，走到旁边三格外再回来
    for pid in single[::3][:4]:
        c = spots[pid]
        alt = nearest(c[0] + 4, c[1] + 1) or nearest(c[0] - 4, c[1] + 1)
        if alt is not None:
            used.add(alt)
            wander[pid] = [alt]
    # 休息区：老人在西边，朝东
    for i, pid in enumerate(elders):
        put(pid, ox - 11 + (i % 3), oy - 1 + (i // 3) * 2, "right")
    # 交流区：成对的人分散在会场四周几处，面对面（每处最多两对，上下错开）
    corners = [(10, -2), (-9, -6), (9, 5), (-8, 5), (13, 2), (10, -7)]
    for i, (a, b) in enumerate(pairs):
        ax, ay = corners[(i // 2) % len(corners)]
        x, y = ox + ax + (i % 2) * 2, oy + ay + (i % 2) * 2 + (i // 12) * 4
        put(a, x, y, "right")
        put(b, x + 1, y, "left")
    out = {}
    for pid in group:
        x, y = spots[pid]
        j = zlib.crc32((key + pid).encode("utf-8"))
        rec = [area, (x + 0.5) * TILE + (j % 7) - 3, (y + 0.5) * TILE + (j // 7 % 5) - 2, faces[pid]]
        if pid in wander:
            rec.append([[(wx + 0.5) * TILE, (wy + 0.5) * TILE] for wx, wy in wander[pid]])
        out[pid] = rec
    return out


def fest_positions(fid, venues, hosts):
    order = [N(x) for x in hosts] + [pid for pid in FIESTA_ORDER if pid not in [N(x) for x in hosts]]
    total = sum(share for _, share in venues)
    out, start = {}, 0
    for i, (key, share) in enumerate(venues):
        count = len(order) - start if i == len(venues) - 1 else round(len(order) * share / total)
        group = order[start:start + count]
        start += count
        area = PLACES[P(key)]["area"]
        px, py = PLACES[key]["at"]
        out.update(fest_layout(fid, area, int(px // TILE), int(py // TILE), group, [N(x) for x in hosts if N(x) in group], key))
    return out


# 设计好的节日地图站位（tools/data/festival_layouts/，2026-11-09 用户定每场节日一张专用地图）：有就用，没有的还用上面的自动分区。
LAYOUT_DIR = ROOT / "tools" / "data" / "festival_layouts"


def designed_phases(fid):
    path = LAYOUT_DIR / (fid.split(".", 1)[1] + ".py")
    if not path.exists():
        return None
    ns = {}
    exec(path.read_text(encoding="utf-8"), ns)
    return ns["PHASES"] if "PHASES" in ns else [{"maps": ns["MAPS"], "people": ns["PEOPLE"]}]


def designed_positions(fid, ph):
    out = {}
    for pid, area, x, y, face, zone, what, wps in ph["people"]:
        assert rows_walk(area, x, y), (fid, pid, area, x, y)
        rec = [area, (x + 0.5) * TILE, (y + 0.5) * TILE, face]
        if wps:
            rec.append([[(a + 0.5) * TILE, (b + 0.5) * TILE] for a, b in wps])
        out["npc." + pid] = rec
    assert len(out) == 56, (fid, len(out))
    return out


def rows_walk(area, x, y):
    w, hgt, rows, walk = GRIDS[area]
    return 0 <= x < w and 0 <= y < hgt and rows[y][x] in walk


for fid, f in list(FESTIVALS.items()) + list(SPECIAL_FESTIVALS.items()):
    designed = designed_phases(fid)
    layout_path = LAYOUT_DIR / (fid.split(".", 1)[1] + ".py")
    if layout_path.exists():
        layout_data = {}
        exec(layout_path.read_text(encoding="utf-8"), layout_data)
        if "DIALOGUES" in layout_data:
            dialogue_rows = {"npc." + pid: lines for pid, lines in layout_data["DIALOGUES"].items()}
            assert set(dialogue_rows) == set(ALL), (fid, "祭典台词必须覆盖全部56人")
            assert all(isinstance(lines, (list, tuple)) and len(lines) == 2 and all(isinstance(line, str) and line.strip() for line in lines) for lines in dialogue_rows.values())
            f["dialogues"] = dialogue_rows
            f["dialogue_source"] = layout_path.relative_to(ROOT).as_posix() + "#DIALOGUES"
            f["dialogue_status"] = "开发定（用户 2026-11-09 授权）"
    for i, ph in enumerate(f["phases"]):
        venues, hosts = ph.pop("_venues"), ph.pop("_hosts")
        ph["positions"] = designed_positions(fid, designed[i]) if designed and i < len(designed) else fest_positions(fid, venues, hosts)
    for v in f.get("variants", []):
        for ph in v["phases"]:
            ph["positions"] = fest_positions(fid, ph.pop("_venues"), ph.pop("_hosts"))


# 节日逐年变化（2026-11-09，M2-07，docs/gameplay/节日逐年变化.md）：B、C 年会场多一个“年度小节目展台”（原件 anchor.annual_display，
# 坐标原件没定，开发定（用户 2026-11-09 授权））。展台放在会场点（或站位文件 ANNUAL["near"]）最近的一块 2×1 空地，
# 小节目主持站到展台旁，同图两位没有岗位的孩子在展台前看；其余站位不变。修复、解锁变体在前，优先于年度变体。
# 展台美术（2026-11-11 接入）：art 是 config/festival_booths.json 登记的展台图，没登记的还是“待画”（游戏按登记画，这里只作记录）。
ANNUAL_TEXT = ROOT / "config" / "festival_dialogues.json"
BOOTH_ART_PATH = ROOT / "config" / "festival_booths.json"
BOOTH_ART = json.loads(BOOTH_ART_PATH.read_text(encoding="utf-8"))["booths"] if BOOTH_ART_PATH.exists() else {}
ANNUAL_PROGRAMS = json.loads(ANNUAL_TEXT.read_text(encoding="utf-8"))["festivals"] if ANNUAL_TEXT.exists() else {}
STANDABLE = ("席", "长凳", "长椅", "垫", "舞台", "区", "钓点", "起点", "草坪", "花火")  # 与 festival_layouts/render_sketches.py 一致
ON_DUTY = ("帮", "值", "主持", "摊", "演", "检录", "裁判", "记分", "卖", "端", "守", "管", "引导", "发", "收", "递", "看店", "表演", "敲", "撑", "划", "掌")
CHILDREN = [p["id"].replace("npc.", "") for p in PEOPLE if not p.get("adult", False)]


def annual_variants(fid, f):
    progs = ANNUAL_PROGRAMS.get(fid, {}).get("programs", {})
    designed = designed_phases(fid)
    if not progs or not designed:
        return
    layout_data = {}
    exec((LAYOUT_DIR / (fid.split(".", 1)[1] + ".py")).read_text(encoding="utf-8"), layout_data)
    spec = layout_data.get("ANNUAL", {})
    pi = int(spec.get("phase", 0))
    ph = designed[pi]
    area = spec.get("map", f["phases"][pi]["center"][0])
    near = spec.get("near", (int(f["phases"][pi]["center"][1] // TILE), int(f["phases"][pi]["center"][2] // TILE)))
    decor = ph["maps"].get(area, {}).get("decor", [])
    solid = {(a, b) for x, y, w, hh, name, _ in decor if not any(k in name for k in STANDABLE) for a in range(x, x + w) for b in range(y, y + hh)}
    covered = {(a, b) for x, y, w, hh, name, _ in decor for a in range(x, x + w) for b in range(y, y + hh)}  # 展台不压任何布置（舞台、席位也不压）
    displays = {}
    for variant in ("B", "C"):
        prog = progs[variant]
        host = prog["host"].replace("npc.", "")
        busy = {pid for pid, *_ in ph["people"] if pid == host}
        free_kids = [pid for pid, ar, x, y, face, zone, what, wps in ph["people"]
                     if ar == area and pid in CHILDREN and pid != host and not any(k in what for k in ON_DUTY)]
        offset = 0 if variant == "B" else 2
        watchers = (free_kids[offset:offset + 2] if len(free_kids) >= offset + 2 else free_kids[:2])
        movers = {host, *watchers}
        taken = {(ar, x, y) for pid, ar, x, y, *_ in ph["people"] if pid not in movers}

        def free(x, y, extra=()):
            return rows_walk(area, x, y) and (area, x, y) not in taken and (x, y) not in solid and (x, y) not in extra

        def nearest(cx, cy, ok, limit=12):
            for r in range(limit + 1):
                ring = sorted(((cx + dx, cy + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if max(abs(dx), abs(dy)) == r),
                              key=lambda c: (abs(c[0] - cx) + abs(c[1] - cy), c[1], c[0]))
                for c in ring:
                    if ok(*c):
                        return c
            raise AssertionError((fid, variant, "找不到空地", cx, cy))

        dx0, dy0 = nearest(near[0], near[1], lambda x, y: free(x, y) and free(x + 1, y) and (x, y) not in covered and (x + 1, y) not in covered)
        board = {(dx0, dy0), (dx0 + 1, dy0)}
        placed = {}
        used = set(board)
        for pid in [host] + watchers:
            front = (dx0, dy0 + 1) if pid != host else (dx0 + 2, dy0)
            c = nearest(front[0], front[1], lambda x, y: free(x, y, used))
            used.add(c)
            face = "left" if c[0] > dx0 + 1 else "right" if c[0] < dx0 else "up" if c[1] > dy0 else "down"
            placed["npc." + pid] = [area, (c[0] + 0.5) * TILE, (c[1] + 0.5) * TILE, face]
        # 只记挪动的人（第几个时段 → {村民: 位置}），其余照基础站位；runtime/villagers.gd 的 festival_phases 合并。
        f.setdefault("variants", []).append({"if": {"annual": variant}, "positions": {str(pi): placed}})
        displays[variant] = {"area": area, "rect": [dx0, dy0, 2, 1], "name": "年度小节目展台（%s）" % prog["title"],
                             "art": BOOTH_ART.get(fid, {}).get(variant, {}).get("texture", "待画"),
                             "host": prog["host"], "watchers": ["npc." + w for w in watchers], "phase": pi}
    f["annual_display"] = displays


for fid, f in FESTIVALS.items():
    annual_variants(fid, f)

people_out = {}
for idx, p in enumerate(PEOPLE):
    v = ALL[p["id"]]
    people_out[p["id"]] = {"name": v.name, "role": p["role"], "household": p["household_id"], "room": v.room, "home": v.home,
                           "wake": v.wake, "sleep": v.sleep_at, "rest": v.rest, "spouse": v.spouse, "color": color(p["id"], idx),
                           "duel": {"tier": v.tier, "favorites": v.favorites},
                           "work_places": sorted(P(x) for x in v.work_places | ({v.work[0]} if v.work else set()) if P(x) not in (v.home, v.bed)),
                           "hobby_places": sorted(P(x) for x in v.hobby_places if P(x) not in (v.home, v.bed)),
                           "wishes": WISHES[p["id"]], "birthday": BIRTHDAY[p["id"]], "gifts": GIFTS[p["id"]], "rules": v.rules}
    if p["id"] in SPOUSE_GIFTS:
        people_out[p["id"]]["spouse_gifts"] = SPOUSE_GIFTS[p["id"]]
# 2026-11-22 村民新稿日程（用户 2026-11-21 定按新人设重写）：作息、周休、家、上班和爱好去处、全部日程规则换成新稿。
# 稿件星期按 0=周日 写，data/villager_text/schedules.json 合成时已换成游戏的 0=周一（合成脚本见文件里的 note）。
NEW_SCHEDULES = json.loads((ROOT / "data" / "villager_text" / "schedules.json").read_text(encoding="utf-8"))["people"]
assert sorted(NEW_SCHEDULES) == sorted(people_out), "新稿日程要覆盖全部 56 人"
for pid, sch in NEW_SCHEDULES.items():
    for key in ("rest", "wake", "sleep", "home", "work_places", "hobby_places"):
        people_out[pid][key] = sch[key]
    for r in sch["rules"]:
        assert r["place"] in PLACES, (pid, r["id"], r["place"])
    people_out[pid]["rules"] = sch["rules"]
# 第一次接下这位村民的心愿时说的一句（2026-11-22 新稿 wish_tip.json）
FIRST_ACCEPT = json.loads(NEW_WISHES.read_text(encoding="utf-8")).get("first_accept", {})
assert sorted(FIRST_ACCEPT) == sorted(people_out), "first_accept 要覆盖全部 56 人"
for pid, line in FIRST_ACCEPT.items():
    people_out[pid]["first_accept"] = line
rooms_out = {r: {"name": AREA_NAMES[r], "open": o, "close": c, "closed_weekdays": ROOM_CLOSED.get(r, []), "festival_locked": r in FESTIVAL_LOCKED,
                 "household": ROOM_HOUSEHOLD.get(r, "")} for r, (o, c) in sorted(ROOMS.items())}
data = {
    "version": 1,
    "content_notice": "日常时段、天气轮换、开门时间、交往和婚后去处、村民斗虫档位：开发定（用户 2026-11-09 授权）。各店休息日（shops 的 closed_weekdays、渔具摊雨天休）档案 §10 没写，暂定（2026-11-15 系统-17）。节日站位、剧情及地图解锁条件仍按各自负责会话处理；生日、礼物喜好、心愿和关系资料的原有状态不变。",
    # 走路、跑步每游戏分钟几格（用户 2026-11-07：游戏 1 分钟 = 现实 1.5 秒；走路现实每秒约 2.5 格，走路会迟到才跑，每秒约 5 格）
    "walk": 3.75,
    "run": 7.5,
    "places": PLACES,
    "rooms": rooms_out,
    "shops": shops,
    "festivals": FESTIVALS,
    "special_festivals": SPECIAL_FESTIVALS,
    "relations": RELATIONS,
    # 礼物规则（开发定，用户 2026-11-09 授权）：类别表、全村通用的五档、数值和次数，见 tools/data/villager_gifts.py
    "gift_rules": GIFT_RULES,
    "people": people_out,
}
text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
if "--check" in sys.argv:
    old = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
    if old != text:
        raise SystemExit("config/villagers.json 不是最新的，重新运行 tools/data/build_villagers.py")
    print("ok 最新")
else:
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print("ok", len(PLACES), "个地点", sum(len(v.rules) for v in ALL.values()), "条规则", len(RELATIONS), "条关系")
    for sid, s in shops.items():
        print("  店", sid, s["area"], s["position"])
