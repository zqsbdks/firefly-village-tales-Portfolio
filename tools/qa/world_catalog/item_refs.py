# -*- coding: utf-8 -*-
"""物品反查（2026-11-15，用户：“关于这一样东西的所有信息，你都得写上”）。

全物品总览“物品”页每样东西的详情从这里来，不靠手写清单：
  1. 扫游戏实际加载的每张表（config/rules_index.json 登记的规则表、内容表，加上游戏读的 data/ 下几份），
     凡是写了某物品编号（物品表的键或运行时编号）或中文物品名的地方，都记成一条引用（文件 + 路径）。
  2. 每条引用按它所在的表和路径归类：价格、怎么得到、能做什么、谁要它、送礼、斗虫与养虫、其他规则；
     认得的写成一句人话（物品编号换成中文名），认不得的原样列进“其他引用”（文件 → 路径），一条都不丢。
  3. 游戏运行时才算得出的（商店季节和解锁、料理增益、能不能吃喂虫、每个村民的送礼档位、博物馆展厅、
     按主料分的成品价）读 tools/qa/world_catalog/item_facts.json（tools/qa/world_catalog/dump_item_facts.gd 调游戏的读表模块算的）。
  名字和数值撞上但不是物品的（类别名 fish、捉虫点 stone、节日选项 wood 这类）写在 NOT_ITEM 里，每条带理由，也列在总览说明里。

测试 tests/tools/test_item_refs_overview.py 另扫一遍这些表，查每条引用都在总览里列着。
"""
import collections
import json
import re
from pathlib import Path

SECTIONS = [("price", "价格"), ("get", "怎么得到"), ("use", "能做什么"), ("need", "谁要它"), ("gift", "送礼"),
            ("battle", "斗虫与养虫"), ("rule", "其他规则"), ("other", "其他引用")]
SEC_NAME = dict(SECTIONS)
FACTS = "tools/qa/world_catalog/item_facts.json"
FACTS_RUN = "Godot_console --headless --path . -s res://tools/qa/world_catalog/dump_item_facts.gd"

# 游戏不加载、或不是物品引用的表（总览说明里列出）
NOT_SCANNED = {
    "config/items_v1_ids.json": "旧物品编号对照，只有工具 tools/data/build_content_ledger.gd 读，游戏不加载",
    "config/localization": "文本表（界面上显示的文字，和物品重名的是同名的字，不是引用）",
    "config/rules_index.json": "规则表目录（只登记表，不是规则）",
    "data/codex_text": "图鉴文字草稿，游戏代码没有读它",
}
EXTRA_FILES = [("data/dialogue_polish/story_text.json", "剧情文字（runtime/story_text.gd 读）"),
               ("data/dialogue_polish/daily_dialogues.json", "日常对白润色（runtime/main_story.gd 读）"),
               ("data/dialogue_polish/heart_events.json", "心事件润色（runtime/main_story.gd 读）"),
               ("data/battle_commentary.json", "斗虫解说（ui/battle/battle_commentary.gd 读）")]

# 和物品编号、物品名撞上但不是物品引用的（文件, 路径正则；路径用点连，数组下标是数字，字典键被当成物品时末尾加 @键）
NOT_ITEM = [
    ("config/items_v2.json", r"^items\.[^.]+\.cls$", "物品小类名（chest、seed 这类）和同名物品撞上"),
    ("config/items_v2.json", r"^items\.[^.]+\.[^.]+@键$", "物品的字段名（fish、insect、tree 这类）和同名物品撞上"),
    ("config/items_v2.json", r"^items\.[^.]+\.insect\.where\.\d+$", "虫的出没地图编号（amber 是琥珀复苏，不是琥珀这件物品）"),
    ("config/content_registry.json", r"^(counts|runtime_bindings)\.[^.]+@键$", "登记表的分类名（fish、crop、tree、item）"),
    ("config/content_registry.json", r"\.category$", "登记表的分类名"),
    ("config/reference_catalog.json", r"^(counts|records)\.[^.]+@键$", "原件目录的分类名"),
    ("config/reference_catalog.json", r"^missing_report\.\d+$", "原件目录缺项报告里的分类名"),
    ("config/fishing_feel.json", r"^bite6\.", "钓鱼手感的参数名（fish、rod）"),
    ("config/fishing_gear.json", r"^rods\.\d+\.bait@键$", "钓竿“能不能挂饵”的字段名"),
    ("config/fishing_gear.json", r"^plain\.[^.]+@键$", "开局渔具一节的字段名（rod、bait）"),
    ("config/game_rules.json", r"^INSECT_FOOD_RULES\.by_category\.[^.]+@键$", "喂虫规则的物品类别名（fish）"),
    ("config/villagers.json", r"^gift_rules\.categories\.[^.]+\.classes\.\d+$", "礼物类别里的物品小类名（fish、bait）"),
    ("config/mine_rules.json", r"(\.nodes\.[^.]+|^trial\.[^.]+|^old_mine\.drops\.[^.]+)@键$", "矿洞石头种类名（stone、amber_stone）"),
    ("config/story_rules.json", r"^museum\.HALL_REWARDS\.[^.]+@键$", "博物馆展厅编号（fish）"),
    ("config/story_rules.json", r"^achievements\.LIST\.\d+\.3$", "成就的计数项名（fish 是钓到的鱼数）"),
    ("config/festival_dialogues.json", r"\.options\.\d+\.(id|label)$", "节日小节目的选项（木纹 wood、素面），不是物品"),
    ("config/insect_rules.json", r"^(TALENT_BONUS|CONDITION_TEXT)\.[^.]+@键$", "捉虫地点、出现条件的名字（stone、bait）"),
    ("config/insect_rules.json", r"^RARE_CONDITIONS\.[^.]+$", "稀有虫出现条件名（bait 是要放饵）"),
    ("config/insect_rules.json", r"^TRAP_METHODS\.\d+$", "陷阱捉法名（stone 是翻石头）"),
    ("config/world_objects.json", r"^wild_species\.[^.]+\.art$", "野树的图名（persimmon 是柿子树的图，不是柿子这件物品）"),
    ("config/battle_rules.json", r"^passives\.species\.[^.@]+$", "被动技名（镰刀）和工具同名"),
]
NOT_ITEM_RE = [(f, re.compile(p), why) for f, p, why in NOT_ITEM]

TIER = {"love": "最爱", "like": "喜欢", "neutral": "一般", "dislike": "不喜欢", "hate": "讨厌"}
SEASON = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
QUALITY = [("普通", 4), ("银星", 5), ("金星", 6), ("紫星", 8)]  # runtime/economy_rules.gd 的 QUALITY_UNITS（÷4）
BUFF = {"tool_stamina": "工具耗体力 %+d", "pickaxe_power": "镐子力量 +%d", "move_speed": "移速 +%d%%", "fishing_tension": "收线张力 %d%%",
        "capture_rate": "捕虫率 +%d%%"}  # ui/clear_farm/farm.gd 的 _buff_name
COOKWARE = {"frying_pan": "平底锅", "steamer": "蒸笼", "oven": "烤箱", "clay_pot": "砂锅", "dessert_table": "甜点台"}


def norm_path(parts, c):
    """路径的归一写法（显示和测试用）：数组下标写 #，被当成物品的字典键写 *。"""
    out = []
    for p in parts:
        if isinstance(p, int):
            out.append("#")
        elif c.is_item_word(p):
            out.append("*")
        else:
            out.append(seg(p))
    return ".".join(out)


def seg(p):
    """路径里的一段：键本身带点的（npc.asakura_nao、festival.xxx）把点换成“·”，免得和分隔的点混。"""
    return str(p).replace(".", "·")


class Ref:
    __slots__ = ("key", "file", "path", "is_key", "by_name", "value")

    def __init__(self, key, file, path, is_key, by_name, value):
        self.key, self.file, self.path, self.is_key, self.by_name, self.value = key, file, path, is_key, by_name, value

    def dotted(self):
        return ".".join(seg(p) for p in self.path) + ("@键" if self.is_key else "")


class Ctx:
    def __init__(self, root, d):
        self.root = Path(root)
        self.d = d  # build_overview.Data（名字、地图名、季节、学法）
        self.items = d.items
        self.doc_items = d.items_doc
        self.rid2key = {v.get("rid", k): k for k, v in self.items.items()}
        self.name2key = {}
        for k, v in self.items.items():
            self.name2key.setdefault(v["name"], k)
        self.docs = {}
        self.titles = {}
        p = self.root / FACTS
        self.facts = json.loads(p.read_text(encoding="utf-8")) if p.is_file() else {}
        self.people = self.doc("config/villagers.json").get("people", {})
        self.giftable = set(self.facts.get("gifts", {}).get("giftable", []))
        self.unlock_text = lambda code: str(code)  # 总览脚本换成它的 unlock_text（house:2、season:summer、letter:…）

    # ---- 读表
    def doc(self, f):
        if f not in self.docs:
            self.docs[f] = json.loads((self.root / f).read_text(encoding="utf-8"))
        return self.docs[f]

    def at(self, f, path):
        o = self.doc(f)
        for p in path:
            o = o[p]
        return o

    def files(self):
        idx = self.doc("config/rules_index.json")
        out = []
        for t in idx["tables"]:
            f = t["file"]
            if t["kind"] not in ("rules", "content") or not f.endswith(".json") or f in NOT_SCANNED:
                continue
            out.append((f, t["title"]))
        for f, title in EXTRA_FILES:
            if (self.root / f).is_file():
                out.append((f, title))
        self.titles = dict(out)
        return out

    # ---- 名字
    def is_item_word(self, s):
        return isinstance(s, str) and (s in self.items or s in self.rid2key or s in self.name2key)

    def key(self, s):
        s = str(s)
        if s in self.items:
            return s
        return self.rid2key.get(s) or self.name2key.get(s, "")

    def nm(self, s):
        k = self.key(s)
        return self.items[k]["name"] if k else self.d.item_name(s)

    def npc(self, nid):
        nid = str(nid)
        return self.people.get(nid, {}).get("name") or self.people.get("npc." + nid, {}).get("name") or nid

    def bundle(self, b):
        """{物品: 数量} 或 [[物品, 数量]…] → “木材×150、石头×100”。"""
        if isinstance(b, dict):
            pairs = b.items()
        else:
            pairs = [(x[0], x[1]) if isinstance(x, (list, tuple)) else (x, 1) for x in b]
        return "、".join("%s×%s" % (self.d.stuff(k), v) for k, v in pairs)

    def seasons(self, ss):
        if isinstance(ss, str):
            ss = [s for s in re.split(r"[,，、 ]+", ss) if s]
        return "、".join(SEASON.get(s, s) for s in ss) if ss else "四季"

    def area(self, a):
        return self.d.area(a) if a else "—"


# ---------------------------------------------------------------- 扫描

def scan(c):
    refs = []
    excluded = collections.Counter()

    def hit(key, f, path, is_key, by_name, value):
        r = Ref(key, f, tuple(path), is_key, by_name, value)
        dotted = r.dotted()
        for ff, rx, why in NOT_ITEM_RE:
            if ff == f and rx.search(dotted):
                excluded[(f, why)] += 1
                return
        # 物品表里物品自己的字段（名字、编号、自己的工具名）不算引用
        if f == "config/items_v2.json" and len(path) >= 2 and path[0] == "items" and path[1] == key:
            return
        refs.append(r)

    def walk(o, path, f):
        if isinstance(o, dict):
            for k, v in o.items():
                if isinstance(k, str) and c.is_item_word(k):
                    hit(c.key(k), f, path + [k], True, k not in c.items and k not in c.rid2key, k)
                walk(v, path + [k], f)
        elif isinstance(o, list):
            for i, v in enumerate(o):
                walk(v, path + [i], f)
        elif isinstance(o, str) and c.is_item_word(o):
            hit(c.key(o), f, path, False, o not in c.items and o not in c.rid2key, o)

    for f, _title in c.files():
        walk(c.doc(f), [], f)
    return refs, excluded


# ---------------------------------------------------------------- 归类

FMT = []


def F(file, pattern):
    rx = re.compile(pattern)

    def deco(fn):
        FMT.append((file, rx, fn))
        return fn
    return deco


IV = "config/items_v2.json"
WO = "config/world_objects.json"
GR = "config/game_rules.json"
SR = "config/story_rules.json"
VL = "config/villagers.json"
MR = "config/mine_rules.json"
RR = "config/reward_rules.json"
FG = "config/fishing_gear.json"
BR = "config/battle_rules.json"
IR = "config/insect_rules.json"
BL = "config/balance.json"


# ---- 物品表
@F(IV, r"^items\.[^.]+\.grows$")
def _grows(c, p, r):
    return [("get", "种下种子长成", c.nm(p[1]))]


@F(IV, r"^items\.[^.]+\.icon_from$")
def _icon_from(c, p, r):
    return [("rule", "这几样的图标借用它的图", c.nm(p[1]))]


@F(IV, r"^items\.[^.]+\.insect\.methods\.\d+$")
def _ins_method(c, p, r):
    return [("use", "捉虫手段「%s」能捉到" % r.value, c.nm(p[1]))]


@F(IV, r"^items\.[^.]+\.tool$")
def _tool_family(c, p, r):
    return [("rule", "同一种工具的各级", c.nm(p[1]))]


@F(IV, r"^recipes\.[^.]+@键$")
def _recipe_self(c, p, r):
    rec = c.doc_items["recipes"][p[1]]
    return [("get", "做料理", "材料 %s；学会：%s%s" % (c.bundle(rec.get("in", {})), c.d.learn(rec.get("learn")),
                                                 "（菜谱 %sG）" % rec["recipe_price"] if rec.get("recipe_price") else ""))]


@F(IV, r"^recipes\.[^.]+\.in\.[^.]+@键$")
def _recipe_in(c, p, r):
    rec = c.doc_items["recipes"][p[1]]
    return [("use", "做料理", "%s（要 %s 个；全部材料 %s）" % (c.nm(p[1]), rec["in"][p[3]], c.bundle(rec["in"])))]


@F(IV, r"^craft\.[^.]+@键$")
def _craft_self(c, p, r):
    rec = c.doc_items["craft"][p[1]]
    return [("get", "制作", "材料 %s；学会：%s%s" % (c.bundle(rec.get("in", {})), c.d.learn(rec.get("learn")),
                                               "；一次做 %s 个" % rec["yield"] if rec.get("yield", 1) != 1 else ""))]


@F(IV, r"^craft\.[^.]+\.in\.[^.]+@键$")
def _craft_in(c, p, r):
    rec = c.doc_items["craft"][p[1]]
    return [("use", "做东西", "%s（要 %s 个；全部材料 %s）" % (c.nm(p[1]), rec["in"][p[3]], c.bundle(rec["in"])))]


def _machine_row(c, m, row):
    return "%s → %s（%s 小时）" % (c.bundle(row.get("in", {})), c.nm(row.get("out", "")), row.get("hours", "?"))


@F(IV, r"^machines\.[^.]+@键$")
def _machine_self(c, p, r):
    return [("use", "加工", _machine_row(c, p[1], row)) for row in c.doc_items["machines"][p[1]]]


@F(IV, r"^machines\.[^.]+\.\d+\.in\.[^.]+@键$")
def _machine_in(c, p, r):
    row = c.doc_items["machines"][p[1]][p[2]]
    return [("use", "放进%s加工" % c.nm(p[1]), _machine_row(c, p[1], row))]


@F(IV, r"^machines\.[^.]+\.\d+\.out$")
def _machine_out(c, p, r):
    row = c.doc_items["machines"][p[1]][p[2]]
    pr = row.get("price")
    extra = "；出货价按主料：主料价×%s+%s（取整到 5）" % (pr.get("mul", 1), pr.get("add", 0)) if isinstance(pr, dict) else ""
    return [("get", "%s加工" % c.nm(p[1]), _machine_row(c, p[1], row) + extra)]


@F(IV, r"^shops\.[^.]+\.offers\.[^.]+@键$")
def _shop(c, p, r):
    return [("price", None, None)]  # 商店买的价钱、季节、解锁按运行时的货架写（fact_lines），这条只记引用


@F(IV, r"^livestock\.[^.]+\.product$")
def _animal_product(c, p, r):
    a = c.doc_items["livestock"][p[1]]
    return [("get", "牲畜产", "%s每 %s 天产一次（%s，买 %sG）" % (p[1], a.get("every_days", "?"), a.get("home", ""), a.get("buy", "?")))]


@F(IV, r"^livestock\.[^.]+\.tool$")
def _animal_tool(c, p, r):
    return [("use", "照顾牲畜收产品", p[1])]


@F(IV, r"^buildings\.[^.]+\.in\.[^.]+@键$")
def _building(c, p, r):
    b = c.doc_items["buildings"][p[1]]
    return [("need", "盖建筑", "%s要 %s 个（另 %sG，%s 天）" % (p[1], b["in"][p[3]], b.get("gold", 0), b.get("days", "?")))]


@F(IV, r"^buildings\.[^.]+\.upgrades\.\d+\.in\.[^.]+@键$")
def _building_up(c, p, r):
    u = c.doc_items["buildings"][p[1]]["upgrades"][p[3]]
    return [("need", "扩建建筑", "%s第 %d 次扩建要 %s 个（另 %sG）" % (p[1], p[3] + 1, u["in"][p[5]], u.get("gold", 0)))]


@F(IV, r"^tool_upgrades\.[^.]+\.ingot$")
def _tool_up(c, p, r):
    u = c.doc_items["tool_upgrades"][p[1]]
    return [("need", "工具升级", "升到%s级要 %s 个（另 %sG，%s 天）" % (c.d.tool_level(p[1]), u.get("count", "?"), u.get("gold", 0), u.get("days", "?")))]


# ---- 地上能碰的东西
def _obj_name(c, oid):
    o = c.doc(WO)["objects"].get(oid, {})
    return c.d.loc.get(o.get("name", ""), oid)


@F(WO, r"^objects\.[^.]+\.drops\.\d+\.0$")
def _wo_drop(c, p, r):
    o = c.doc(WO)["objects"][p[1]]
    _, lo, hi = o["drops"][p[3]]
    verb = {"hand": "捡", "search": "翻找", "mine": "敲"}.get(o.get("how"), "打")
    return [("get", "地上%s" % verb, "%s 掉 %s" % (_obj_name(c, p[1]), _rng(lo, hi)))]


@F(WO, r"^objects\.[^.]+\.hardwood\.\d+\.0$")
def _wo_hard(c, p, r):
    _, lo, hi = c.doc(WO)["objects"][p[1]]["hardwood"][p[3]]
    return [("get", "砍硬木树的树桩", "%s 掉 %s" % (_obj_name(c, p[1]), _rng(lo, hi)))]


@F(WO, r"^objects\.[^.]+\.(tools\.\d+|needs|dig_up\.tools\.\d+)$")
def _wo_tool(c, p, r):
    o = c.doc(WO)["objects"][p[1]]
    lv = o.get("min_level", 0)
    return [("use", "能对付地上的", _obj_name(c, p[1]) + ("（至少%s级）" % c.d.tool_level(lv) if lv else ""))]


@F(WO, r"^tool_stamina\.[^.]+@键$")
def _wo_stamina(c, p, r):
    return [("rule", "打地上东西每下扣体力", str(c.doc(WO)["tool_stamina"][p[1]]))]


@F(WO, r"^wild_species\.[^.]+\.seed$")
def _wo_seed(c, p, r):
    sp = c.doc(WO)["wild_species"][p[1]]
    lo, hi = (c.doc(WO)["objects"].get("tree", {}).get("seed") or [0, 1])[:2]
    return [("get", "砍倒野树", "%s 掉 %s" % (c.d.loc.get(sp.get("name", ""), p[1]), _rng(lo, hi)))]


@F(WO, r"^wild_species\.[^.]+@键$")
def _wo_species(c, p, r):
    return [("rule", "野树树种编号和它同名", c.d.loc.get(c.doc(WO)["wild_species"][p[1]].get("name", ""), p[1]))]


@F(WO, r"^area_tree_extras\.[^.]+\.\d+\.0$")
def _wo_area_tree(c, p, r):
    row = c.doc(WO)["area_tree_extras"][p[1]][p[2]]
    return [("get", "砍大树另掉", "%s的大树 %s%s" % (c.area(p[1]), _rng(row[1], row[2]) if len(row) > 2 else "",
                                                 "（%d%%）" % round(float(row[3]) * 100) if len(row) > 3 else ""))]


@F(WO, r"^forage_extras\.[^.]+\.item$")
def _wo_forage_extra(c, p, r):
    e = c.doc(WO)["forage_extras"][p[1]]
    ch = e.get("chance")
    return [("get", "采集时顺手捡到", "%s%s" % (c.area(p[1]), "（%d%%）" % round(float(ch) * 100) if ch is not None else ""))]


def _rng(lo, hi):
    lo, hi = int(lo), int(hi)
    return "%d 个" % lo if lo == hi else "%d～%d 个" % (lo, hi)


# ---- 矿洞
@F(MR, r"^trial\.(stone|amber_stone)\.item$|^trial\.amber_item$")
def _mine_trial(c, p, r):
    return [("get", "试炼之窟敲石头", "石头里出（%s）" % ".".join(map(str, p[1:])))]


@F(MR, r"^trial\.tiers\.\d+\.[^.]+@键$")
def _mine_tier(c, p, r):
    t = c.doc(MR)["trial"]["tiers"][p[2]]
    lo = c.doc(MR)["trial"]["tiers"][p[2] - 1]["to"] + 1 if p[2] else 1
    return [("get", "试炼之窟敲石头", "第 %s～%s 层 %s%%" % (lo, t.get("to", "?"), round(float(t[p[3]]) * 100, 2)))]


@F(MR, r"^trial\.amber_stone\.insect_amber$")
def _mine_insect_amber(c, p, r):
    a = c.doc(MR)["trial"]["amber_stone"]
    return [("get", "试炼之窟琥珀石", "敲出含虫琥珀（%d%%）" % round(float(a.get("insect_amber_chance", 0)) * 100))]


@F(MR, r"^trial\.relics\.\d+$")
def _mine_relic(c, p, r):
    return [("get", "试炼之窟古物", "敲石头偶尔出（宝物殿每种陈列一件）")]


@F(MR, r"^old_mine\.gems\.\d+\.item$")
def _mine_gem(c, p, r):
    g = c.doc(MR)["old_mine"]["gems"][p[2]]
    return [("get", "旧矿洞宝石", "第 %s 段起，权重 %s" % (g.get("from_segment", "?"), g.get("weight", "?")))]


@F(MR, r"^old_mine\.minerals\.\d+\.\d+$")
def _mine_mineral(c, p, r):
    return [("get", "旧矿洞矿物", "第 %d 段的晶洞、石头、矿石点" % (p[2] + 1))]


@F(MR, r"^old_mine\.fossils\.\d+$")
def _mine_fossil(c, p, r):
    return [("get", "旧矿洞化石", "最后一段的化石石、普通石头偶尔出")]


@F(MR, r"^old_mine\.stone_extras\.\d+\.item$")
def _mine_extra(c, p, r):
    e = c.doc(MR)["old_mine"]["stone_extras"][p[2]]
    return [("get", "旧矿洞石头顺带", "第 %s 段，%d%%，%s" % ("、".join(str(s + 1) for s in e.get("segments", [])), round(float(e.get("chance", 0)) * 100),
                                                     _rng(e.get("min", 1), e.get("max", 1))))]


@F(MR, r"^old_mine\.(stone_item|coal_item)$")
def _mine_basic(c, p, r):
    return [("get", "旧矿洞", "敲石头" if p[1] == "stone_item" else "敲煤矿点")]


@F(MR, r"^old_mine\.ore_art\.[^.]+@键$")
def _mine_ore_art(c, p, r):
    return [("get", "旧矿洞矿石点", "敲矿石点出（图 %s）" % c.doc(MR)["old_mine"]["ore_art"][p[2]])]


# ---- 奖励
@F(RR, r"^fish_treasure\.pools\.[^.]+\.\d+\.0$")
def _treasure(c, p, r):
    row = c.doc(RR)["fish_treasure"]["pools"][p[2]][p[3]]
    return [("get", "钓鱼宝箱", "第 %s 档 %s" % (p[2], _rng(row[1], row[2])))]


@F(RR, r"^pet_dig\.items\.\d+\.item$")
def _pet_dig(c, p, r):
    row = c.doc(RR)["pet_dig"]["items"][p[2]]
    return [("get", "宠物挖到", "权重 %s" % row.get("weight", "?"))]


# ---- 渔具
@F(FG, r"^(rods|baits|tackles|charms)\.\d+\.(id|name)$")
def _gear(c, p, r):
    g = c.doc(FG)[p[0]][p[1]]
    kind = {"rods": "钓竿", "baits": "饵", "tackles": "浮漂钓具", "charms": "竿饰"}[p[0]]
    skip = {"id", "name"}
    bits = []
    for k, v in g.items():
        if k in skip:
            continue
        bits.append("%s %s" % (k, json.dumps(v, ensure_ascii=False)))
    return [("use", "钓鱼用的%s" % kind, g.get("note") or "；".join(bits))]


@F(FG, r"^plain\.[^.@]+$")
def _gear_plain(c, p, r):
    return [("rule", "开局就有的渔具", "钓竿" if p[1] == "rod" else "饵")]


@F(FG, r"^junk\.(sea|fresh|both)\.\d+$")
def _junk(c, p, r):
    return [("get", "钓鱼钓到杂物", {"sea": "海里", "fresh": "淡水", "both": "海里和淡水"}[p[1]])]


@F(FG, r"^bite_bait_(wait|hook|style)\.[^.]+@键$|^tackle_(v2|bite6_extra)\.[^.]+@键$")
def _gear_rule(c, p, r):
    what = {"bite_bait_wait": "挂饵后等咬钩时间乘", "bite_bait_hook": "提竿时间乘", "bite_bait_style": "让这种性格的鱼上钩机会乘",
            "tackle_v2": "效果改成", "tackle_bite6_extra": "另多的效果"}[p[0]]
    return [("use", "钓鱼时", "%s %s" % (what, json.dumps(c.doc(FG)[p[0]][p[1]], ensure_ascii=False)))]


@F(FG, r"^fish_pool\.added\.[^.]+\.[^.]+@键$")
def _fish_pool(c, p, r):
    return [("rule", "鱼池版本", "第 %s 版新加进 %s" % (p[2], "、".join(c.d.water_names.get(w, w) for w in c.doc(FG)["fish_pool"]["added"][p[2]][p[3]])))]


# ---- 基础数值
@F(BL, r"^STAMINA\.tonic_dishes\.\d+$")
def _tonic(c, p, r):
    s = c.doc(BL)["STAMINA"]
    return [("use", "滋补料理", "第一次吃到体力上限 +%s" % s.get("per_tonic", "?"))]


@F(BL, r"^(CROPS|ITEMS|FEEDS)\.[^.]+@键$|^INSECTS\.[^.]+\.favorite$")
def _balance_old(c, p, r):
    v = c.at(BL, p[:2]) if p[0] != "INSECTS" else {"虫": p[1], "最爱": r.value}
    return [("other", "基础数值表 %s（核心模块的旧数，和物品表的价不是一回事）" % p[0], json.dumps(v, ensure_ascii=False))]


# ---- 汇总规则
@F(GR, r"^(INSECT_FOOD_RULES\.(attack_feed\.\d+|extra\.[^.]+@键)|STAT_JELLIES\.[^.]+@键|ATTR_JELLIES\.[^.]+@键)$")
def _gr_feed(c, p, r):
    if p[0] in ("STAT_JELLIES", "ATTR_JELLIES"):
        return [("battle", "属性果冻", "喂虫加%s %s 点" % (c.doc(GR)[p[0]][p[1]], c.doc(GR).get("JELLY_POINTS", "?")))]
    return [("battle", "喂虫规则", "单独写进 %s" % ".".join(map(str, p[:2])))]


@F(GR, r"^INSECT_MEAT$")
def _gr_meat(c, p, r):
    return [("battle", "吃肉的虫", "吃这个")]


@F(GR, r"^(NOT_INSECT_FOOD|NECTAR_NAMES|FRUITY_FORAGE|FEED_MAIN\.[^.]+@键)(\.\d+)?$")
def _gr_feed_words(c, p, r):
    what = {"NOT_INSECT_FOOD": "不能喂虫", "NECTAR_NAMES": "算花蜜（吃花蜜的虫吃）", "FRUITY_FORAGE": "算水果（喂虫、吃水果的虫吃）",
            "FEED_MAIN": "喂食主属性"}[p[0]]
    return [("battle", what, "")]


@F(GR, r"^WILD_FOODS\.\d+\.0$")
def _gr_wild(c, p, r):
    return [("use", "能生吃", "表里写 %s 体力（实际乘 %s）" % (c.doc(GR)["WILD_FOODS"][p[1]][1], c.doc(BL)["STAMINA"].get("food_scale", 1)))]


@F(GR, r"^ANIMAL_TOOLS\.\d+$")
def _gr_animal_tool(c, p, r):
    return [("rule", "算畜牧工具", "")]


@F(GR, r"^FERTILIZER_ITEMS\.[^.]+$")
def _gr_fert(c, p, r):
    f = c.doc(GR)["FERTILIZERS"].get(p[1], {})
    q = f.get("quality", [])
    return [("use", "肥料", "施在耕地上：收成品质 普通/银/金/紫 = %s；多收一个 %d%%；变异 %d%%" % (
        "/".join("%d%%" % round(x * 100) for x in q), round(f.get("bonus_chance", 0) * 100), round(f.get("mutation_chance", 0) * 100)))]


@F(GR, r"^NATURALIST_CHAPTERS\.[^.]+\.items\.\d+$")
def _gr_nat_need(c, p, r):
    ch = c.doc(GR)["NATURALIST_CHAPTERS"][p[1]]
    return [("need", "博物笔记", "%s要集（奖励 %s%s）" % (ch.get("name", p[1]), c.bundle(ch.get("reward", {})), "，%sG" % ch["money"] if ch.get("money") else ""))]


@F(GR, r"^NATURALIST_CHAPTERS\.[^.]+\.reward\.[^.]+@键$")
def _gr_nat_reward(c, p, r):
    ch = c.doc(GR)["NATURALIST_CHAPTERS"][p[1]]
    return [("get", "博物笔记奖励", "%s集齐 %s 给 %s 个" % (ch.get("name", p[1]), "、".join(c.nm(x) for x in ch.get("items", [])), ch["reward"][p[3]]))]


@F(GR, r"^SEASON_ORDERS\.[^.]+\.\d+\.(items|reward)\.[^.]+@键$")
def _gr_order(c, p, r):
    o = c.doc(GR)["SEASON_ORDERS"][p[1]][p[2]]
    if p[3] == "items":
        return [("need", "季节大订单", "%s「%s」（%s）要 %s 个；奖励 %sG、%s" % (SEASON.get(p[1], p[1]), o.get("name", ""), o.get("client", ""), o["items"][p[4]],
                                                              o.get("money", 0), c.bundle(o.get("reward", {})) or "无"))]
    return [("get", "季节大订单奖励", "%s「%s」（%s）给 %s 个" % (SEASON.get(p[1], p[1]), o.get("name", ""), o.get("client", ""), o["reward"][p[4]]))]


@F(GR, r"^EXTRA_MACHINES\.[^.]+\.cost\.[^.]+@键$|^EXTRA_CRAFT\.[^.]+\.cost\.[^.]+@键$")
def _gr_extra_cost(c, p, r):
    e = c.doc(GR)[p[0]][p[1]]
    return [("use", "做东西", "%s（要 %s 个；全部材料 %s）" % (c.nm(p[1]) if c.key(p[1]) else p[1], e["cost"][p[3]], c.bundle(e["cost"])))]


@F(GR, r"^EXTRA_CRAFT\.[^.]+@键$")
def _gr_extra_craft(c, p, r):
    e = c.doc(GR)["EXTRA_CRAFT"][p[1]]
    return [("get", "制作", "材料 %s；学会：%s" % (c.bundle(e.get("cost", {})), c.d.learn(e.get("learn"))))]


@F(GR, r"^SPRINKLERS\.[^.]+(@键|\.craft)$")
def _gr_sprinkler(c, p, r):
    s = c.doc(GR)["SPRINKLERS"][p[1]]
    return [("use", "洒水器", "每天早上浇周围 %d 格" % len(s.get("range", [])))]


@F(GR, r"^CHESTS\.[^.]+@键$")
def _gr_chest(c, p, r):
    return [("use", "储物箱", "%s 格" % c.doc(GR)["CHESTS"][p[1]])]


@F(GR, r"^FARM_EQUIPMENT\.\d+$")
def _gr_farm_eq(c, p, r):
    return [("rule", "农用设备", "摆在农场空地上")]


@F(GR, r"^(EQUIPMENT_EFFECTS|CHARMS)\.[^.]+@键$")
def _gr_effect(c, p, r):
    e = c.doc(GR)[p[0]][p[1]]
    return [("use", "农用设备的作用" if p[0] == "EQUIPMENT_EFFECTS" else "护身符（当天有效）", e.get("note", json.dumps(e, ensure_ascii=False)))]


@F(GR, r"^(DECOR_SIZE_WORDS\.\d+\.0\.\d+|DECOR_RUG_IDS\.\d+|BED_PREFIX|DECOR_WALL_IDS\.\d+)$")
def _gr_decor(c, p, r):
    what = {"DECOR_SIZE_WORDS": "旧家具按名字里的字定占地", "DECOR_RUG_IDS": "按编号认作地毯", "BED_PREFIX": "编号这样开头的算床",
            "DECOR_WALL_IDS": "挂在墙上"}[p[0]]
    return [("rule", "摆设", what)]


@F(GR, r"^PET_TOYS\.[^.]+@键$")
def _gr_pet_toy(c, p, r):
    t = c.doc(GR)["PET_TOYS"][p[1]]
    return [("use", "宠物训练玩具", "表里价格 %sG（物品表写了 buy 的照 buy）" % t[1])]


@F(GR, r"^(UNLOCKS|UNLOCK_NAMES)\.[^.]+(@键)?$")
def _gr_unlock(c, p, r):
    k = p[1]
    ruin = c.doc(GR)["UNLOCKS"].get(k, "")
    names = {x[0]: x[1] for x in c.doc(GR)["TEMPLE_REGIONS"]}
    return [("rule", "解锁", "惊蛰宫修好「%s」后开放（%s）" % (names.get(ruin, ruin), c.doc(GR)["UNLOCK_NAMES"].get(k, k)))]


@F(GR, r"^NPC_GIFTS\.[^.]+\.(items\.\d+\.0|species)$")
def _gr_npc_gift(c, p, r):
    g = c.doc(GR)["NPC_GIFTS"][p[1]]
    return [("get", "见面礼", "第一次在店里见到%s时送" % g.get("npc", ""))]


@F(GR, r"^TRAINERS\.[^.]+\.items\.[^.]+@键$")
def _gr_trainer_prize(c, p, r):
    t = c.doc(GR)["TRAINERS"][p[1]]
    return [("get", "斗虫奖品", "赢%s（%s）给 %s 个" % (t.get("name", p[1]), t.get("title", ""), t["items"][p[3]]))]


@F(GR, r"^TRAINERS\.[^.]+\.team\.\d+\.0$")
def _gr_trainer_team(c, p, r):
    t = c.doc(GR)["TRAINERS"][p[1]]
    return [("battle", "训练师队里有", "%s（%s 级）" % (t.get("name", p[1]), t["team"][p[3]][1]))]


@F(GR, r"^TOOL_ORES\.\d+$")
def _gr_tool_ore(c, p, r):
    return [("use", "炼锭", "第 %d 级工具的锭用它炼" % (p[1] + 1))]


@F(GR, r"^(SWING_STAMINA|CHARGE_STAMINA)\.[^.]+@键$")
def _gr_swing(c, p, r):
    return [("rule", "挥一下扣体力" if p[0] == "SWING_STAMINA" else "蓄力每多一档再扣体力", str(c.doc(GR)[p[0]][p[1]]))]


@F(GR, r"^COOKWARE\.[^.]+@键$")
def _gr_cookware(c, p, r):
    return [("rule", "厨具", "房子 %s 级才能装" % c.doc(GR)["COOKWARE"][p[1]])]


@F(GR, r"^(COOKWARE_WORDS\.\d+\.1\.\d+|SWEET_WORDS\.\d+|PROTEIN_WORDS\.\d+|CLIMBING_CROPS\.\d+)$")
def _gr_words(c, p, r):
    if p[0] == "COOKWARE_WORDS":
        cw = c.doc(GR)["COOKWARE_WORDS"][p[1]][0]
        return [("rule", "菜名带它的料理要用厨具", COOKWARE.get(cw, cw))]
    what = {"SWEET_WORDS": "原料里有它算甜的（料理增益：移速）", "PROTEIN_WORDS": "菜名带它算有蛋白（料理增益：镐子力量）",
            "CLIMBING_CROPS": "攀爬作物（竹架、攀爬架只管这些）"}[p[0]]
    return [("rule", what, "")]


@F(GR, r"^HOUSE_UPGRADES\.\d+\.items\.[^.]+@键$")
def _gr_house(c, p, r):
    u = c.doc(GR)["HOUSE_UPGRADES"][p[1]]
    return [("need", "房子升级", "升到 %d 级要 %s 个（另 %sG）" % (p[1] + 1, u["items"][p[3]], u.get("money", 0)))]


@F(GR, r"^GIFT_ITEMS\.\d+$")
def _gr_gift_items(c, p, r):
    return [("gift", "不在礼物类别里，也能送", "")]


@F(GR, r"^PRACTICE_QUESTS\.[^.]+\.(needs|reward\.items)\.[^.]+@键$")
def _gr_practice(c, p, r):
    q = c.doc(GR)["PRACTICE_QUESTS"][p[1]]
    if p[2] == "needs":
        return [("need", "练习委托", "%s 要 %s 个（%s 天内）" % (p[1], q["needs"][p[3]], q.get("days", "?")))]
    return [("get", "练习委托奖励", "%s 给 %s 个" % (p[1], q["reward"]["items"][p[4]]))]


@F(GR, r"^TEMPLE_BASE_ITEMS\.\d+$")
def _gr_temple_base(c, p, r):
    i = p[1] + 2  # TEMPLE_REGIONS 第 3～5 项是木材、石头、纤维
    regs = c.doc(GR)["TEMPLE_REGIONS"]
    return [("need", "修惊蛰宫", "%s 要 %s 个（另 %sG）" % (x[1], x[i], x[6])) for x in regs]


@F(GR, r"^TEMPLE_REGIONS\.\d+\.5\.[^.]+@键$")
def _gr_temple(c, p, r):
    x = c.doc(GR)["TEMPLE_REGIONS"][p[1]]
    return [("need", "修惊蛰宫另要", "%s 要 %s 个%s" % (x[1], x[5][p[3]], "（先打到试炼之窟第 %s 层）" % x[7] if x[7] else ""))]


@F("config/board_requests.json", r"^requests\.\d+\.items\.\d+\.item$")
def _gr_board(c, p, r):
    t = c.doc("config/board_requests.json")["requests"][p[1]]
    return [("need", "委托板", "%s（%s）：%s" % (c.npc(t["npc"]), c.seasons(t["items"][p[3]]["seasons"]), t["text"].replace("{item}", c.nm(r.value)).replace("{n}", "几")))]


@F(GR, r"^ALTARS\.\d+\.2\.\d+$")
def _gr_altar(c, p, r):
    a = c.doc(GR)["ALTARS"][p[1]]
    return [("need", "惊蛰宫祭坛要供", "%s（祝福：%s）" % (a[1], a[3]))]


@F("config/street_errands.json", r"^errands\.\d+\.items\.[^.]+@键$")
def _gr_errand(c, p, r):
    e = c.doc("config/street_errands.json")["errands"][p[1]]
    return [("need", "街坊小事", "「%s」（%s）要交 %s 个" % (e["title"], c.npc(e["npc"]), e["items"][p[3]]))]


@F(GR, r"^GREENHOUSE_COST\.items\.\d+\.id$")
def _gr_greenhouse(c, p, r):
    g = c.doc(GR)["GREENHOUSE_COST"]
    return [("need", "修旧温室", "要 %s 个（另 %sG）" % (g["items"][p[2]]["quantity"], g.get("money", 0)))]


@F(GR, r"^SPECIMEN_FRAME$")
def _gr_frame(c, p, r):
    return [("get", "远古虫标本框", "凑齐一种远古虫整套含虫碎块后给")]


@F(GR, r"^ALTARS\.\d+\.[01]$")
def _gr_altar_misc(c, p, r):
    return [("rule", "祭坛名字同名", c.doc(GR)["ALTARS"][p[1]][1])]


# ---- 主线与收集
@F(SR, r"^achievements\.LIST\.\d+\.5\.[^.]+@键$")
def _sr_ach(c, p, r):
    a = c.doc(SR)["achievements"]["LIST"][p[2]]
    return [("get", "成就奖励", "「%s」（%s）给 %s 个" % (a[1], a[2], a[5][p[4]]))]


@F(SR, r"^grandparents\.DIGS\.[^.]+\.items\.\d+\.0$")
def _sr_dig(c, p, r):
    g = c.doc(SR)["grandparents"]["DIGS"][p[2]]
    return [("get", "照爷爷笔记挖宝", "%s·%s 挖出 %s 个" % (c.area(g.get("area")), g.get("point", ""), g["items"][p[4]][1]))]


@F(SR, r"^grandparents\.RECIPES\.[^.]+$")
def _sr_recipe(c, p, r):
    return [("get", "奶奶的菜谱页", "找到菜谱页学会做（%s）" % p[2])]


@F(SR, r"^letters\.ATTACHMENTS\.[^.]+\.[^.]+@键$")
def _sr_letter(c, p, r):
    return [("get", "信件附件", "%s 附 %s 个" % (p[2], c.doc(SR)["letters"]["ATTACHMENTS"][p[2]][p[3]]))]


@F(SR, r"^main_story\.CAGE_SINGERS\.\d+$")
def _sr_cage(c, p, r):
    return [("need", "主线", "虫笼要的鸣虫")]


@F(SR, r"^main_story\.RELIC_NOTES\.[^.]+@键$")
def _sr_relic_note(c, p, r):
    return [("rule", "古物笔记", c.doc(SR)["main_story"]["RELIC_NOTES"][p[2]])]


@F(SR, r"^main_story\.RUIN_NEEDS\.[^.]+\.\d+\.name$")
def _sr_ruin(c, p, r):
    n = c.doc(SR)["main_story"]["RUIN_NEEDS"][p[2]][p[3]]
    names = {x[0]: x[1] for x in c.doc(GR)["TEMPLE_REGIONS"]}
    return [("need", "修惊蛰宫要摆的古物", "「%s」%s" % (names.get(p[2], p[2]), "（试炼之窟第 %s 层得到）" % n["trial"] if n.get("trial") else ""))]


@F(SR, r"^main_story\.TIER_REWARDS\.[^.]+$")
def _sr_tier(c, p, r):
    return [("get", "主线奖励", "第 %s 档" % p[2])]


@F(SR, r"^museum\.HALL_REWARDS\.[^.]+\.[^.]+@键$")
def _sr_hall(c, p, r):
    halls = c.facts.get("museum", {}).get("halls", {})
    return [("get", "博物馆展厅集齐", "%s集齐给 %s 个" % (halls.get(p[2], p[2]), c.doc(SR)["museum"]["HALL_REWARDS"][p[2]][p[3]]))]


@F(SR, r"^museum\.TOTAL_REWARDS\.\d+\.2\.[^.]+@键$")
def _sr_total(c, p, r):
    t = c.doc(SR)["museum"]["TOTAL_REWARDS"][p[2]]
    return [("get", "博物馆捐满", "%s 件给 %s 个" % (t[0], t[2][p[4]]))]


@F(SR, r"^world_gates\.(GATE_NEEDS\.[^.]+|BOAT_NEEDS\.\d+)\.[^.]+@键$")
def _sr_gate(c, p, r):
    v = c.at(SR, p[:3])
    what = "修%s" % {"aoba_bridge": "青叶桥"}.get(p[2], p[2]) if p[1] == "GATE_NEEDS" else "修船"
    return [("need", "打通新地方", "%s要 %s 个（全部 %s）" % (what, v[p[3]], c.bundle(v)))]


# ---- 村民
@F(VL, r"^gift_rules\.categories\.[^.]+\.names\.\d+$")
def _vl_gift_cat(c, p, r):
    return [("gift", "礼物类别", p[2])]


@F(VL, r"^gift_rules\.universal\.[^.]+\.\d+$")
def _vl_universal(c, p, r):
    return [("gift", "全村点名", "全村通用：%s" % TIER.get(p[2], p[2]))]


@F(VL, r"^people\.[^.]+\.gifts\.[^.]+\.\d+$")
def _vl_gift(c, p, r):
    return [("gift", None, None)]  # 送礼一节按运行时的档位表整段写（gift_lines），这条只记引用


@F(VL, r"^people\.[^.]+\.duel\.favorites\.\d+$")
def _vl_duel(c, p, r):
    return [("battle", "村民斗虫爱用", c.npc(p[1]))]


@F(VL, r"^people\.[^.]+\.spouse_gifts\.\d+$")
def _vl_spouse(c, p, r):
    return [("get", "配偶早上偶尔留下", c.npc(p[1]))]


def _wish_used(c, p, r, part):
    """游戏实际用不用这一项：表里写几组候选，取第一组全找得到的（item_facts.json 的 wishes）。"""
    got = c.facts.get("wishes", {}).get(p[1], {}).get(str(p[3]), {}).get(part)
    if got is None:
        return True
    return c.items[r.key].get("rid", r.key) in got


@F(VL, r"^people\.[^.]+\.wishes\.[^.]+\.needs\.\d+\.[^.]+@键$")
def _vl_wish_need(c, p, r):
    w = c.people[p[1]]["wishes"][p[3]]
    n = w["needs"][p[5]][p[6]]
    if not _wish_used(c, p, r, "needs"):
        return [("other", "村民心愿的候选要求（前面一组找得到，游戏不用这一组）", "%s「%s」%s 个" % (c.npc(p[1]), w.get("title", ""), n))]
    return [("need", "村民心愿", "%s「%s」要 %s 个" % (c.npc(p[1]), w.get("title", ""), n))]


@F(VL, r"^people\.[^.]+\.wishes\.[^.]+\.reward\.items\.\d+\.[^.]+@键$")
def _vl_wish_reward(c, p, r):
    w = c.people[p[1]]["wishes"][p[3]]
    n = w["reward"]["items"][p[6]][p[7]]
    if not _wish_used(c, p, r, "reward"):
        return [("other", "村民心愿谢礼的候选（前面一组找得到，游戏不给这一组）", "%s「%s」%s 个" % (c.npc(p[1]), w.get("title", ""), n))]
    return [("get", "村民心愿谢礼", "%s「%s」给 %s 个（另 %sG）" % (c.npc(p[1]), w.get("title", ""), n, w["reward"].get("money", 0)))]


# ---- 邮件
@F("config/npc_mail.json", r"^letters\.\d+\.attachments\.[^.]+@键$")
def _mail(c, p, r):
    m = c.doc("config/npc_mail.json")["letters"][p[1]]
    kinds = c.doc("config/npc_mail.json").get("kinds", {})
    kind = kinds.get(m.get("kind", ""), m.get("kind", ""))
    if isinstance(kind, dict):
        kind = kind.get("name", m.get("kind", ""))
    return [("get", "村民来信附带", "%s的信（%s）附 %s 个" % (c.npc(m.get("npc", "")), kind or "信", m["attachments"][p[3]]))]


# ---- 摆设、内容登记
@F("config/home_layouts.json", r"^[^.]+\.defaults\.\d+\.0$")
def _home(c, p, r):
    return [("rule", "自己家开局摆着", "房子 %s 级的格局" % p[0])]


@F("config/seats.json", r"^families\.[^.]+@键$")
def _seat(c, p, r):
    return [("use", "能坐", "姿势 %s" % c.doc("config/seats.json")["families"][p[1]].get("pose", ""))]


@F("config/spouse_rooms.json", r"^people\.[^.]+\.\d+\.name$")
def _spouse_room(c, p, r):
    return [("rule", "配偶房的摆设和它同名", c.npc(p[1]))]


@F("config/decor_rules.json", r"^kinds\.[^.]+\.(name|node)$")
def _decor(c, p, r):
    return [("rule", "地图上的背景装饰也叫这个名字", p[1])]


@F("config/content_registry.json", r".")
def _registry(c, p, r):
    return [("other", "内容登记 config/content_registry.json（存档、美术按它对编号）", ".".join(map(str, p[:2])))]


@F("config/reference_catalog.json", r".")
def _reference(c, p, r):
    return [("other", "原件引用目录 config/reference_catalog.json（读档校验用）", ".".join(map(str, p[:2])))]


# ---- 斗虫、虫子养成
@F(BR, r".")
def _battle(c, p, r):
    sec = p[0] if p[0] != "skills" else "skills"
    label = {"dojo": "斗虫馆", "families": "家族", "passives": "被动", "rival_tiers": "对手档", "skills": "招式"}.get(p[0], p[0])
    if p[0] == "dojo" and len(p) >= 3 and p[1] in ("REWARDS", "CUP_PRIZES") and r.is_key:
        e = c.at(BR, p[:3])
        return [("get", "斗虫奖品", "%s：%s" % (e.get("title", "斗虫大会第 %s 名" % p[2] if p[1] == "CUP_PRIZES" else ""), c.bundle(e.get("items", {}))))]
    if p[0] == "dojo" and (p[1] == "HALL_TROPHY" or (p[1] == "CHALLENGES" and p[-1] == "trophy")):
        e = c.at(BR, p[:3]) if p[1] == "CHALLENGES" else {}
        return [("get", "斗虫奖杯", e.get("name", "斗虫馆名人堂") if e else "斗虫馆名人堂")]
    tail = "·".join(str(x) for x in p[1:3 if r.is_key else 3] if not isinstance(x, int))
    val = c.at(BR, p) if r.is_key else ""
    brief = json.dumps(val, ensure_ascii=False) if val != "" else ""
    return [("battle", "斗虫·%s" % label, "%s%s" % (tail, "：" + brief[:160] if brief else ""))]


@F(IR, r"^SUPERNATURAL\.[^.]+\.item$")
def _ir_super_item(c, p, r):
    s = c.doc(IR)["SUPERNATURAL"][p[1]]
    return [("use", "引出超自然虫", "%s：%s" % (p[1], s.get("text", "")))]


@F(IR, r".")
def _insect_rules(c, p, r):
    label = {"ANCIENT_PIECES": "远古虫碎块", "ANCIENT_WEIGHTS": "远古虫权重", "DIETS": "食性", "INSECT_DIETS": "食性", "LENGTHS_MM": "体长（毫米）",
             "SINGERS": "鸣虫", "SKILLS": "会的招式", "SONGS": "鸣唱", "SPIRIT_CODEX": "超自然图鉴", "SUPERNATURAL": "超自然虫",
             "GOLDEN": "金色虫", "TRADE_SKIP": "不能交换", "FOUND_CHANCE": "找到虫的机会"}.get(p[0], p[0])
    if p[0] == "SKILLS":
        return [("battle", "会的招式", str(p[1]))]
    if r.is_key and len(p) == 2:
        v = c.doc(IR)[p[0]][p[1]]
        return [("battle", label, json.dumps(v, ensure_ascii=False)[:160])]
    return [("battle", label, ".".join(str(x) for x in p[1:]) if len(p) > 1 and not isinstance(p[-1], int) else "")]


# ---------------------------------------------------------------- 整理

def classify(c, refs):
    """每条引用 → (物品键, 分节, 标签, 内容)。认不得的进 other。"""
    out = collections.defaultdict(lambda: collections.defaultdict(lambda: collections.OrderedDict()))
    claimed = 0
    for r in refs:
        dotted = r.dotted()
        lines = None
        for f, rx, fn in FMT:
            if f == r.file and rx.search(dotted):
                lines = fn(c, list(r.path), r)
                break
        if lines is None:
            lines = [("other", "%s %s" % (c.titles.get(r.file, ""), r.file), dotted)]
        else:
            claimed += 1
        for sec, label, val in lines:
            if label is None:
                continue
            bucket = out[r.key][sec].setdefault(label, [])
            if val not in bucket:
                bucket.append(val)
    return out, claimed


def ref_index(c, refs):
    """物品键 → [[文件, 归一路径, 条数]…]（总览的“数据出处”一节和测试都用它）。"""
    cnt = collections.defaultdict(collections.Counter)
    for r in refs:
        cnt[r.key][(r.file, norm_path(r.path, c) + ("@键" if r.is_key else ""))] += 1
    return {k: [[f, p, n] for (f, p), n in sorted(v.items())] for k, v in cnt.items()}


# ---------------------------------------------------------------- 一样东西的全部资料

TOKEN_CLS = {"@veg": ["veg"], "@fruit": ["fruit", "fruitveg"], "@fish": ["fish"], "@ore": ["ore"], "@junk": ["junk"]}  # runtime/item_catalog.gd 的 matches
FIELD = {"price": None, "buy": None, "name": None, "rid": None, "cls": None, "icon": None, "map": None, "codex": "有图鉴图", "rig": "有斗虫骨架",
         "texture": None, "tree_art": None, "on_tree": None, "icon_from": None, "grows": None,
         "energy": "料理表写的体力", "learn": "怎么学会", "unlock": "上架条件", "shop": "在哪家店卖", "skill_level": "要钓鱼技能等级",
         "set": "套组编号", "set_name": "套组", "style": "风格", "size": "占地（格）", "layer": "摆放层", "dirs": "能转几个方向", "outdoor": "放在户外",
         "tool": "工具种类", "tier": "工具等级", "note": "备注", "prize": "奖品（不在店里卖）", "start": "开局就有", "aliases": "别名"}
FISH_F = {"stars": "星级", "difficulty": "难度", "style": "性格", "signature": "招牌动作", "size_cm": "尺寸（厘米）"}
INSECT_F = {"element": "属性", "stars": "星级", "size": "体型", "size_scale": "体型倍数", "style": "打法", "passive": "被动", "methods": "捉法",
            "body": "身体", "stats_base": "初始八项", "stats_growth": "每级成长", "form": "形态"}
DECOR_SHOP = "森田木工坊"


def _v(v):
    if isinstance(v, bool):
        return "是" if v else "否"
    if isinstance(v, list) and all(not isinstance(x, (list, dict)) for x in v):
        return "、".join(_v(x) for x in v)
    if isinstance(v, dict) and all(not isinstance(x, (list, dict)) for x in v.values()):
        return "，".join("%s %s" % (k, _v(x)) for k, x in v.items())
    if isinstance(v, (list, dict)):
        return json.dumps(v, ensure_ascii=False)
    return str(v)


def unlock_name(c, code):
    code = str(code)
    m = re.fullmatch(r"fishing_lv(\d+)", code)
    if m:
        return "钓鱼 %s 级" % m.group(1)
    if code == "winter_seeds":
        return "交完博物笔记秋之章（冬季种子）"
    m = re.fullmatch(r"([a-z]+)_heart_(\d+)", code)
    if m:
        who = next((p["name"] for nid, p in c.people.items() if nid.split(".")[-1].startswith(m.group(1))), m.group(1))
        return "%s %s 心" % (who, m.group(2))
    return c.unlock_text(code)


def _hours(hours):
    out = []
    for h in hours or []:
        a, b = int(h[0]), int(h[1])
        out.append("%d点～次日%d点" % (a, b - 24) if b > 24 else "%d～%d点" % (a, b))
    return "、".join(out) if out else "全天"


def own_lines(c, key):
    """物品表里这样东西自己的字段（季节、成熟天数、鱼虫的属性、摆设占地……），一个不落。"""
    it = c.items[key]
    out = []
    cls = it.get("cls", "")
    out.append(("rule", "类别", "%s（物品表 cls=%s，运行时类别 %s）" % (c.d.cls_names.get(cls, cls), cls, c.d.category.get(cls, "—"))))
    if "crop" in it:
        cr = it["crop"]
        st = cr.get("stage_days") or []
        out.append(("rule", "种植", "季节 %s；%s 天熟%s；%s；种子价 %sG" % (
            c.seasons(cr.get("seasons")), cr.get("days", "?"), "（各阶段 %s 天）" % "、".join(map(str, st)) if st else "",
            "收完 %s 天后再结" % cr["regrow"] if int(cr.get("regrow", 0)) else "收完就没了", cr.get("seed_price", "?"))))
        for k, v in cr.items():
            if k not in ("seasons", "days", "stage_days", "regrow", "seed_price"):
                out.append(("rule", "种植·%s" % k, _v(v)))
    if "tree" in it:
        t = it["tree"]
        out.append(("rule", "果树", "结果季节 %s；%s" % (c.seasons(t.get("seasons")), "；".join("%s %s" % (k, _v(v)) for k, v in t.items() if k != "seasons"))))
    if "forage" in it:
        f = it["forage"]
        out.append(("get", "野外采集", "%s；%s" % (c.seasons(f.get("seasons")), "、".join(c.area(a) for a in f.get("areas", [])) or "—")))
        for k, v in f.items():
            if k not in ("seasons", "areas"):
                out.append(("rule", "采集·%s" % k, _v(v)))
    if "fish" in it:
        f = it["fish"]
        out.append(("rule", "鱼", "；".join("%s %s" % (FISH_F.get(k, k), _v(v)) for k, v in f.items() if k not in ("waters", "seasons", "hours", "weather"))))
        out.append(("get", "钓鱼", "表里写：%s；%s；%s；天气 %s（实际在哪钓得到见“在哪”一栏和“鱼的出没”页）" % (
            "、".join(c.d.water_names.get(w, w) for w in f.get("waters", [])), c.seasons(f.get("seasons")), _hours(f.get("hours")), {"any": "不限", "sun": "晴天", "rain": "雨天", "storm": "雷雨天", "snow": "下雪"}.get(str(f.get("weather")), f.get("weather", "")))))
    if "insect" in it:
        f = it["insect"]
        out.append(("battle", "虫的属性", "；".join("%s %s" % (INSECT_F.get(k, k), _v(v)) for k, v in f.items() if k not in ("where", "seasons", "hours"))))
        out.append(("get", "捉虫", "表里写：%s；%s；%s；捉法 %s（实际在哪捉得到见“在哪”一栏和“虫的出没”页）" % (
            "、".join(c.area(a) for a in f.get("where", [])), c.seasons(f.get("seasons")), _hours(f.get("hours")), "、".join(f.get("methods", [])))))
    if cls == "tool" and int(it.get("tier", 0)) > 0:
        u = c.doc_items.get("tool_upgrades", {}).get(str(it["tier"]))
        if u:
            out.append(("get", "铁匠铺升级", "上一级%s升到%s级：%s×%s、%sG，%s 天" % (it.get("tool", ""), c.d.tool_level(it["tier"]), c.nm(u.get("material", "")),
                                                                     u.get("count", "?"), u.get("gold", "?"), u.get("days", "?"))))
    if it.get("grows"):
        g = c.items.get(it["grows"], {})
        days = g.get("tree", {}).get("grow_days") if "tree" in g else g.get("crop", {}).get("days")
        out.append(("use", "能种", "种下长成%s（%s 天%s）" % (g.get("name", it["grows"]), days or "?", "，果树" if "tree" in g else "")))
    for k, v in it.items():
        if k in ("crop", "tree", "forage", "fish", "insect") or (k in FIELD and FIELD[k] is None):
            continue
        if k == "unlock":
            v = unlock_name(c, v)
        elif k == "learn":
            v = c.d.learn(v)
        elif k == "shop":
            v = c.doc_items["shops"].get(v, {}).get("name", v)
        elif k == "tier":
            v = c.d.tool_level(v)
        elif k in ("codex", "rig"):
            v = ""
        out.append(("rule", FIELD.get(k) or k, _v(v)))
    return out


def fact_lines(c, key):
    """游戏运行时算的：价格、商店、吃、喂虫、博物馆、按主料分的成品、写类别的配方。"""
    it = c.items[key]
    rid = it.get("rid", key)
    f = c.facts
    out = []
    meta = f.get("meta", {}).get(rid, {})
    cat = meta.get("category", "")
    p = int(it.get("price", 0))
    cls = it.get("cls", "")
    if cls in c.d.not_items:
        out.append(("price", "出货", "不是背包物品（%s）" % ("活物，进虫箱" if cls == "insect" else "界面用图")))
    elif p <= 0:
        out.append(("price", "出货", "不能卖（售价 0）"))
    else:
        ship = c.d.category.get(cls, "") in c.d.shippable
        if meta.get("quality_price_mode") == "fixed":
            prices = "%dG（不分品质）" % p
        else:
            prices = "、".join("%s %dG" % (n, p * u // 4) for n, u in QUALITY)
        out.append(("price", "出货箱" if ship else "售价（不能放出货箱）", prices))
        shops = [s["name"] for s in f.get("shops", {}).values() if cat and cat in s.get("accepts_categories", [])]
        if shops:
            out.append(("price", "直接卖给店（出货价的一半）", "%s：%s" % ("、".join(shops), "、".join("%s %dG" % (n, p * u // 4 // 2) for n, u in QUALITY))))
    offered = False
    for o in f.get("offers", []):
        if o.get("item") != rid:
            continue
        offered = True
        bits = ["%sG" % o.get("price")]
        ss = o.get("seasons") or []
        bits.append("四季都卖" if len(ss) == 4 else "只在%s季卖" % "、".join(SEASON.get(s, s) for s in ss))
        if o.get("required_unlocks"):
            bits.append("要先" + "、".join(unlock_name(c, u) for u in o["required_unlocks"]))
        out.append(("price", "商店买", "%s %s" % (o.get("source_shop_name", o.get("shop")), "，".join(bits))))
    if cls in ("furniture", "decor", "wallpaper", "floor", "path"):
        price = it.get("buy", p * 2)
        where = c.doc_items["shops"].get(it["shop"], {}).get("name", it["shop"]) if it.get("shop") else DECOR_SHOP
        out.append(("price", "家具装饰店", "%s %sG%s%s" % (where, price, "（上架：%s）" % unlock_name(c, it["unlock"]) if it.get("unlock") else "",
                                                    "；奖品，不在店里卖" if it.get("prize") else "")))
    elif "buy" in it and not offered:
        out.append(("price", "物品表标的买价", "%sG（没有店上架这件）" % it["buy"]))
    for sk, sv in c.items.items():  # 作物、果树：种子（树苗）在哪买
        if sv.get("grows") == key:
            for o in f.get("offers", []):
                if o.get("item") == sv.get("rid", sk):
                    ss = o.get("seasons") or []
                    out.append(("price", "种子买价", "%s：%s %sG，%s" % (sv["name"], o.get("source_shop_name", o.get("shop")), o.get("price"),
                                                                 "四季都卖" if len(ss) == 4 else "只在%s季卖" % "、".join(SEASON.get(x, x) for x in ss))))
    for mid, m in f.get("made", {}).items():
        if m.get("made_of") == rid:
            out.append(("price", "加工后", "%s 出货 %sG" % (m["name"], m["price"])))
            out.append(("use", "放进机器做成", "%s（出货 %sG）" % (m["name"], m["price"])))
    food = f.get("foods", {}).get(rid)
    if food:
        out.append(("use", "能吃", "体力 +%s、生命 +%s" % (food["stamina"], _num(food["health"]))))
    dish = f.get("dishes", {}).get(rid)
    if dish:
        b = dish.get("buff") or []
        if b:
            fmt = BUFF.get(b[0], b[0] + " %s")
            val = b[1] * 100 if "%%" in fmt else b[1]
            out.append(("use", "吃了的增益", "%s，%d 小时" % (fmt % val, int(b[2]) // 60)))
        if dish.get("cookware"):
            out.append(("use", "做的时候要厨具", COOKWARE.get(dish["cookware"], dish["cookware"])))
        if dish.get("basic"):
            out.append(("use", "做法", "开局就会做"))
    feed = f.get("insect_foods", {}).get(rid)
    if feed:
        out.append(("battle", "能喂虫", "练%s、经验 %s、亲密 +%s%s" % ("、".join("%s+%s" % kv for kv in feed["training"].items()), feed["xp"], feed["affection"],
                                                            "（暂定）" if feed.get("provisional") else "")))
    hall = f.get("museum", {}).get("index", {}).get(rid)
    if hall:
        out.append(("use", "能捐博物馆", f["museum"]["halls"].get(hall, hall)))
    for table, sec_label in (("recipes", "做料理"), ("craft", "做东西")):
        for k, rec in c.doc_items.get(table, {}).items():
            for tok, n in rec.get("in", {}).items():
                if tok in TOKEN_CLS and cls in TOKEN_CLS[tok]:
                    out.append(("use", sec_label, "%s（%s×%s；全部材料 %s）" % (c.nm(k), c.d.stuff(tok), n, c.bundle(rec["in"]))))
    return out


def _num(x):
    x = float(x)
    return str(int(x)) if x == int(x) else ("%.1f" % x)


def gift_lines(c, key):
    rid = c.items[key].get("rid", key)
    g = c.facts.get("gifts", {})
    if not g:
        return []
    if rid not in c.giftable:
        return [("gift", "能不能送", "不能当礼物（不在礼物类别里，或是工具）")]
    # 每个村民的档位按 gift_codes 压成一串，网页打开详情时还原成“最爱 n 人：名字……”这几行（省体积，名字一个不少）
    return [("gift", "@每个村民", "")]


GIFT_CODE = {"love": "L", "like": "l", "neutral": "n", "dislike": "d", "hate": "h"}


def gift_codes(c):
    """{"names": [村民名…], "tiers": [[代码, 档名, 好感]…], "rule": 一句规则, "codes": {物品键: 每个村民一个字母}}（能送礼的才有）。"""
    g = c.facts.get("gifts", {})
    if not g:
        return {}
    rules = c.doc(VL)["gift_rules"]
    vals = rules.get("values", {})
    ids = list(g["people"])
    codes = {}
    for key, it in c.items.items():
        rid = it.get("rid", key)
        if rid in c.giftable:
            codes[key] = "".join(GIFT_CODE[g["people"][n]["map"].get(rid) or g["universal"].get(rid, "neutral")] for n in ids)
    rule = "生日当天 ×%s；每人每天 %s 次、每周 %s 次；定档顺序：%s" % (rules.get("birthday_multiplier", "?"), rules.get("per_day", "?"),
                                                           rules.get("per_week", "?"), rules.get("order", ""))
    return {"names": [g["people"][n]["name"] for n in ids], "tiers": [[GIFT_CODE[t], TIER[t], vals.get(t, 0)] for t in GIFT_CODE],
            "rule": rule, "codes": codes}


def details(c, key, classified):
    """一样东西的全部资料：[[分节名, [[标签, 内容]…]]…]，分节按 SECTIONS 的顺序。"""
    secs = collections.OrderedDict((s, collections.OrderedDict()) for s, _ in SECTIONS)
    for sec, label, val in fact_lines(c, key) + own_lines(c, key) + gift_lines(c, key):
        b = secs[sec].setdefault(label, [])
        if val not in b:
            b.append(val)
    for sec, labels in classified.get(key, {}).items():
        for label, vals in labels.items():
            b = secs[sec].setdefault(label, [])
            for v in vals:
                if v not in b:
                    b.append(v)
    return [[SEC_NAME[s], [[lb, "；".join(v for v in vals if v)] for lb, vals in labels.items()]] for s, labels in secs.items() if labels]


def brief(det, name, limit=4):
    """一节的摘要（主表一格里放的）：前几条“标签：内容”，多的写“…另 n 条，点“详情”看全部”。"""
    for sec, rows in det:
        if sec == name:
            lines = [(lb + ("：" + v if v else "")) for lb, v in rows]
            short = [ln if len(ln) <= 70 else ln[:68] + "…" for ln in lines[:limit]]
            if len(lines) > limit:
                short.append("…另 %d 条，点“详情”看全部" % (len(lines) - limit))
            return "\n".join(short)
    return "—"
