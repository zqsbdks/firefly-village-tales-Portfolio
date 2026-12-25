#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""全物品总览生成脚本（2026-11-14，用户要求“把游戏里所有东西做成一张带小图的表”）。

分四大类，各一个分页：
  1. 物品：config/items_v2.json 的全部物品（背包里能拿的东西）。
  2. 地上能碰的东西：config/world_objects.json 的全部（障碍、每天补的杂物、野树、树桩、翻找点、矿洞石头……），
     加上各种野树、作物、果树、摆在地上的设备、农场建筑、代码里直接画的可互动点。
  3. 背景装饰：runtime/tile_maps.gd 登记的全部地图场景里，摆设层、贴地层摆的装饰，一种一行（2026-11-15 起照背景规则表
     config/decor_rules.json 分种：节点名里的类别 + 图）。名字、挡不挡路、挡哪几格、前后遮挡、影子、四季、能不能互动（出货、看信、
     坐下、开门……去哪段代码）都从表里来（读表 map_rules.py，同游戏的 runtime/map_rules.gd），只有“在哪、几处”从地图场景数。
     表里没有的种类（新摆的图还没进表）照旧按图起名，挡路栏写“规则表里没有”。地图上摆的能砍的树算第 2 类（野树各行）。
  4. 地板地面：地面类型和纹理、玩家地砖、耕地、高台崖壁、桥和补地图、室内地板墙纸、能买的地板墙纸小路；
     地面、地砖、耕地的规则按规则表 ground 一节写的位置（map_defs.gd）读。
  7～11. 天气节日、基础数值（含钓鱼手感）、矿洞、奖励、斗虫（2026-11-15 规则表统一）：从表目录 config/rules_index.json 登记的规则表读
     （rules_pages.py）。网页记下这些表内容的数据指纹（rules_pages.data_fingerprint），测试 tests/tools/test_rules_overview.py
     重算对不上就报“数据改了总览没重跑”。
  5、6. 鱼的出没、虫的出没（2026-11-15）：每种鱼、虫的每一种抓法一行（水域或捉法、地点、季节、时段、天气、星级、特殊条件），
     能按季节、天气、时段、地点、水域或捉法、星级筛。不在这里另算，读 tools/qa/catch_audit/catch_table.json
     （tools/qa/catch_audit/run_catch_audit.gd 照游戏实际的读法算好写出），表里记的规则文件改过时会提醒先重跑它。
     物品页鱼、虫的“在哪”一列也换成这张表里实际抓得到的地方。

所有内容都从游戏实际在用的数据和图读出来，不手写；改表、换图、改地图后重跑就更新。
每行最后一列写这一行的数据出处，方便回查。

用法（项目根目录）：
    Godot_console --headless --path . -s res://tools/qa/catch_audit/run_catch_audit.gd   （鱼、虫的规则或地图改过时先跑）
    uv run --offline --with pillow python tools/qa/world_catalog/build_overview.py
    加 --sample 20 另外打印随机 20 行和它们的出处（抽查用），--seed 定随机种子。
输出：reports/全物品总览/全物品总览.html（单文件；图压成 WebP 内嵌，小图 48 像素，点开看大图；
整个文件超过 16 MB 时自动把大图改小）。
"""
import argparse
import base64
import collections
import datetime
import hashlib
import io
import json
import random
import re
import struct
import subprocess
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from map_rules import MapRules, TABLE as RULES_TABLE, gd_const, gd_literal  # noqa: E402,F401  背景和地面规则的读表入口（同 runtime/map_rules.gd）
import rules_pages  # noqa: E402  规则表的几页和数据指纹（表目录 config/rules_index.json）
import item_refs  # noqa: E402  物品反查：每样东西在各张表里的全部引用、运行时算的价格送礼这些（2026-11-15）

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "reports" / "全物品总览" / "全物品总览.html"
LIMIT_BYTES = 16 * 1000 * 1000  # 2026-11-15 主管定 16 MB 以内（原来 15 MB）
THUMB_PX = 48
BIG_STEPS = [384, 320, 256, 224, 192, 160, 128, 96]
SCRIPT = "tools/qa/world_catalog/build_overview.py"
DECOR_NAMES = "tools/qa/world_catalog/decor_names.json"  # 背景装饰中文名对照表

SOURCES = []  # 读过的数据文件，写进网页的“数据来源”


def note_source(path, why=""):
    for s in SOURCES:
        if s[0] == path:
            return
    SOURCES.append((path, why))


def read_text(path, why=""):
    note_source(path, why)
    return (ROOT / path).read_text(encoding="utf-8")


def read_json(path, why=""):
    return json.loads(read_text(path, why))


def res(p):
    return str(p or "").replace("res://", "", 1)


def is_file(p):
    return bool(p) and (ROOT / p).is_file()


def has_cjk(s):
    return re.search(r"[一-鿿]", s or "") is not None


def rng(lo, hi):
    return str(lo) if int(lo) == int(hi) else "%s～%s" % (lo, hi)


# ---------------------------------------------------------------- GDScript 常量读取
# gd_const、gd_literal（读 GDScript 里 `const NAME := 字面量`）在 map_rules.py 里，读表入口和总览共用一份。


# ---------------------------------------------------------------- 地图场景读取

def parse_scene(path):
    text = (ROOT / path).read_text(encoding="utf-8")
    ext = {}
    for m in re.finditer(r'\[ext_resource type="([^"]+)"[^\]]*?path="([^"]+)"[^\]]*?id="([^"]+)"', text):
        ext[m.group(3)] = (m.group(1), res(m.group(2)))
    nodes, root = [], None
    for block in re.split(r"\n(?=\[)", text):
        if not block.startswith("[node"):
            continue
        head = block.split("\n", 1)[0]
        name = re.search(r'name="([^"]*)"', head).group(1)
        par = re.search(r'parent="([^"]*)"', head)
        node = {"name": name, "parent": par.group(1) if par else None, "block": block,
                "props": dict(re.findall(r"^([a-z_]+) = (.*)$", block, re.M))}
        if node["parent"] is None:
            root = node
        nodes.append(node)
    return {"path": path, "ext": ext, "nodes": nodes, "root": root}


def scene_res(scene, value, kind):
    m = re.match(r'ExtResource\("([^"]+)"\)', value or "")
    if m and m.group(1) in scene["ext"] and scene["ext"][m.group(1)][0] == kind:
        return scene["ext"][m.group(1)][1]
    return ""


def vec(value, default):
    m = re.match(r"Vector2i?\(([-\d.e]+), ([-\d.e]+)\)", value or "")
    return (float(m.group(1)), float(m.group(2))) if m else default


def gstr(value):
    m = re.match(r'"(.*)"$', value or "")
    return m.group(1) if m else ""


def tile_cells(node):
    """TileMapLayer 的 tile_map_data：2 字节格式号，之后每格 12 字节（x、y、来源、图块 x、图块 y、变体）。"""
    m = re.search(r"tile_map_data = PackedByteArray\(([^)]*)\)", node["block"])
    if not m:
        return []
    body = m.group(1).strip()
    raw = base64.b64decode(body.strip('"')) if body.startswith('"') else bytes(int(x) for x in body.split(",") if x.strip())
    out = []
    for i in range((len(raw) - 2) // 12):
        x, y, _src, ax, ay, _alt = struct.unpack_from("<hhHHHH", raw, 2 + i * 12)
        out.append((x, y, ax, ay))
    return out


_size_cache = {}


def image_size(path):
    if path not in _size_cache:
        try:
            with Image.open(ROOT / path) as im:
                _size_cache[path] = im.size
        except Exception:
            _size_cache[path] = (0, 0)
    return _size_cache[path]


# ---------------------------------------------------------------- 读全部数据

class Data:
    def __init__(self):
        self.items_doc = read_json("config/items_v2.json", "物品总表：全部物品、机器、制作、菜谱、商店、牲畜、建筑、工具升级")
        self.items = self.items_doc["items"]
        self.wo = read_json("config/world_objects.json", "地上能碰的东西总表：怎么打、敲几下、掉什么、会不会再有、挡不挡路")
        self.catalog = read_json("assets/clear_farm/standard_v1/catalog.json", "地上物件图册（图名 → 图）")["assets"]
        self.variants = read_json("config/art_variants.json", "登记图（scenery: 开头的图、室内美术说明）")["objects"]
        self.index_files = read_json("assets/items/index.json", "物品图索引（作物阶段、果树、机器地图图）")["files"]
        self.npc_index = read_json("assets/map_interior/npc/index.json", "村民室内摆设的中文名")
        self.loc = {}
        for f in sorted((ROOT / "config/localization").glob("*.json")):
            for k, v in json.loads(f.read_text(encoding="utf-8")).get("entries", {}).items():
                self.loc[k] = v.get("zh", "")
        note_source("config/localization/*.json", "文本表：地上物件名字、季节名")
        cat_gd = read_text("runtime/item_catalog.gd", "物品运行时类别、不算背包物品的类别、能不能出货、作物阶段名")
        self.category = gd_const(cat_gd, "CATEGORY")
        self.not_items = gd_const(cat_gd, "NOT_ITEMS")
        self.shippable = gd_const(cat_gd, "SHIPPABLE")
        self.crop_stages = gd_const(cat_gd, "CROP_STAGES")
        self.skill_alias = gd_const(cat_gd, "SKILL_NAMES")
        self.cls_names = gd_const(read_text("tools/data/build_content_ledger.gd", "物品小类的中文名 CLS_NAMES"), "CLS_NAMES")
        cfg = read_text("runtime/game_config.gd", "工具等级名、技能名")
        self.tool_levels = gd_const(cfg, "TOOL_LEVEL_NAMES")
        self.skill_names = {}
        for m in re.finditer(r'"skills":(\{[^{}]*\})', cfg):  # 第一处是空字典，取写了中文名的那处
            if has_cjk(m.group(1)):
                self.skill_names = json.loads(m.group(1))
                break
        self.any_tools = gd_const(read_text("runtime/world_objects.gd", "地上物件读表模块：any 指哪几样工具"), "ANY_TOOLS")
        self.water_names = gd_const(read_text("runtime/fishing_ecology_catalog.gd", "钓鱼水域中文名"), "LOCATION_NAMES")
        farm_gd = read_text("ui/clear_farm/farm.gd", "野树树桩、芽小苗小树的图")
        self.wild_stump_art = res(gd_const(farm_gd, "WILD_STUMP_ART"))
        # 2026-11-15 起芽、小苗、小树画各树种自己的四季阶段图：res://assets/map_world/<季节>/wildtree_<树种图名>_<阶段>.png
        self.wild_stage_art = res(gd_const(farm_gd, "WILD_STAGE_ART"))
        # 背景和地面的规则：同一个读表入口（map_rules.py，和游戏的 runtime/map_rules.gd 读同一张表）。
        self.rules = MapRules(ROOT)
        note_source(RULES_TABLE, "背景装饰规则表：每种装饰的名字、挡不挡路、挡哪几格、前后遮挡、影子、四季、能不能互动（读表 tools/qa/world_catalog/map_rules.py）")
        defs = read_text(self.rules.ground_source, "地面类型、玩家地砖、耕地（规则表 ground 一节指的位置）、室内墙纸地板")
        self.cols = int(re.search(r"^const COLS := (\d+)", defs, re.M).group(1))
        self.ground_kinds = self.rules.ground_kinds()
        self.floor_kinds = self.rules.floor_kinds()
        self.tilled_kinds = self.rules.tilled_kinds()
        self.wallpapers = gd_const(defs, "WALLPAPERS")
        self.indoor_floors = gd_const(defs, "INDOOR_FLOORS")
        cw = read_text("runtime/clear_world.gd", "地图中文名")
        self.area_names = dict(re.findall(r'^\s*"([a-z0-9_]+)": \{"name": "([^"]+)"', cw, re.M))
        self.tile_targets = gd_const(cw, "TILE_TARGETS")  # 门、出口写的去处 → 地图编号
        self.locked_doors = gd_const(cw, "LOCKED_DOORS")  # 锁着的门写的去处 → 按互动键时的提示（文本表键）
        self.decor_names = read_json(DECOR_NAMES, "背景装饰中文名对照表（别处查不到中文名的图，每条写了出处）")["names"]
        tm = read_text("runtime/tile_maps.gd", "游戏认得的全部地图场景")
        self.map_list = re.findall(r'"([a-z0-9_]+)": \{"scene": "res://([^"]+)"', tm)
        self.seasons = {s: self.loc.get("diary.season." + s, s) for s in ("spring", "summer", "autumn", "winter")}
        # 查找表
        self.by_rid = {}
        self.by_name = {}
        for k, v in self.items.items():
            self.by_rid.setdefault(v.get("rid", k), k)
            self.by_name.setdefault(v["name"], k)
        self.legacy = self.items_doc.get("legacy", {}).get("kept", {})
        self.index_by_item = collections.defaultdict(list)
        for f in self.index_files:
            self.index_by_item[f.get("item", "")].append(f)
        self.item_by_map = {}
        for k, v in self.items.items():
            if v.get("map"):
                self.item_by_map.setdefault(v["map"], k)
        self.variant_note = {}
        for oid, rec in self.variants.items():
            for var in rec.get("variants", []):
                self.variant_note.setdefault(res(var.get("path", "")), (oid, rec.get("note", "")))
        self.npc_title = {res(v.get("path", "")): v.get("title", "") for v in self.npc_index.values() if isinstance(v, dict)}
        self.art_names = self._art_names()
        self.scenes = []
        for mid, path in self.map_list:
            if is_file(path):
                sc = parse_scene(path)
                sc["id"] = mid
                rp = sc["root"]["props"] if sc["root"] else {}
                sc["indoor"] = rp.get("indoor") == "true"
                sc["name"] = self.area_names.get(mid) or re.sub(r"（灰盒）$", "", gstr(rp.get("map_name", ""))) or mid
                self.scenes.append(sc)
        note_source("tools/art/map_grid/scenes/*.tscn、tools/art/farm_formal/farm_formal_graybox.tscn",
                    "地图场景：摆设层、贴地层、桥码头层的图，地面数据、高台数据，门，室内墙纸地板")
        self.map_name = {sc["id"]: sc["name"] for sc in self.scenes}
        self.catch_where = {}  # 物品键 → 鱼、虫实际在哪抓（catch_rows 填）

    def _art_names(self):
        """美术出图清单（art_work/**/*.json）里写的中文名：{"name": 中文, "key": 图名} 或 {"name": 图名, "use": 中文} 这类。"""
        out = {}
        files = sorted(p for p in (ROOT / "art_work").rglob("*.json") if p.stat().st_size < 4_000_000)

        def walk(o):
            if isinstance(o, dict):
                stems = [str(o[k]) for k in ("key", "name", "id") if isinstance(o.get(k), str) and re.fullmatch(r"[A-Za-z0-9_\-]+", o[k])]
                for k in ("path", "file"):
                    if isinstance(o.get(k), str) and o[k].endswith(".png"):
                        stems.append(Path(o[k]).stem)
                label = next((o[k] for k in ("title", "name", "label", "cn", "use") if isinstance(o.get(k), str) and has_cjk(o[k]) and len(o[k]) <= 24), "")
                if label:
                    for s in stems:
                        out.setdefault(s, label)
                # 出图记录：提示词里 ①②③… 的名字和处理命令里“图名:尺寸”按顺序一一对应
                if isinstance(o.get("prompt"), str) and isinstance(o.get("processing"), str):
                    names = re.findall(r"[①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯]\s*([^：:，,（(；;]{1,16})", o["prompt"])
                    keys = re.findall(r"([a-z][a-z0-9_]+):\d+", o["processing"])
                    if names and len(names) == len(keys):
                        for k, n in zip(keys, names):
                            out.setdefault(k, n.strip())
                for v in o.values():
                    walk(v)
            elif isinstance(o, list):
                for v in o:
                    walk(v)
        for p in files:
            try:
                walk(json.loads(p.read_text(encoding="utf-8")))
            except Exception:
                continue
        note_source("art_work/**/*.json", "美术出图清单：英文图名对应的中文名（只用来给背景装饰起名）")
        return out

    # ---- 名字
    def item_key(self, value):
        value = str(value)
        if value in self.items:
            return value
        return self.by_rid.get(value) or self.by_name.get(value, "")

    def item_name(self, value):
        k = self.item_key(value)
        if k:
            return self.items[k]["name"]
        if value in self.legacy:
            return self.legacy[value].get("name", value)
        return "%s（物品表里没找到）" % value

    def area(self, mid):
        mid = self.tile_targets.get(mid, mid)
        return self.map_name.get(mid) or self.area_names.get(mid) or "%s（现在的地图里没有）" % mid

    def door_open(self, target):
        """门进得去：写的去处是登记过的地图（或自己家）。进不去的游戏里按“锁着的门”处理（clear_world.gd 的 tile_shut_door_at）。"""
        mid = self.tile_targets.get(target, target)
        return mid in self.map_name or mid == "home"

    def season_list(self, seasons):
        return "、".join(self.seasons.get(s, s) for s in seasons) if seasons else "—"

    def tool_level(self, n):
        n = int(n)
        return self.tool_levels[n] if 0 <= n < len(self.tool_levels) else str(n)

    def stuff(self, value, output=False):
        """配方里的一样东西：物品编号，或 @类别（任意这一类）。"""
        value = str(value)
        if value.startswith("@"):
            c = value[1:]
            if c in self.cls_names:
                return ("对应的" if output else "任意") + self.cls_names[c]
            return "%s（代码里按类别算）" % value
        return self.item_name(value)

    def learn(self, code):
        code = str(code or "")
        if code == "start":
            return "开局就会"
        if code == "shop":
            return "商店买"
        parts = code.split(":")
        if parts[0] == "skill" and len(parts) == 3:
            sk = self.skill_alias.get(parts[1], parts[1])
            return "%s %s 级" % (self.skill_names.get(sk, parts[1]), parts[2])
        if parts[0] == "shop" and len(parts) == 2:
            return "商店买（%s）" % parts[1]
        return code or "—"


def hours_text(hours):
    out = []
    for h in hours or []:
        a, b = int(h[0]), int(h[1])
        out.append("%d点～次日%d点" % (a, b - 24) if b > 24 else "%d～%d点" % (a, b))
    return "、".join(out) if out else "全天"


def unlock_text(code, d):
    code = str(code)
    if code == "start":
        return "开局就有"
    head, _, tail = code.partition(":")
    if head == "house" and tail:
        return "房子升到 %s 级" % tail
    if head == "season" and tail:
        return "%s季上架" % d.seasons.get(tail, tail)
    if head == "letter" and tail:
        return "收到信 %s" % tail
    return code


WEATHER = {"any": "天气不限", "sun": "晴天", "rain": "雨天", "storm": "雷雨天", "snow": "下雪"}


# ---------------------------------------------------------------- 图

class Images:
    def __init__(self):
        self.keys = {}
        self.missing_reason = {}

    def key(self, path):
        path = res(path)
        if not is_file(path):
            return ""
        if path not in self.keys:
            self.keys[path] = "i%d" % len(self.keys)
        return self.keys[path]

    @staticmethod
    def _load(path):
        im = Image.open(ROOT / path)
        if im.mode in ("I;16", "I", "F"):
            im = im.convert("L")
        im = im.convert("RGBA")
        alpha = im.getchannel("A")
        bbox = alpha.point(lambda a: 255 if a > 8 else 0).getbbox()
        if bbox and bbox != (0, 0) + im.size:
            im = im.crop(bbox)
        return im

    @staticmethod
    def _fit(im, px, upscale):
        w, h = im.size
        side = max(w, h)
        if side > px:
            s = px / side
            return im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
        if upscale and side * 2 <= px:
            k = px // side
            return im.resize((w * k, h * k), Image.NEAREST)
        return im

    @staticmethod
    def _webp(im):
        # 有损 WebP，透明通道也有损压（alpha_quality）：比默认小三成多，看不出差别（2026-11-14 试过 60～80 几档）
        buf = io.BytesIO()
        im.save(buf, "WEBP", quality=72, alpha_quality=75, method=6)
        return buf.getvalue()

    def render(self, big_px):
        """返回 {键: [小图 base64, 大图 base64, 大图宽, 大图高, 原图宽, 原图高, 路径, 小图宽]}。"""
        out = {}
        cache = getattr(self, "_thumbs", {})
        for path, k in self.keys.items():
            im = self._load(path)
            ow, oh = image_size(path)
            if k not in cache:
                small = self._fit(im, THUMB_PX, True)
                cache[k] = (base64.b64encode(self._webp(small)).decode(), small.size[0])
            big = self._fit(im, big_px, False)
            out[k] = [cache[k][0], base64.b64encode(self._webp(big)).decode(), big.size[0], big.size[1], ow, oh, path, cache[k][1]]
        self._thumbs = cache
        return out


# ---------------------------------------------------------------- 行

COLS = ["cat", "sub", "name", "id", "kind", "how", "tools", "drops", "again", "block", "where", "note", "src", "img", "det", "key"]
# det、key 只有物品页有：det 是点“详情”展开的全部资料（[[分节名, [[标签, 内容]…]]…]），key 是物品表的键（数据出处按它查 REFS）
KIND_ITEM = "背包物品"
KIND_ACT = "能互动"
KIND_BG = "背景（不能互动）"


def row(**kw):
    r = {c: kw.get(c, "") for c in COLS}
    r["tools"] = list(dict.fromkeys(kw.get("tools") or []))
    return r


def where_counts(counter, data, unit="处", limit=0):
    parts = ["%s %d %s" % (data.area(m), n, unit) for m, n in counter.most_common()]
    if limit and len(parts) > limit:
        return "、".join(parts[:limit]) + "等，共 %d 张图" % len(counter)
    return "、".join(parts)


# ---- 1. 物品

def item_refs_ctx(d):
    """物品反查（item_refs.py）：扫全部表的引用、读运行时资料表，结果挂在 d.refs_info 上给网页的说明和“数据出处”用。"""
    c = item_refs.Ctx(ROOT, d)
    c.unlock_text = lambda code: unlock_text(code, d)
    facts = ROOT / item_refs.FACTS
    stale = []
    if not facts.is_file():
        print("没有 %s：物品页的价格、送礼、能不能吃这些是空的，先跑 %s" % (item_refs.FACTS, item_refs.FACTS_RUN))
        stale = ["（没有资料表）"]
    else:
        note_source(item_refs.FACTS, "物品的运行时资料（%s 调游戏读表模块算的）：商店季节和解锁、出货价模式、能吃回多少、料理增益和厨具、能喂虫练什么、"
                                     "每个村民的送礼档位、博物馆展厅、按主料分的成品价" % item_refs.FACTS_RUN)
        for path, h in c.facts.get("inputs", {}).items():
            f = ROOT / path
            if not f.is_file() or hashlib.sha256(f.read_bytes()).hexdigest() != h:
                stale.append(path)
        if stale:
            print("提醒：物品运行时资料是旧的（这些文件改过：%s），先跑 %s 再生成总览" % ("、".join(stale), item_refs.FACTS_RUN))
    refs, excluded = item_refs.scan(c)
    classified, claimed = item_refs.classify(c, refs)
    files = [f for f, _t in c.files()]
    per_file = collections.Counter(r.file for r in refs)
    idx = item_refs.ref_index(c, refs)
    fi = {f: i for i, f in enumerate(files)}
    d.gift_info = item_refs.gift_codes(c)
    d.refs_info = {"files": files, "titles": [c.titles.get(f, "") for f in files], "per_file": [per_file.get(f, 0) for f in files],
                   "total": len(refs), "claimed": claimed, "refs": {k: [[fi[f], p_, n] for f, p_, n in v] for k, v in idx.items()},
                   "not_scanned": [[k, v] for k, v in item_refs.NOT_SCANNED.items()],
                   "not_item": [[f, why, n] for (f, why), n in sorted(excluded.items())],
                   "facts_generated": c.facts.get("generated", ""), "facts_stale": stale, "facts_run": item_refs.FACTS_RUN}
    for f in files:
        note_source(f, "物品反查：表里写到物品编号或物品名的地方（%s）" % c.titles.get(f, ""))
    print("物品反查：扫 %d 张表，引用 %d 条（认得的 %d 条，其余进“其他引用”），排除同名不是物品的 %d 条" % (
        len(files), len(refs), claimed, sum(excluded.values())))
    return c, classified


def item_rows(d, imgs):
    ctx, classified = item_refs_ctx(d)
    shops = d.items_doc.get("shops", {})
    sold = collections.defaultdict(list)
    for sid, shop in shops.items():
        for k, price in shop.get("offers", {}).items():
            sold[d.item_key(k) or k].append("%s %sG" % (shop.get("name", sid), price))
    made_by = collections.defaultdict(list)
    for mk, rules in d.items_doc.get("machines", {}).items():
        for r in rules:
            out = d.item_key(r.get("out", ""))
            if out:
                made_by[out].append("%s加工（%s 小时）" % (d.items.get(mk, {}).get("name", mk), r.get("hours", "?")))
    recipes = d.items_doc.get("recipes", {})
    craft = d.items_doc.get("craft", {})
    from_animal = collections.defaultdict(list)
    for animal, a in d.items_doc.get("livestock", {}).items():
        p = d.item_key(a.get("product", ""))
        if p:
            from_animal[p].append("%s每 %s 天产" % (animal, a.get("every_days", "?")))
    dropped = collections.defaultdict(list)
    objs = d.wo["objects"]
    for oid, o in objs.items():
        nm = d.loc.get(o.get("name", ""), oid)
        verb = {"hand": "捡", "search": "翻找", "mine": "敲"}.get(o.get("how"), "打")
        for it, lo, hi in o.get("drops", []):
            k = d.item_key(it)
            if k:
                extra = "（没找到虫时 %d%%）" % round(float(o["chance"]) * 100) if o.get("how") == "search" and "chance" in o else ""
                dropped[k].append("%s%s掉 %s%s" % (verb, nm, rng(lo, hi), extra))
        for it, lo, hi in o.get("hardwood", []):
            k = d.item_key(it)
            if k:
                dropped[k].append("砍硬木树的%s掉 %s" % (nm, rng(lo, hi)))
    seed_lo, seed_hi = (objs.get("tree", {}).get("seed") or [0, 1])[:2]
    for sp, s in d.wo.get("wild_species", {}).items():
        k = d.item_key(s.get("seed", ""))
        if k:
            dropped[k].append("砍倒%s掉 %s" % (d.loc.get(s.get("name", ""), sp), rng(seed_lo, seed_hi)))
    grows_from = {}
    for k, v in d.items.items():
        if v.get("grows"):
            grows_from[v["grows"]] = k
    wild_seed_tree = {d.item_key(s.get("seed", "")): d.loc.get(s.get("name", ""), sp) for sp, s in d.wo.get("wild_species", {}).items()}

    rows = []
    for key, it in d.items.items():
        cls = it.get("cls", "")
        sub = d.cls_names.get(cls, cls)
        runtime_cat = d.category.get(cls, "")
        kind = KIND_ITEM
        if cls in d.not_items:
            kind = "活物（进虫箱）" if cls == "insect" else "界面用图（不是物品）"
        how, tools = [], []
        if cls in ("machine", "chest", "equipment"):
            how.append("能摆到地上：按互动键打开；斧头或镐子敲一下收回背包（正在加工、里面有东西的不能收）")
            tools = ["互动键", d.item_name("axe"), d.item_name("pickaxe")]
        elif it.get("size") or it.get("layer"):
            bits = []
            if it.get("size"):
                bits.append("占 %d×%d 格" % tuple(it["size"]))
            if it.get("layer"):
                bits.append("放在「%s」层" % it["layer"])
            if int(it.get("dirs", 1)) > 1:
                bits.append("能转 %s 个方向" % it["dirs"])
            how.append("摆设：" + "，".join(bits))
        if it.get("grows"):
            g = it["grows"]
            gi = d.items.get(g, {})
            if "tree" in gi:
                how.append("种下长成%s树（%s 天）" % (gi.get("name", g), gi["tree"].get("grow_days", "?")))
            else:
                how.append("种在耕地里，长成%s（%s 天）" % (gi.get("name", g), gi.get("crop", {}).get("days", "?")))
        if key in wild_seed_tree:
            how.append("能种下长成%s（野树）" % wild_seed_tree[key])
        if cls == "tool":
            how.append("工具：%s（%s级）" % (it.get("tool", it["name"]), d.tool_level(it.get("tier", 0))))
        src = ["config/items_v2.json → items.%s" % key]
        get = []
        if key in sold:
            get.append("商店：" + "、".join(sold[key]))
        if key in dropped:
            get.extend(dropped[key])
        if key in made_by:
            get.append("机器：" + "、".join(made_by[key]))
            src.append("machines")
        if key in recipes:
            r = recipes[key]
            get.append("料理：%s；学会：%s%s" % ("、".join("%s×%s" % (d.stuff(i), n) for i, n in r.get("in", {}).items()),
                                             d.learn(r.get("learn")), "（菜谱 %sG）" % r["recipe_price"] if r.get("recipe_price") else ""))
            src.append("recipes.%s" % key)
        if key in craft:
            r = craft[key]
            get.append("制作：%s；学会：%s" % ("、".join("%s×%s" % (d.stuff(i), n) for i, n in r.get("in", {}).items()), d.learn(r.get("learn"))))
            src.append("craft.%s" % key)
        if key in from_animal:
            get.append("畜产品：" + "、".join(from_animal[key]))
            src.append("livestock")
        where = []
        if "crop" in it:
            c = it["crop"]
            seed = grows_from.get(key)
            get.append("种%s收获" % (d.items[seed]["name"] if seed else "种子"))
            where.append("农场耕地（%s）" % d.season_list(c.get("seasons")))
        if "tree" in it:
            get.append("果树结果（%s）" % d.season_list(it["tree"].get("seasons")))
        if "forage" in it:
            f = it["forage"]
            get.append("野外采集（%s）" % d.season_list(f.get("seasons")))
            where.append("采集：" + "、".join(d.area(a) for a in f.get("areas", [])))
        # 鱼、虫“在哪”写游戏里实际抓得到的地方（2026-11-15，读鱼、虫两页同一张核对表；原来直接写表里的出没地，旧地名、琥珀复苏这类写成“现在的地图里没有”）。
        if "fish" in it:
            f = it["fish"]
            get.append("钓鱼（%s星，难度 %s）" % (f.get("stars", "?"), f.get("difficulty", "?")))
            where.append(d.catch_where.get(key) or "水域：%s；%s；%s；%s" % ("、".join(d.water_names.get(w, w) for w in f.get("waters", [])),
                                                                         d.season_list(f.get("seasons")), hours_text(f.get("hours")),
                                                                         WEATHER.get(str(f.get("weather")), str(f.get("weather")))))
        if "insect" in it:
            f = it["insect"]
            get.append("捉虫：" + "、".join(f.get("methods", [])))
            where.append(d.catch_where.get(key) or "出没：%s；%s；%s" % ("、".join(d.area(a) for a in f.get("where", [])), d.season_list(f.get("seasons")), hours_text(f.get("hours"))))
        if key in sold:
            where.append("商店：" + "、".join(s.rsplit(" ", 1)[0] for s in sold[key]))
        again = ""
        if "crop" in it:
            rg = int(it["crop"].get("regrow", 0))
            again = ("收完 %d 天后再结" % rg) if rg else "收完就没了，要重新种"
        note = []
        if "price" in it:
            note.append("卖 %sG" % it["price"])
        if "buy" in it:
            note.append("买 %sG" % it["buy"])
        if runtime_cat and cls not in d.not_items:
            note.append("能放进出货箱" if runtime_cat in d.shippable else "不能出货")
        if it.get("set_name"):
            note.append("套组：%s" % it["set_name"])
        if it.get("unlock"):
            note.append("上架条件：%s" % unlock_text(it["unlock"], d))
        if it.get("note"):
            note.append(str(it["note"]))
        img_path = it.get("icon") or it.get("map") or it.get("texture") or ""
        if not img_path:
            for f in d.index_by_item.get(it["name"], []):
                if f.get("use") == "icon":
                    img_path = "assets/items/" + f["file"]
                    break
        img = imgs.key(img_path)
        if not img:
            imgs.missing_reason[("item", key)] = "物品表没写 icon，图索引里也没有"
        det = item_refs.details(ctx, key, classified)
        if how:  # 摆放、开关机器这类只在代码里的规则
            for sec in det:
                if sec[0] == "能做什么":
                    sec[1] = [["用法", "；".join(how)]] + sec[1]
                    break
            else:
                det.insert(0, ["能做什么", [["用法", "；".join(how)]]])
        rules = [r_ for s_, rs in det if s_ == "其他规则" for r_ in rs if r_[0] != "类别"]
        need = item_refs.brief(det, "谁要它", 3)
        love = [v for s_, rs in det if s_ == "送礼" for lb, v in rs if lb.startswith("最爱")]
        if love:
            need = ("" if need == "—" else need + "\n") + "送礼最爱：" + (love[0] if len(love[0]) <= 40 else love[0][:38] + "…")
        rows.append(row(cat="item", sub=sub, name=it["name"], id=key + ("（运行时 %s）" % it["rid"] if it.get("rid") not in (None, key) else ""),
                        kind=kind, how=item_refs.brief(det, "能做什么"), tools=tools, drops=item_refs.brief(det, "怎么得到"),
                        again=item_refs.brief(det, "价格"), block=need,
                        where="\n".join(where) or "—", note="\n".join("%s：%s" % (lb, v) if v else lb for lb, v in rules[:4]) or "—",
                        src="；".join(src), img=img, det=det, key=key))
    return rows


# ---- 2. 地上能碰的东西

def code_map(text, sep):
    out = {}
    for part in re.split(sep, text):
        m = re.match(r"\s*([a-z_]+)\s+(.+?)\s*$", part)
        if m:
            out[m.group(1)] = m.group(2)
    return out


def object_rows(d, imgs, placements):
    wo = d.wo
    fields = wo.get("fields", {})
    HOW = code_map(fields.get("how", ""), r"\s/\s")
    AGAIN = code_map(fields.get("again", ""), r"\s/\s")
    WHERE = code_map(fields.get("where", "").split("：", 1)[-1], r"、")
    stam = wo.get("tool_stamina", {})
    growth = wo.get("wild_growth", {})
    objs = wo["objects"]
    rows = []

    def tool_names(o):
        names, tags, cost = [], [], []
        for t in o.get("tools", []):
            if t == "any":
                names.append("任何工具（%s）" % "、".join(d.item_name(x) for x in d.any_tools))
                tags.append("任何工具")
                cost.extend(stam.get(x, 0) for x in d.any_tools)
            else:
                names.append(d.item_name(t))
                tags.append(d.item_name(t))
                cost.append(stam.get(t, 0))
        return names, tags, cost

    def art_path(name, o):
        """图名 → 图片路径（规则同 runtime/world_objects.gd 的 art() 和测试 _art_ok）。"""
        name = str(name)
        if name in d.catalog:
            return res(d.catalog[name]["path"]), "图册 assets/clear_farm/standard_v1/catalog.json → %s" % name
        if name.startswith("marks:"):
            base = name.split(":", 1)[1]
            for p in ("assets/map_world/marks/%s.png" % base, "assets/map_world/marks/%s_spring.png" % base):
                if is_file(p):
                    return p, "捉虫标记图 %s" % p
            return "", ""
        if name == "wildtree":
            sp = next(iter(wo.get("wild_species", {}).values()), {})
            return "assets/map_world/spring/wildtree_%s.png" % sp.get("art", ""), "野树图（按树种，ui/clear_farm/farm.gd 的 _wild_species_art）"
        if name == "fruittree":
            # 2026-11-15 总表加了果树一行：图按树种、长了几成取（ui/clear_farm/farm_creature_art.gd），这里拿第一种树长成的春天图举例
            p = "assets/items/ftree_seasons/ftree_01_seasons_1_map_spring.png"
            return (p, "果树图（按树种、长了几成取，ui/clear_farm/farm_creature_art.gd；这里拿第一种树长成的样子举例）") if is_file(p) else ("", "")
        if name == "item":
            for it, _lo, _hi in o.get("drops", []):
                k = d.item_key(it)
                if k:
                    return d.items[k].get("map") or d.items[k].get("icon", ""), "画的是掉落物品自己的图（这里拿%s举例）" % d.items[k]["name"]
            if not o.get("drops"):
                for k, v in d.items.items():
                    if "forage" in v:
                        return v.get("map") or v.get("icon", ""), "画的是当天采集物自己的图（这里拿%s举例）" % v["name"]
            return "", ""
        sid = name if name.startswith("scenery:") else "scenery:" + name
        rec = d.variants.get(sid)
        if rec:
            for var in rec.get("variants", []):
                if var.get("usage", "map") == "map" and var.get("season", "spring") == "spring":
                    return res(var.get("path", "")), "登记图 config/art_variants.json → %s" % sid
        return "", ""

    for oid, o in objs.items():
        name = d.loc.get(o.get("name", ""), oid)
        how_code = o.get("how", "")
        sub = (HOW.get(how_code, how_code)).split("（")[0]
        names, tags, cost = tool_names(o)
        how = []
        if how_code in ("tool", "mine"):
            lv = int(o.get("min_level", 0))
            how.append("%s：%s" % ("矿洞里用" if how_code == "mine" else "用", "、".join(names)))
            how.append("普通工具就行" if lv == 0 else "要%s级以上" % d.tool_level(lv))
            how.append("最低级工具敲 %s 下" % o.get("durability", "?"))
            if cost:
                how.append("每下 %s 体力" % rng(min(cost), max(cost)))
        elif how_code == "hand":
            how.append(HOW.get("hand", "用手捡"))
            tags = ["用手"]
        elif how_code == "search":
            how.append("%s：扣 %s 点" % (HOW.get("search", "翻找"), o.get("stamina", "?")))
            tags = ["翻找"]
            if o.get("needs"):
                how.append("要带%s" % d.item_name(o["needs"]))
                tags.append(d.item_name(o["needs"]))
        if o.get("size"):
            how.append("占 %d×%d 格" % tuple(o["size"]))
        drops = []
        for it, lo, hi in o.get("drops", []):
            drops.append("%s %s" % (d.item_name(it), rng(lo, hi)))
        dtext = "、".join(drops)
        if o.get("weights"):
            dtext = "按 %s 的比例挑一样：%s" % (":".join(str(w) for w in o["weights"]), dtext)
        elif o.get("pick_one"):
            dtext = "随机一样：" + dtext
        if "chance" in o:
            dtext = ("没找到虫时 %d%% 机会：" if how_code == "search" else "%d%% 机会：") % round(float(o["chance"]) * 100) + dtext
        if how_code == "search" and not drops:
            dtext = "只找虫（虫子另算，不在这张表）"
        elif how_code == "search":
            dtext = "找虫；" + dtext
        if o.get("seed"):
            dtext += "、种子 %s（按树种，见下面野树各行）" % rng(*o["seed"][:2])
        for it, lo, hi in o.get("hardwood", []):
            dtext += "；硬木树另有%s %s" % (d.item_name(it), rng(lo, hi))
        if o.get("drops_by"):
            dtext = (dtext + "；" if dtext else "") + o["drops_by"]
        again_code = o.get("again", "")
        again = AGAIN.get(again_code, again_code)
        if again_code == "stubble" and o.get("stubble_days"):
            again = "割了留草茬，%s 天后原地长回" % o["stubble_days"]
        if again_code == "regrow" and growth:
            days = sum(int(s[1]) for s in growth.get("stages", []))
            again += "（冒芽几率 %d%%，芽长成树约 %d 天）" % (round(float(growth.get("sprout_chance", 0)) * 100), days)
        if o.get("wind"):
            again += "；刮大风那天树旁另补 %s 根" % rng(*o["wind"][:2])
        where = []
        for c in o.get("where", []):
            where.append(WHERE.get(c) or AGAIN.get(c) or c)
        wtext = "、".join(where)
        if o.get("spawn"):
            wtext += "\n每天补时占比：" + "、".join("%s %s%%" % (WHERE.get(z, z), p) for z, p in o["spawn"].items())
        if oid == "tree" and placements:
            total = collections.Counter()
            for c in placements.values():
                total.update(c)
            wtext += "\n地图上摆的能砍的树 %d 棵：%s" % (sum(total.values()), where_counts(total, d, "棵", 8))
        arts = list(o.get("art", []))
        planned = o.get("art_planned", "")
        use = [planned] if planned and planned in d.catalog else arts
        img, art_src = "", ""
        for a in use:
            p, art_src = art_path(a, o)
            img = imgs.key(p)
            if img:
                break
        if not img:
            if use == ["ripple"]:
                imgs.missing_reason[("object", oid)] = "图名 ripple：游戏里程序画的水波，没有图片"
            else:
                imgs.missing_reason[("object", oid)] = "图名 %s：图册、登记图、标记图里都没有（游戏里画“未登记内容”紫色小方块占位）" % "、".join(use)
        # 写实际画的图名（2026-11-14：原来先写 art 兜底图名，大树桩看着像还在用旧的 stump）
        if planned and planned in d.catalog:
            note = ["用图：%s（总表 art_planned 约定的新图，图册里有了，游戏按它画；art 写的 %s 是没图时的兜底）" % (planned, "、".join(arts))]
        elif planned:
            note = ["用图：%s（约定的新图 %s 图册里还没有，先用它兜底）" % ("、".join(arts), planned)]
        else:
            note = ["用图：%s" % "、".join(arts)]
        if oid == "shallow" and planned and planned in d.catalog:
            # 2026-11-15 浅滩点挑“能走、旁边有水”的格，桥面、栈道也算进去了：落在那上面的界面照旧画水纹（ui/clear_farm/farm.gd 的 _shallow_pool_here）
            note.append("落在桥面、栈道（能走的水格）上的浅滩点照旧画程序水纹，不画一汪水在木板上")
        if oid == "sapling":
            # 2026-11-15 起开局农场的树苗就是野树的小苗：按格子挑一种野树、画它当季的小苗图（ui/clear_farm/farm.gd 的 _apply_farm_sapling_art），
            # art 写的 sapling 只在找不到图时兜底
            first = next(iter(wo.get("wild_species", {}).values()), {}).get("art", "")
            example = imgs.key(d.wild_stage_art % ("spring", first, "sapling"))
            if example:
                img, art_src = example, ""
                note = ["用图：按格子挑一种野树、画它当季的小苗图 wildtree_<树种>_sapling.png（2026-11-15 起，ui/clear_farm/farm.gd 的 _apply_farm_sapling_art；"
                        "这里拿 %s 举例），换季跟着换；找不到图时才画 art 写的 %s" % (first, "、".join(arts))]
        if art_src:
            note.append(art_src)
        rows.append(row(cat="object", sub=sub, name=name, id=oid, kind=KIND_ACT, how="；".join(how), tools=tags,
                        drops=dtext or "—", again=again or "—", block="挡路" if o.get("blocks") else "不挡路",
                        where=wtext or "—", note="；".join(note),
                        src="config/world_objects.json → objects.%s；名字 config/localization/world.json → %s" % (oid, o.get("name", "")),
                        img=img))

    # 野树各树种
    tree = objs.get("tree", {})
    stump = objs.get("tree_stump", {})
    names, tags, cost = tool_names(tree)
    for sp, s in wo.get("wild_species", {}).items():
        name = d.loc.get(s.get("name", ""), sp)
        drops = "、".join("%s %s" % (d.item_name(i), rng(lo, hi)) for i, lo, hi in tree.get("drops", []))
        drops += "、%s %s" % (d.item_name(s.get("seed", "")), rng(*(tree.get("seed") or [0, 1])[:2]))
        st = "倒了留树桩：普通斧头 %s 下，掉 %s" % (stump.get("durability", "?"), "、".join("%s %s" % (d.item_name(i), rng(lo, hi)) for i, lo, hi in stump.get("drops", [])))
        if s.get("hardwood"):
            st += "，另掉 " + "、".join("%s %s" % (d.item_name(i), rng(lo, hi)) for i, lo, hi in stump.get("hardwood", []))
        cnt = placements.get(sp, collections.Counter())
        where = ("地图上摆了 %d 棵：%s" % (sum(cnt.values()), where_counts(cnt, d, "棵"))) if cnt else "地图上没有摆这种（开局农场的树、种下的树会用到）"
        path = "assets/map_world/spring/wildtree_%s.png" % s.get("art", sp)
        img = imgs.key(path)
        if not img:
            imgs.missing_reason[("object", "wild_species." + sp)] = "没有 %s" % path
        stage_missing = [st_ for st_ in ("sprout", "sapling", "young") for se in ("spring", "summer", "autumn", "winter")
                         if not is_file(d.wild_stage_art % (se, s.get("art", sp), st_))]
        stage_note = "芽、小苗、小树各有四季图 wildtree_%s_<sprout|sapling|young>.png" % s.get("art", "") if not stage_missing else "阶段图缺 %d 张" % len(stage_missing)
        rows.append(row(cat="object", sub="野树（能砍）", name=name, id="wild_species.%s" % sp, kind=KIND_ACT,
                        how="用%s；最低级工具敲 %s 下；每下 %s 体力；硬木树：%s" % ("、".join(names), tree.get("durability", "?"), rng(min(cost), max(cost)) if cost else "?", "是" if s.get("hardwood") else "不是"),
                        tools=tags, drops=drops, again=st + "；" + AGAIN.get(stump.get("again", ""), ""), block="挡路" if tree.get("blocks") else "不挡路",
                        where=where, note="种子：%s；图 wildtree_%s.png（四季各一张）；%s" % (s.get("seed", ""), s.get("art", ""), stage_note),
                        src="config/world_objects.json → wild_species.%s、objects.tree、objects.tree_stump；地图摆放：各地图场景摆设层 item_id = wild_tree_%s" % (sp, sp),
                        img=img))
    if growth:
        stage_cn = {"sprout": "芽", "sapling": "小苗", "young": "小树"}  # 叫法同 ui/clear_farm/farm.gd 野树一节的注释
        stages = " → ".join("%s %s 天" % (stage_cn.get(n, n), dd) for n, dd in growth.get("stages", []))
        first = next(iter(wo.get("wild_species", {}).values()), {}).get("art", "")
        example = d.wild_stage_art % ("spring", first, "sapling")
        rows.append(row(cat="object", sub="野树（能砍）", name="野树冒芽", id="wild_growth", kind=KIND_ACT,
                        how="空地上自己冒出来、慢慢长成树；长大后同野树", tools=[], drops="—",
                        again="冒芽几率 %d%%；%s → 长成树" % (round(float(growth.get("sprout_chance", 0)) * 100), stages), block="—",
                        where="、".join(WHERE.get(c, c) for c in tree.get("where", [])) or "—",
                        note="图：芽、小苗、小树画这种树自己当季的阶段图 %s（树种按种下的、没种过的按地图上那棵；2026-11-15 起，"
                             "以前芽借果树的芽、小苗小树把大树缩小画）；这里拿 %s 的小苗举例" % (d.wild_stage_art % ("<季节>", "<树种>", "<sprout|sapling|young>"), first),
                        src="config/world_objects.json → wild_growth；图 ui/clear_farm/farm.gd → WILD_STAGE_ART", img=imgs.key(example)))

    # 作物
    for key, it in d.items.items():
        if "crop" not in it:
            continue
        c = it["crop"]
        grain = it.get("cls") == "grain"
        stages = sorted((f for f in d.index_by_item.get(it["name"], []) if f.get("kind") == "crop_stages"), key=lambda f: int(f.get("n", 0)))
        pick = ""
        if stages:
            want = d.crop_stages.index("harvest") if "harvest" in d.crop_stages else len(stages) - 1
            pick = "assets/items/" + stages[min(want, len(stages) - 1)]["file"]
        seed = next((k for k, v in d.items.items() if v.get("grows") == key), "")
        rg = int(c.get("regrow", 0))
        img = imgs.key(pick) or imgs.key(it.get("map") or it.get("icon"))
        rows.append(row(cat="object", sub="作物（%s）" % d.cls_names.get(it.get("cls"), it.get("cls")), name=it["name"], id=key, kind=KIND_ACT,
                        how="在耕地上种%s、每天浇水；熟了%s" % (d.items[seed]["name"] if seed else "种子", "只能用%s收" % d.item_name("tool_05_1") if grain else "用手收"),
                        tools=[d.item_name("tool_05_1")] if grain else ["用手"], drops="收获：%s" % it["name"],
                        again=("收完 %d 天后再结" % rg) if rg else "收完就没了，要重新种", block="—",
                        where="农场耕地；季节：%s；%s 天熟（各阶段 %s 天）" % (d.season_list(c.get("seasons")), c.get("days", "?"), "、".join(str(x) for x in c.get("stage_days", []))),
                        note="种子 %s（%s）买 %sG；图：%s" % (d.items[seed]["name"] if seed else "—", seed or "—", c.get("seed_price", "?"), "成熟阶段图 " + pick if pick else "物品图"),
                        src="config/items_v2.json → items.%s.crop；阶段图 assets/items/index.json（crop_stages）；谷物用镰刀 runtime/game_session.gd → is_grain_crop" % key,
                        img=img))

    # 果树
    for key, it in d.items.items():
        if "tree" not in it:
            continue
        t = it["tree"]
        sap = next((k for k, v in d.items.items() if v.get("grows") == key), "")
        prefix = str(d.items.get(sap, {}).get("tree_art", "")).replace("_stages", "")
        tname, pick = it["name"] + "树", ""
        for f in d.index_files:
            if f.get("kind") == "ftree_seasons" and f["file"].split("/")[-1].startswith(prefix + "_seasons_") and f.get("use") in ("map_spring", "map_normal"):
                pick, tname = "assets/items/" + f["file"], f.get("item", tname)
                break
        img = imgs.key(pick) or imgs.key(it.get("on_tree") or it.get("map"))
        rows.append(row(cat="object", sub="果树", name=tname, id="%s → %s" % (sap or "—", key), kind=KIND_ACT,
                        how="种下树苗（%s）%s 天长成；按互动键摇树摘果（tree_harvest）；斧头能砍（tree_chop，每下伤害 1 + 斧头等级）" % (d.items[sap]["name"] if sap else "—", t.get("grow_days", "?")),
                        tools=["用手", d.item_name("axe")], drops="结果：%s（%s）" % (it["name"], d.season_list(t.get("seasons"))),
                        again="每年%s结果" % d.season_list(t.get("seasons")), block="—", where="自己种（农场的果树位）",
                        note="树苗买 %sG；图：%s" % (t.get("sapling_price", "?"), pick or "物品图"),
                        src="config/items_v2.json → items.%s.tree、items.%s；图 assets/items/index.json（ftree_seasons）；命令 runtime/game_session.gd → tree_harvest、tree_chop" % (key, sap),
                        img=img))

    # 摆在地上的设备
    machines = d.items_doc.get("machines", {})
    craft = d.items_doc.get("craft", {})
    for key, it in d.items.items():
        if it.get("cls") not in ("machine", "chest", "equipment"):
            continue
        pick = ""
        for f in d.index_by_item.get(it["name"], []):
            if f.get("kind") in ("machine", "placed") and str(f.get("use", "")) in ("map_empty", "map"):
                pick = "assets/items/" + f["file"]
                break
        img = imgs.key(pick) or imgs.key(it.get("map") or it.get("icon"))
        rules = machines.get(key, [])
        out = "、".join("%s → %s（%s 小时）" % ("+".join("%s×%s" % (d.stuff(i), n) for i, n in r.get("in", {}).items()) or "不用放料",
                                                d.stuff(r.get("out", ""), True), r.get("hours", "?")) for r in rules)
        made = craft.get(key)
        use = "按互动键放料、取货；" if rules else ("按互动键打开存取；" if it.get("cls") == "chest" else "")
        rows.append(row(cat="object", sub="摆在地上的%s" % d.cls_names.get(it.get("cls"), it.get("cls")), name=it["name"], id=key, kind=KIND_ACT,
                        how="摆到地上（machine_place）；%s斧头或镐子敲一下收回背包（正在加工、里面有东西的不能收）" % use,
                        tools=(["互动键"] if use else []) + [d.item_name("axe"), d.item_name("pickaxe")], drops=("加工：" + out) if out else "—",
                        again="收回后能再摆", block="—", where="玩家自己摆",
                        note=("制作：%s；学会：%s" % ("、".join("%s×%s" % (d.item_name(i), n) for i, n in made.get("in", {}).items()), d.learn(made.get("learn")))) if made else "",
                        src="config/items_v2.json → items.%s%s；规则 docs/gameplay/工具交互规则.md（farm.gd 的 act() → machine_take）" % (key, "、machines.%s" % key if rules else ""),
                        img=img))

    # 农场建筑
    for bname, b in d.items_doc.get("buildings", {}).items():
        art = res((b.get("art") or {}).get("master", ""))
        cost = "%sG" % b.get("gold", "?")
        if b.get("in"):
            cost += " + " + "、".join("%s×%s" % (d.item_name(i), n) for i, n in b["in"].items())
        ups = "；".join("扩建 %d：%sG%s" % (n + 1, u.get("gold", "?"), (" + " + "、".join("%s×%s" % (d.item_name(i), c) for i, c in u.get("in", {}).items())) if u.get("in") else "")
                       for n, u in enumerate(b.get("upgrades", [])))
        rows.append(row(cat="object", sub="农场建筑", name=bname, id="buildings.%s" % bname, kind=KIND_ACT,
                        how=b.get("note") or "—", tools=["互动键"], drops="—",
                        again="盖一次，%s 天完工" % b.get("days", "?"), block="—", where="农场",
                        note="造价 %s%s" % (cost, "；" + ups if ups else ""),
                        src="config/items_v2.json → buildings.%s" % bname, img=imgs.key(art)))

    # 代码里直接画、登记成可互动的点（地上物件表和设备以外的）
    covered = {"small_stone", "grass_clump", "puddle", "leaf_pile", "lure_lamp"}
    for f in sorted({p for p in (ROOT / "ui").rglob("*.gd")} | {p for p in (ROOT / "runtime").rglob("*.gd")}):
        txt = f.read_text(encoding="utf-8")
        for sid in sorted(set(re.findall(r'"scenery:([a-z_0-9]+)"', txt))):
            rec = d.variants.get("scenery:" + sid)
            if sid in covered or not rec or not rec.get("map_traits", {}).get("interactive"):
                continue
            covered.add(sid)
            nm = re.split(r"[：（(；]|占位", rec.get("note", ""))[0].strip() or sid
            path = next((res(v.get("path", "")) for v in rec.get("variants", []) if v.get("usage", "map") == "map"), "")
            rows.append(row(cat="object", sub="代码里画的互动点", name=nm, id="scenery:" + sid, kind=KIND_ACT,
                            how="按互动键（登记为可互动）", tools=["互动键"], drops="—", again="—",
                            block="挡路" if rec["map_traits"].get("blocking") else "不挡路", where="见说明",
                            note=rec.get("note", ""), src="config/art_variants.json → scenery:%s；画它的代码 %s" % (sid, f.relative_to(ROOT).as_posix()),
                            img=imgs.key(path)))
    return rows


# ---- 3、4. 地图里的图

def scan_maps(d):
    """扫全部地图场景：背景装饰按规则表的种类（节点名类别 + 图）归并、能砍的树按树种计数、桥和补地图、地面纹理、地面类型格数、高台、墙纸地板。
    背景装饰挡不挡路、能不能互动照规则表（decor_rows），这里只数在哪、几处。"""
    decor = {}
    fills = {}
    placements = collections.defaultdict(collections.Counter)
    tex_slots = collections.defaultdict(lambda: collections.defaultdict(set))
    kind_cells = collections.defaultdict(collections.Counter)
    high_cells = collections.Counter()
    styles = collections.defaultdict(collections.Counter)
    ground_slots = ("grass_tex", "dirt_tex", "stone_tex", "water_tex", "water_edge", "stone_water_edge", "soil_dry_tex", "soil_wet_tex")
    for sc in d.scenes:
        mid = sc["id"]
        rp = sc["root"]["block"] if sc["root"] else ""
        m = re.search(r"room_styles = \{([^}]*)\}", rp)
        if m:
            for zone, sid in re.findall(r'"([a-z_0-9]+)": "([a-z_0-9]+)"', m.group(1)):
                styles[sid][mid] += 1
        for n in sc["nodes"]:
            parent = n["parent"]
            p = n["props"]
            if parent == ".":
                for slot in ground_slots:
                    t = scene_res(sc, p.get(slot), "Texture2D")
                    if t:
                        tex_slots[t][slot].add(mid)
                continue
            if parent is None:
                continue
            if n["name"] == "地面数据":
                for x, y, ax, ay in tile_cells(n):
                    kind_cells[ax + ay * d.cols][mid] += 1
                continue
            if n["name"] == "高台数据":
                high_cells[mid] += len(tile_cells(n))
                continue
            if "/" in parent:
                continue  # 子节点（灯光、烟之类）不单列
            tex = scene_res(sc, p.get("texture"), "Texture2D")
            if not tex:
                continue
            script = scene_res(sc, p.get("script"), "Script").split("/")[-1]
            prefix = re.sub(r"_\d+$", "", n["name"])
            short = prefix[3:] if prefix.startswith("美术_") else prefix
            if parent == "桥码头" or script in ("art_fill.gd", "art_bridge.gd") or "地面" in short or "补地" in short:
                g = fills.setdefault(tex, {"count": 0, "maps": collections.Counter(), "prefix": collections.Counter(), "layer": collections.Counter(), "blocked": 0})
                g["count"] += 1
                g["maps"][mid] += 1
                g["prefix"][short] += 1
                g["layer"][parent] += 1
                g["blocked"] += 1 if "block" in p else 0
                continue
            if parent not in ("摆设", "贴地"):
                continue
            item_id = gstr(p.get("item_id"))
            if item_id:
                placements[item_id.replace("wild_tree_", "")][mid] += 1
                continue
            # 规则表的种类（节点名类别 + 图，同 runtime/map_rules.gd 的 kind_for）；表里没有的按图单列，挡路栏写“规则表里没有”
            kid = d.rules.kind_for("res://" + tex, n["name"]) or "?" + tex
            g = decor.setdefault(kid, {"tex": tex, "count": 0, "maps": collections.Counter(), "prefix": collections.Counter(),
                                       "layer": collections.Counter(), "indoor": 0})
            g["count"] += 1
            g["maps"][mid] += 1
            g["prefix"][d.rules.node_category(n["name"])] += 1
            g["layer"][parent] += 1
            g["indoor"] += 1 if sc["indoor"] else 0
    return decor, fills, placements, tex_slots, kind_cells, high_cells, styles


def decor_name(d, tex, prefixes, generic):
    """背景装饰的中文名（按图找）：物品表同图 → 登记图说明 → 村民室内索引 → 对照表 decor_names.json → 美术出图清单 → 节点名 → 文件名。
    prefixes 是这张图在地图里的节点名类别（Counter），generic 是好几张图共用的类别（“灌木”“设施”这类不当名字）。
    返回 (名字, 名字从哪来)。规则表 config/decor_rules.json 的名字由 tools/data/build_decor_rules.py 用它起，表里写了名字以后总览照表。"""
    stem = Path(tex).stem
    if tex in d.item_by_map:
        return d.items[d.item_by_map[tex]]["name"], "名字取物品表（同一张图）"
    if tex in d.variant_note:
        mm = re.search(r"家具母版 ([^（(]+)（", d.variant_note[tex][1])
        if mm:
            return mm.group(1), "名字取登记图说明 config/art_variants.json → %s" % d.variant_note[tex][0]
    if d.npc_title.get(tex):
        return d.npc_title[tex], "名字取村民室内索引 assets/map_interior/npc/index.json"
    if stem in d.decor_names:
        return d.decor_names[stem][0], "名字取对照表 %s（出处：%s）" % (DECOR_NAMES, d.decor_names[stem][1])
    for s in (stem, re.sub(r"_h\d+$", "", stem), re.sub(r"_(down|up|left|right)_map$", "", stem)):
        if s in d.art_names:
            return d.art_names[s], "名字取美术出图清单（art_work）"
    for pre, _n in prefixes.most_common():
        if pre not in generic and has_cjk(pre):
            return pre, "名字取地图里的节点名"
    cjk = re.findall(r"[一-鿿0-9]*[一-鿿][一-鿿0-9]*", stem)
    if cjk:
        return "·".join(cjk), "名字取文件名"
    w, h = image_size(tex)
    top = prefixes.most_common(1)[0][0] if prefixes else ""
    if re.fullmatch(r"img_\d+x\d+_[0-9a-f]+", stem):
        return "%s（%d×%d）" % (top, w, h), "没有中文名，用文件名"
    return stem, "没有中文名，用文件名"


OCCLUDE_TEXT = {"前后": "人走到它后面会被盖住", "前后·变淡": "人走到它后面会被盖住，它变半透明",
                "前后·部分变淡": "人走到它后面会被盖住；最外一排、伸到路上的变半透明", "地上": "画在地上、墙上，不盖人"}
SHADOW_TEXT = {"有": "有影子（阴影层程序画的）", "部分有": "部分有影子", "无": "没有另画的影子"}


def decor_rows(d, imgs, decor):
    """背景装饰：一种一行（规则表 config/decor_rules.json 的种类）。名字、挡路、遮挡、影子、四季、互动照表，在哪、几处从地图场景数。"""
    multi = collections.Counter(d.rules.kind(k).get("node", "") for k in decor if d.rules.kind(k))
    generic = {p for p, n in multi.items() if n >= 2}
    order = {"摆设": 0, "贴地": 1}
    rows = []
    for kid, g in sorted(decor.items(), key=lambda kv: (order.get(kv[1]["layer"].most_common(1)[0][0], 2), kv[1]["indoor"] == kv[1]["count"],
                                                        kv[1]["prefix"].most_common(1)[0][0], kv[0])):
        tex = g["tex"]
        k = d.rules.kind(kid)
        top = k.get("node") or g["prefix"].most_common(1)[0][0]
        layer = k.get("layer") or g["layer"].most_common(1)[0][0]
        indoor = g["indoor"] == g["count"]
        sub = top if top in generic else ("室内" if indoor else "户外") + ("墙上、贴地的" if layer == "贴地" else "摆设")
        w, h = image_size(tex)
        maps_src = sorted({sc["path"] for sc in d.scenes if sc["id"] in g["maps"]})
        where = "共 %d 处：%s" % (g["count"], where_counts(g["maps"], d, "处", 12))
        src_maps = "地图场景 %s%s 的%s层" % (maps_src[0], " 等 %d 个" % len(maps_src) if len(maps_src) > 1 else "", "、".join(g["layer"]))
        if not k:
            name, how_named = decor_name(d, tex, g["prefix"], generic)
            rows.append(row(cat="decor", sub=sub, name=name, id=Path(tex).stem, kind=KIND_BG, how="（规则表里没有这种）", tools=[], drops="—",
                            again="一直在（地图里画的）", block="规则表里没有这种：在 %s 补一行（测试 clear_farm_decor_rules 会报）" % RULES_TABLE, where=where,
                            note="图 %s（%d×%d）；%s" % (tex, w, h, how_named), src=src_maps, img=imgs.key(tex)))
            continue
        acts = d.rules.interact(kid)
        block = d.rules.block_text(kid) + "\n" + OCCLUDE_TEXT.get(k.get("occlude", ""), k.get("occlude", ""))
        for e in d.rules.doc.get("exceptions", []):
            if e.get("kind") == kid:
                block += "\n特例：%s %d 格不按默认（%s）" % (d.area(e.get("map", "")), len(e.get("cells", [])), e.get("why", ""))
        seasons = k.get("seasons", [])
        season_text = "四季同一张图" if len(seasons) <= 1 else ("四季换图" if len(seasons) == 4 else "有%s的图（缺的季节照用春天的）" % "、".join(d.seasons.get(s, s) for s in seasons))
        rows.append(row(cat="decor", sub=sub, name=k.get("name", kid), id=kid, kind=KIND_ACT if acts else KIND_BG,
                        how=d.rules.interact_text(kid, d.area) if acts else "背景，不能互动", tools=["互动键"] if acts else [], drops="—",
                        again="一直在（地图里画的）", block=block, where=where,
                        note="图 %s（%d×%d）；%s；%s；地图节点名：%s" % (tex, w, h, SHADOW_TEXT.get(k.get("shadow", ""), k.get("shadow", "")), season_text,
                                                                 "、".join(g["prefix"])),
                        src="%s → kinds.%s；%s；摆图工具 tools/art/map_grid/build_map_art.gd（室内 build_room_art.gd）" % (RULES_TABLE, kid, src_maps),
                        img=imgs.key(tex)))
    return rows


SLOT_NAMES = {"grass_tex": "草地底", "dirt_tex": "泥路（也铺在石板底下、菜地）", "stone_tex": "石板", "water_tex": "水面",
              "water_edge": "土岸（河、海）", "stone_water_edge": "石岸（池塘）", "soil_dry_tex": "干耕地", "soil_wet_tex": "湿耕地"}
DRAW_SLOT = {"base": "grass_tex", "lush": "grass_tex", "dirt": "dirt_tex", "stone": "stone_tex", "water": "water_tex", "till": "soil_dry_tex"}


def ground_rows(d, imgs, fills, tex_slots, kind_cells, high_cells, styles):
    rows = []
    slot_tex = collections.defaultdict(collections.Counter)  # 槽 → 纹理 → 几张图
    for tex, slots in tex_slots.items():
        for slot, maps in slots.items():
            slot_tex[slot][tex] += len(maps)

    def main_tex(slot):
        c = slot_tex.get(slot)
        return c.most_common(1)[0][0] if c else ""

    # 地面类型
    for i, k in enumerate(d.ground_kinds):
        props = []
        props.append("能走" if k.get("walk") else "不能走")
        props.append("能耕" if k.get("till") else "不能耕")
        props.append("能放东西" if k.get("place") else "不能放东西")
        props.append("能盖房" if k.get("build") else "不能盖房")
        if k.get("fish"):
            props.append("能钓鱼")
        props.append("软地面（能铺路、锄地）" if k.get("soft") else "硬地面（不能铺路、锄地）")
        props.append("脚步声：%s" % k.get("step", ""))
        if k.get("water"):
            props.append("水域：%s，%s岸" % (k["water"], k.get("bank", "")))
        cells = kind_cells.get(i, collections.Counter())
        tex = main_tex(DRAW_SLOT.get(k.get("draw", ""), ""))
        rows.append(row(cat="ground", sub="地面类型", name=k.get("name", ""), id="GROUND.%s" % k.get("id"), kind=KIND_BG,
                        how="；".join(props), tools=[], drops="—", again="—",
                        block="不挡路" if k.get("walk") else "挡路（不能走）",
                        where=("共 %d 格：%s" % (sum(cells.values()), where_counts(cells, d, "格", 12))) if cells else "现有地图里没有用",
                        note="画在“%s”显示层；纹理随地图换（见下面地面纹理各行）%s" % (k.get("draw", ""), "；深草是草地纹理调深" if k.get("draw") == "lush" else ""),
                        src="%s → GROUND[%d]（经规则表 %s 的 ground 一节读，map_rules.py）；每格数据：各地图场景“地面/地面数据”层" % (d.rules.ground_source, i, RULES_TABLE), img=imgs.key(tex)))
    # 地面纹理
    for tex, slots in sorted(tex_slots.items()):
        maps = collections.Counter()
        for slot, ms in slots.items():
            for m in ms:
                maps[m] += 1
        names = "、".join(SLOT_NAMES.get(s, s) for s in slots)
        rows.append(row(cat="ground", sub="地面纹理", name="%s（%s）" % (Path(tex).stem, names), id=Path(tex).name, kind=KIND_BG,
                        how="按世界坐标铺的无缝纹理，形状由程序按四角拼", tools=[], drops="—", again="—", block="—",
                        where="%d 张图：%s" % (len(maps), "、".join(sorted(d.area(m) for m in maps))),
                        note="图 %s（%d×%d）；用作：%s" % (tex, *image_size(tex), "、".join(sorted(slots))),
                        src="各地图场景“地面”“玩家地砖”“耕地”节点的 %s；画法 tools/art/map_format/map_ground.gd" % "、".join(sorted(slots)),
                        img=imgs.key(tex)))
    # 玩家地砖、耕地
    for table, kinds, sub, slot_of in (("FLOOR", d.floor_kinds, "玩家铺的地砖", lambda k: DRAW_SLOT.get(k.get("draw"), "")),
                                       ("TILLED", d.tilled_kinds, "耕地", lambda k: "soil_wet_tex" if "wet" in k.get("id", "") else "soil_dry_tex")):
        for k in kinds:
            tex = main_tex(slot_of(k))
            rows.append(row(cat="ground", sub=sub, name=k.get("name", ""), id="%s.%s" % (table, k.get("id")), kind=KIND_ACT,
                            how=("锄头锄地；水壶浇水变湿，第二天早上变回干的" if table == "TILLED" else "玩家铺在软地面上（铺了能放东西；要先拿掉才能换）"),
                            tools=[d.item_name("hoe"), d.item_name("watering_can")] if table == "TILLED" else [], drops="—",
                            again="存档里记着（地图文件里是空的）", block="不挡路", where="能耕、能铺的格",
                            note="脚步声：%s；纹理 %s" % (k.get("step", ""), tex or "—"),
                            src="%s → %s（经规则表 %s 的 ground 一节读，map_rules.py）；规则 docs/systems/地图格式.md 第 3、10 节" % (d.rules.ground_source, table, RULES_TABLE), img=imgs.key(tex)))
    # 高台崖壁
    kit = "assets/map_format/cliff_kit/spring/cliff_kit.png"
    rows.append(row(cat="ground", sub="高台崖壁", name="高台（崖套件）", id="HIGHLAND", kind=KIND_BG,
                    how="涂了“台”的格是高出来的台子顶面，崖沿、石壁按四周自动摆", tools=[], drops="—", again="—",
                    block="台子四周一圈和石壁挡路，顶面中间能走",
                    where=("共 %d 格：%s" % (sum(high_cells.values()), where_counts(+high_cells, d, "格", 12))) if +high_cells else "现有地图里没有用",
                    note="套件图 %s（四季各一张）" % kit, src="tools/art/map_format/map_cliff.gd；各地图场景“高台/高台数据”层；规则 docs/systems/地图格式.md 第 5 节",
                    img=imgs.key(kit)))
    # 桥、栈道、补地图
    for tex, g in sorted(fills.items()):
        names = "、".join(g["prefix"])
        bridge = "桥码头" in g["layer"]
        block = "能走（盖在水上）" if bridge else ("挡路" if g["blocked"] == g["count"] else ("部分挡路" if g["blocked"] else "不挡路"))
        rows.append(row(cat="ground", sub="桥、栈道" if bridge else "补地图（铺在地上的纹理块）", name="%s（%s）" % (names, Path(tex).stem), id=Path(tex).name,
                        kind=KIND_BG, how="背景，不能互动", tools=[], drops="—", again="—", block=block,
                        where="共 %d 处：%s" % (g["count"], where_counts(g["maps"], d, "处", 12)),
                        note="图 %s（%d×%d）" % (tex, *image_size(tex)),
                        src="各地图场景的%s层（art_fill.gd 按格铺纹理、art_bridge.gd 画桥）" % "、".join(g["layer"]), img=imgs.key(tex)))
    # 室内墙纸、地板
    for table, kinds, sub in (("WALLPAPERS", d.wallpapers, "室内墙纸"), ("INDOOR_FLOORS", d.indoor_floors, "室内地板")):
        for k in kinds:
            sid = k.get("id", "")
            path = "assets/map_format/interior/%s.png" % sid
            used = styles.get(sid, collections.Counter())
            rows.append(row(cat="ground", sub=sub, name=k.get("name", ""), id="%s.%s" % (table, sid), kind=KIND_BG,
                            how="屋里按区画（换墙纸、地板用 set_room_style）", tools=[], drops="—", again="—",
                            block="墙挡路" if table == "WALLPAPERS" else "不挡路",
                            where=("%d 间屋：%s" % (sum(used.values()), where_counts(used, d, "区", 12))) if used else "现有屋子里没有用",
                            note="图 %s" % path if is_file(path) else "图还没有（%s 不存在）" % path,
                            src="tools/art/map_format/map_defs.gd → %s；各室内场景根节点 room_styles" % table, img=imgs.key(path)))
    # 能买的地板、墙纸、小路（物品）
    for key, it in d.items.items():
        if it.get("cls") not in ("floor", "wallpaper", "path"):
            continue
        path = it.get("texture") or it.get("icon") or ""
        rows.append(row(cat="ground", sub="能买的%s（物品）" % d.cls_names.get(it["cls"], it["cls"]), name=it["name"], id=key, kind=KIND_ITEM,
                        how="背包物品，贴图 %s" % (it.get("texture") or "—"), tools=[], drops="—", again="—", block="—",
                        where="—", note="卖 %sG%s" % (it.get("price", "?"), "；买 %sG" % it["buy"] if "buy" in it else ""),
                        src="config/items_v2.json → items.%s" % key, img=imgs.key(path)))
    return rows


# ---- 5. 鱼、虫的出没（2026-11-15，用户问“鱼啊、虫子啊，它们的捕捉条件是下雨还是时间还是地点这些规则的”）
# 不在这里另算：读核对工具照游戏实际的读法算好的表（每种鱼、虫的每一种抓法：哪几张图、哪几季、几点、什么天气），每种抓法一行。

CATCH_TABLE = "tools/qa/catch_audit/catch_table.json"
CATCH_RUN = "tools/qa/catch_audit/run_catch_audit.gd"
# 筛选用的时段（会话时钟的分钟数；一天 6 点到次日 2 点）。有一段重叠就算这个时段抓得到。
TIME_SLOTS = [["清晨 6～9点", 360, 540], ["上午 9～12点", 540, 720], ["下午 12～17点", 720, 1020], ["傍晚 17～19点", 1020, 1140],
              ["夜里 19～24点", 1140, 1440], ["深夜 0～2点", 1440, 1560]]
CATCH_COLS = ["cat", "name", "id", "stars", "how", "where", "places", "se", "set", "win", "wint", "we", "wet", "special", "status", "src", "img", "first", "diff"]
SPECIAL_SOURCE = {"amber": ("琥珀复苏", "试炼之窟（挖碎块）"), "altar": ("珍虫之坛", "御岳（祭坛前）")}


def clock_text(m, end=False):
    h, mm = divmod(int(m), 60)
    t = ("%d点" % h) if h < 24 or (h == 24 and mm == 0 and end) else ("次日%d点" % (h - 24))
    return t if mm == 0 else t + "%d分" % mm


def windows_text(ws):
    if len(ws) == 1 and ws[0][0] <= 360 and ws[0][1] >= 1560:
        return "全天（6点～次日2点）"
    return "、".join("%s～%s" % (clock_text(a), clock_text(b, True)) for a, b in ws) or "—"


def catch_rows(d, imgs):
    """鱼、虫两页的行，和每种鱼、虫在物品页“在哪”一列的一句话。返回 (行, 页面说明, {物品键: 一句话})。"""
    path = ROOT / CATCH_TABLE
    if not path.is_file():
        print("没有 %s：鱼、虫两页是空的，先跑 %s" % (CATCH_TABLE, CATCH_RUN))
        return [], {"missing": True, "slots": TIME_SLOTS}, {}
    data = read_json(CATCH_TABLE, "鱼和虫抓不抓得到（%s 照游戏实际的读法算的）：每种在哪、什么季节、几点、什么天气、怎么抓" % CATCH_RUN)
    stale = []
    for p, h in data.get("inputs", {}).items():
        f = ROOT / p
        if not f.is_file() or hashlib.sha256(f.read_bytes()).hexdigest() != h:
            stale.append(p)
    if stale:
        print("提醒：鱼、虫两页的核对结果是旧的（这些文件改过：%s），先跑 %s 再生成总览" % ("、".join(stale), CATCH_RUN))
    sn, wn, names = data.get("seasons", {}), data.get("weathers", {}), data.get("maps", {})
    # JSON 里字典的键是按字母排的，季节、天气、地图的先后读表里另给的顺序
    order = data.get("season_order") or ["spring", "summer", "autumn", "winter"]
    worder = data.get("weather_order") or ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
    morder = data.get("map_order") or list(names)

    def seasons_text(se, days=()):
        text = "四季" if len(se) == 4 else "".join(sn.get(s, s) for s in order if s in se) or "—"
        return text + ("，每季第 %s 天" % "、".join(str(x) for x in days) if days else "")

    def weather_text(ws):
        ws = [w for w in worder if w in ws]
        return "天气不限" if len(ws) >= len(worder) else "、".join(wn.get(w, w) for w in ws)

    rows, where_of = [], {}
    for kind, cat in (("fish", "fish"), ("insects", "insect")):
        for r in data.get(kind, []):
            img = imgs.key(r.get("icon", ""))
            special = list(r.get("special", []))
            status = {"ok": "能抓到", "special": "另有来源（不在野外抓）"}.get(r.get("status"), "抓不到：" + "；".join(p["text"] for p in r.get("problems", [])))
            src = ("鱼表 config/items_v2.json → items.%s.fish；水：runtime/clear_world.gd 的 FISHING_POOLS 和地图逐格水面" % r["key"] if cat == "fish"
                   else "虫表 config/items_v2.json → items.%s.insect；捉法和点位照会话，见 tools/qa/catch_audit/catch_rules.gd" % r["key"])
            # 鱼的难度值（2026-11-15 钓鱼难度分层，物品表 fish.difficulty）
            diff = d.items.get(r["key"], {}).get("fish", {}).get("difficulty") if cat == "fish" else None
            base = dict(cat=cat, name=r["name"], id=r["key"], stars=int(r.get("stars", 0)), status=status, src=src, img=img, diff=diff)
            ways = r.get("ways", [])
            summary = []
            for i, w in enumerate(ways):
                places = [names.get(m, m) for m in w["maps"]]
                notes = ([w["how"]] if w.get("how") else []) + list(w.get("notes", []))
                for m, text in w.get("needs", {}).items():
                    notes.append("%s：要先%s" % (names.get(m, m), text))
                we = {s: w["weather"].get(s, []) for s in w["seasons"]}
                same = len({tuple(sorted(v)) for v in we.values()}) <= 1
                wet = weather_text(next(iter(we.values()), [])) if same else "\n".join("%s：%s" % (sn.get(s, s), weather_text(v)) for s, v in we.items())
                rows.append(dict(base, how=w["label"], where="、".join(places), places=places, se=w["seasons"], set=seasons_text(w["seasons"], w.get("days")),
                                 win=w["windows"], wint=windows_text(w["windows"]), we=we, wet=wet,
                                 special="\n".join(special + notes + (["提醒：" + n for n in r.get("notes", [])] if i == 0 else [])), first=i == 0))
                summary.append("%s：%s（%s，%s）" % (w["label"], "、".join(places), seasons_text(w["seasons"], w.get("days")), windows_text(w["windows"])))
            if not ways:
                how, place = SPECIAL_SOURCE.get(r.get("source"), ("—", "—"))
                rows.append(dict(base, how=how, where=place, places=[place] if place != "—" else [], se=[], set="—", win=[], wint="—", we={}, wet="—",
                                 special="\n".join(special + ["提醒：" + n for n in r.get("notes", [])]), first=True))
                summary.append(special[0] if special else status)
            where_of[r["key"]] = "见“%s的出没”页：%s" % ("鱼" if cat == "fish" else "虫", "；".join(summary))
    meta = {"missing": False, "slots": TIME_SLOTS, "generated": data.get("generated", "?"), "stale": stale, "run": CATCH_RUN,
            "seasons": [[s, sn.get(s, s)] for s in order], "weathers": [[w, wn.get(w, w)] for w in worder],
            "maps": [names.get(m, m) for m in morder] + [v[1] for v in SPECIAL_SOURCE.values()],
            "summary": data.get("summary", {})}
    return rows, meta, where_of


# ---------------------------------------------------------------- 网页

HTML = r"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>全物品总览</title>
<style>
:root{--bg:#f6f4ef;--panel:#fffdf8;--ink:#2b2722;--muted:#6f675c;--line:#e2dccf;--head:#efe9dc;--accent:#2f6b4f;--chip:#e9e3d6;
--k-item:#2f5f8a;--k-act:#2f6b4f;--k-bg:#7a7064;--k-other:#8a5a2f;--sticky:#fffdf8}
@media (prefers-color-scheme:dark){:root:not([data-theme="light"]){--bg:#1d1b18;--panel:#24221e;--ink:#ece6da;--muted:#a59c8e;--line:#3a362f;--head:#2d2a25;
--accent:#7cc3a0;--chip:#34302a;--k-item:#8db8e0;--k-act:#7cc3a0;--k-bg:#b3a998;--k-other:#e0b080;--sticky:#24221e}}
:root[data-theme="dark"]{--bg:#1d1b18;--panel:#24221e;--ink:#ece6da;--muted:#a59c8e;--line:#3a362f;--head:#2d2a25;--accent:#7cc3a0;--chip:#34302a;
--k-item:#8db8e0;--k-act:#7cc3a0;--k-bg:#b3a998;--k-other:#e0b080;--sticky:#24221e}
*{box-sizing:border-box}
html,body{margin:0;height:100%}
body{background:var(--bg);color:var(--ink);font:14px/1.5 system-ui,-apple-system,"PingFang SC","Microsoft YaHei",sans-serif;display:flex;flex-direction:column;height:100dvh}
header{flex:none;padding:10px 16px 8px;border-bottom:1px solid var(--line);background:var(--panel)}
h1{font-size:18px;margin:0 8px 0 0;display:inline}
.meta{color:var(--muted);font-size:12px}
.tabs{display:flex;gap:6px;overflow-x:auto;margin:8px 0 6px;padding-bottom:2px}
.tabs button{flex:none;border:1px solid var(--line);background:var(--chip);color:var(--ink);border-radius:999px;padding:4px 12px;font:inherit;cursor:pointer}
.tabs button[aria-selected="true"]{background:var(--accent);border-color:var(--accent);color:var(--panel)}
.filters{display:flex;flex-wrap:wrap;gap:6px;align-items:center}
.filters input,.filters select{font:inherit;color:var(--ink);background:var(--bg);border:1px solid var(--line);border-radius:6px;padding:4px 8px;min-width:0}
.filters input{flex:1 1 220px}
.filters select{flex:0 1 auto;max-width:100%}
#count{color:var(--muted);font-size:12px;margin-left:auto}
details.src{margin-top:6px;font-size:12px;color:var(--muted)}
details.src ul{margin:4px 0 0;padding-left:18px;max-height:30vh;overflow:auto}
details.src code{color:var(--ink)}
main{flex:1;min-height:0;overflow:auto;background:var(--panel)}
table{border-collapse:separate;border-spacing:0;min-width:1500px;width:100%}
th,td{border-bottom:1px solid var(--line);padding:6px 8px;vertical-align:top;text-align:left}
thead th{position:sticky;top:0;z-index:2;background:var(--head);font-weight:600;white-space:nowrap;font-size:13px}
td.c-name,th.c-name{position:sticky;left:0;background:var(--sticky);z-index:1;min-width:230px;max-width:260px;border-right:1px solid var(--line)}
thead th.c-name{z-index:3;background:var(--head)}
.cn{display:flex;gap:8px;align-items:flex-start}
.pic{flex:none;width:52px;height:52px;display:flex;align-items:center;justify-content:center;border:1px solid var(--line);border-radius:6px;background:var(--bg);padding:1px;cursor:zoom-in}
.pic img{max-width:48px;max-height:48px;display:block}
.pic.none{cursor:default;font-size:11px;color:var(--muted)}
.nm b{display:block;font-weight:600}
.nm code{font-size:11px;color:var(--muted);word-break:break-all}
td small{color:var(--muted)}
.k{display:inline-block;border-radius:4px;padding:0 6px;font-size:12px;white-space:nowrap;border:1px solid currentColor}
.k-item{color:var(--k-item)}.k-act{color:var(--k-act)}.k-bg{color:var(--k-bg)}.k-other{color:var(--k-other)}
.tag{display:inline-block;background:var(--chip);border-radius:4px;padding:0 5px;margin:1px 2px 1px 0;font-size:12px}
.cl{display:-webkit-box;-webkit-line-clamp:5;-webkit-box-orient:vertical;overflow:hidden;cursor:pointer}
.cl.open{-webkit-line-clamp:unset;display:block}
td.w-src{font-size:12px;color:var(--muted);min-width:220px}
td.w-how{min-width:200px}td.w-drop{min-width:200px}td.w-where{min-width:220px}td.w-note{min-width:180px;font-size:12px}
td.w-again{min-width:120px}td.w-block{min-width:80px}td.w-cat{min-width:100px}
td.w-star{white-space:nowrap;color:#b07a12}td.w-way{min-width:110px;white-space:nowrap}td.w-season{white-space:nowrap}td.w-when{min-width:120px}
td.w-weather{min-width:120px}td.w-status{min-width:90px;font-size:12px}#t2 td.w-where{min-width:180px}#t2 td.w-note{min-width:260px}
#t2 tr.first td{border-top:2px solid var(--line)}#t2 tr.next td.c-name .pic{opacity:.45}#t2 tr.next td.c-name b{font-weight:400;color:var(--muted)}
.dbtn{margin-top:4px;font:inherit;font-size:12px;border:1px solid var(--accent);color:var(--accent);background:transparent;border-radius:999px;padding:0 8px;cursor:pointer}
.dbtn[aria-expanded="true"]{background:var(--accent);color:var(--panel)}
tr.det>td{background:var(--bg);padding:0;border-bottom:2px solid var(--accent)}
.dbox{position:sticky;left:0;width:min(calc(100vw - 4px),1400px);padding:10px 12px;display:grid;grid-template-columns:repeat(auto-fill,minmax(min(320px,100%),1fr));gap:10px}
.dsec{border:1px solid var(--line);border-radius:8px;background:var(--panel);padding:8px 10px;min-width:0}
.dsec h4{margin:0 0 4px;font-size:13px;color:var(--accent)}
.dsec ul{margin:0;padding-left:16px;font-size:13px}.dsec li{margin:3px 0;overflow-wrap:anywhere}
.dsec.d-src{grid-column:1/-1;font-size:11px;color:var(--muted)}.dsec.d-src li{margin:1px 0}.dsec.d-src code{color:var(--muted)}
#t.im td.w-again{min-width:230px}#t.im td.w-block{min-width:200px}#t.im td.w-how{min-width:240px}#t.im td.w-drop{min-width:240px}
.bad{color:#b4462b;font-weight:600}#cnote{margin-top:4px}#cnote.stale{color:#b4462b}
dialog{border:1px solid var(--line);border-radius:10px;background:var(--panel);color:var(--ink);max-width:min(92vw,720px);padding:14px}
dialog::backdrop{background:rgba(0,0,0,.55)}
#vbox{display:flex;align-items:center;justify-content:center;min-height:120px;background:repeating-conic-gradient(var(--chip) 0 25%,var(--bg) 0 50%) 0 0/16px 16px;border-radius:6px;padding:8px;max-height:70vh;overflow:auto}
#vimg{max-width:100%;height:auto}
#vcap{font-size:13px;margin-top:8px;word-break:break-all}
#vclose{float:right;font:inherit;border:1px solid var(--line);background:var(--chip);color:var(--ink);border-radius:6px;padding:2px 10px;cursor:pointer}
@media (max-width:700px){header{padding:8px 16px}h1{font-size:16px}td.c-name,th.c-name{min-width:170px;max-width:190px}
.filters{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.filters input{grid-column:1/-1}.filters select{width:100%}#count{grid-column:1/-1;margin:0}}
</style>
</head>
<body>
<header>
  <h1>全物品总览</h1><span class="meta" id="meta"></span>
  <nav class="tabs" id="tabs" role="tablist"></nav>
  <div class="filters">
    <input type="search" id="q" placeholder="搜索名字、编号、掉落、地点…" aria-label="搜索">
    <select id="f-kind" class="f-main" aria-label="能不能互动"></select>
    <select id="f-tool" class="f-main" aria-label="用什么工具"></select>
    <select id="f-sub" class="f-main" aria-label="小类"></select>
    <select id="f-season" class="f-catch" aria-label="季节" hidden></select>
    <select id="f-weather" class="f-catch" aria-label="天气" hidden></select>
    <select id="f-slot" class="f-catch" aria-label="时段" hidden></select>
    <select id="f-place" class="f-catch" aria-label="地点" hidden></select>
    <select id="f-how" class="f-catch" aria-label="水域或捉法" hidden></select>
    <select id="f-star" class="f-catch" aria-label="星级" hidden></select>
    <span id="count"></span>
  </div>
  <div class="meta" id="cnote" hidden></div>
  <details class="src"><summary>数据来源、生成方式和说明</summary><div id="srcbox"></div></details>
</header>
<main>
<table id="t">
<thead><tr id="thead">
<th class="c-name">名字（点小图看大图）</th>
<th title="大类 · 小类">分类</th>
<th title="背包物品 / 能互动 / 背景">背景还是能互动</th>
<th title="用手捡、用什么工具、最低几级、敲几下、几点体力、翻找">怎么互动</th>
<th title="掉什么（物品名加数量范围）；物品写怎么得到">掉落 / 来源</th>
<th title="会不会再长、再出现、多久">再出现</th>
<th>挡不挡路</th>
<th title="哪些地图、哪类区域">在哪出现</th>
<th>备注</th>
<th title="这一行从哪个文件读来，方便回查">数据出处</th>
</tr></thead>
<tbody></tbody>
</table>
<table id="t2" hidden>
<thead><tr>
<th class="c-name">名字（点小图看大图）</th>
<th>星级</th>
<th title="钓鱼写水域，捉虫写捉法">水域或捉法</th>
<th title="中文地名；要先打通关卡的写在特殊条件里">地点</th>
<th>季节</th>
<th title="游戏里实际卡的钟点（一天 6 点到次日 2 点）">时段</th>
<th title="只列那个季节真会出现的天气">天气</th>
<th title="稀有条件、只在哪天、要带的东西、要先打通的关卡、提醒">特殊条件</th>
<th>抓不抓得到</th>
<th title="这一行从哪个文件读来">数据出处</th>
</tr></thead>
<tbody></tbody>
</table>
</main>
<dialog id="viewer"><button id="vclose" type="button">关闭</button><div id="vtitle"></div><div id="vbox"><img id="vimg" alt=""></div><div id="vcap"></div></dialog>
<script>
const META=__META__;
const IMG=__IMG__;
const ROWS=__ROWS__;
const RI=META.refs_info||{files:[],refs:{}};
const item_refs_facts="tools/qa/world_catalog/item_facts.json";
const CROWS=__CROWS__;
const CM=__CMETA__;
const P="data:image/webp;base64,";
const CATS=[["","全部"],["item","物品"],["object","地上能碰的东西"],["decor","背景装饰"],["ground","地板地面"],["fish","鱼的出没"],["insect","虫的出没"],["weather","天气节日"],["balance","基础数值"],["mine","矿洞"],["reward","奖励"],["battle","斗虫"],["insect_life","虫子养成"],["game_rules","汇总规则"],["gear","渔具"],["story","主线与收集"]];
const CATN=Object.fromEntries(CATS);
const CATCH=["fish","insect"];
const C={cat:0,sub:1,name:2,id:3,kind:4,how:5,tools:6,drops:7,again:8,block:9,where:10,note:11,src:12,img:13,det:14,key:15};
// 物品页的表头（2026-11-15 用户要每样东西的全部信息：主表放摘要，点“详情”展开全部）
const HEAD0=[...document.querySelectorAll("#thead th")].map(th=>[th.textContent,th.title]);
const HEAD_ITEM=[["名字（点小图看大图，点详情看全部）",""],["分类","大类 · 小类"],["类型","背包物品、活物、界面用图"],["能做什么","吃、做料理、加工、种、捐博物馆、喂虫……"],
 ["怎么得到","商店、种、采集、掉落、钓捉、宝箱、心愿和任务奖励、信件……"],["价格","出货价（各品质）、卖给店、商店买价、加工后的价"],["谁要它","修复、订单、委托、心愿、送礼最爱的人"],
 ["在哪","种在哪、在哪采、在哪钓捉（游戏实际）、哪家店"],["主要规则","季节、成熟天数、星级、属性、占地……"],["数据出处","物品表里的位置；全部引用在详情最后"]];
function setHead(){document.getElementById("t").classList.toggle("im",st.cat==="item");const hs=st.cat==="item"?HEAD_ITEM:HEAD0;[...document.querySelectorAll("#thead th")].forEach((th,i)=>{th.textContent=hs[i][0];th.title=hs[i][1];});}
const K={cat:0,name:1,id:2,stars:3,how:4,where:5,places:6,se:7,set:8,win:9,wint:10,we:11,wet:12,special:13,status:14,src:15,img:16,first:17,diff:18};
const st={cat:"",kind:"",tool:"",sub:"",q:[]};
const cs={season:"",weather:"",slot:"",place:"",how:"",star:""};
const esc=s=>String(s).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
const txt=s=>esc(s).replace(/\n/g,"<br>");
const kcls=k=>k==="背包物品"?"k-item":k==="能互动"?"k-act":k.startsWith("背景")?"k-bg":"k-other";
document.getElementById("meta").textContent="生成于 "+META.time+" · 共 "+ROWS.length+" 行 · "+META.missing+" 行没图";
const sb=document.getElementById("srcbox");
sb.innerHTML="<p>由 <code>"+esc(META.script)+"</code> 生成（代码版本 "+esc(META.commit)+"）。所有内容都从游戏实际在用的数据和图读出，改表、换图、改地图后重跑即更新："+
 "<br><code>"+esc(META.cmd)+"</code></p><p>小图 "+META.thumb+" 像素，大图最长边 "+META.big+" 像素（WebP 压缩内嵌）。“名字”列下面的灰字是编号或图名；每行最后一列是这一行的数据出处。</p><ul>"+
 META.sources.map(s=>"<li><code>"+esc(s[0])+"</code>"+(s[1]?"："+esc(s[1]):"")+"</li>").join("")+"</ul>"+
 "<p>规则表目录（<code>config/rules_index.json</code>）：能写成数字或条件的规则都在这些表里，代码只留计算公式；改规则就改表。数据指纹 <code>"+esc(META.data_fingerprint||"")+"</code>（表的内容变了没重跑总览，测试会报）。</p><ul>"+
 (META.rules||[]).filter(t=>t.kind==="rules").map(t=>"<li><b>"+esc(t.title)+"</b> <code>"+esc(t.file)+"</code>："+esc(t.manages)+"（读表 "+esc(t.reader)+"；总览 "+esc(t.overview.join("、"))+"）</li>").join("")+"</ul>"+
 "<p><b>物品页的详情怎么来的</b>（2026-11-15，<code>tools/qa/world_catalog/item_refs.py</code>）：不靠手写清单，把游戏加载的 "+RI.files.length+" 张表全扫一遍，凡是写到某物品编号或中文物品名的地方都算一条引用，共 "+RI.total+" 条，"+
 "按表和位置归成价格、怎么得到、能做什么、谁要它、送礼、斗虫与养虫、其他规则（认得的 "+RI.claimed+" 条写成人话，认不得的原样进“其他引用”），每样东西详情最后列着它的全部引用。"+
 "商店季节和解锁、出货价、能吃回多少、料理增益、喂虫、每个村民的送礼档位、博物馆展厅读 <code>"+esc(item_refs_facts)+"</code>（"+esc(RI.facts_run||"")+" 调游戏读表模块算的，生成于 "+esc(RI.facts_generated||"?")+"）"+
 ((RI.facts_stale||[]).length?"<b class=\"bad\">；提醒：算完后这些文件改过，先重跑："+esc(RI.facts_stale.join("、"))+"</b>":"")+"。测试 <code>tests/tools/test_item_refs_overview.py</code> 另扫一遍，有引用没列进总览就报错。</p>"+
 "<ul>"+RI.files.map((f,i)=>"<li><code>"+esc(f)+"</code> "+esc(RI.titles[i])+"：引用 "+RI.per_file[i]+" 条</li>").join("")+"</ul>"+
 "<p>不扫的：</p><ul>"+(RI.not_scanned||[]).map(x=>"<li><code>"+esc(x[0])+"</code>："+esc(x[1])+"</li>").join("")+"</ul>"+
 "<p>名字或编号和物品撞上、但不是物品的（不算引用）：</p><ul>"+(RI.not_item||[]).map(x=>"<li><code>"+esc(x[0])+"</code>："+esc(x[1])+"（"+x[2]+" 处）</li>").join("")+"</ul>";
const tb=document.querySelector("#t tbody");
// 物品行：送礼一节按 META.gifts 的档位代码还原成人名；主表的几格摘要按详情现算（Python 那边不重复存）
const GF=META.gifts||{};
function giftRows(key){const code=(GF.codes||{})[key];if(!code)return [];const out=[];
 for(const [ch,name,val] of [...GF.tiers.filter(t=>t[0]!=="n"),...GF.tiers.filter(t=>t[0]==="n")]){const who=[];for(let i=0;i<code.length;i++)if(code[i]===ch)who.push(GF.names[i]);
  if(who.length)out.push([name+"（好感 "+(val>0?"+":"")+val+"）",who.length+" 人："+who.join("、")]);}
 out.push(["送礼规则",GF.rule]);return out;}
function brief(det,name,limit){const s=det.find(x=>x[0]===name);if(!s)return "—";
 const lines=s[1].map(([lb,v])=>lb+(v?"："+v:""));const short=lines.slice(0,limit).map(l=>l.length<=70?l:l.slice(0,68)+"…");
 if(lines.length>limit)short.push("…另 "+(lines.length-limit)+" 条，点“详情”看全部");return short.join("\n");}
for(const r of ROWS){if(!r[C.det])continue;const det=r[C.det];
 for(const s of det)if(s[0]==="送礼"){const i=s[1].findIndex(x=>x[0]==="@每个村民");if(i>=0)s[1].splice(i,1,...giftRows(r[C.key]));}
 r[C.how]=brief(det,"能做什么",4);r[C.drops]=brief(det,"怎么得到",4);r[C.again]=brief(det,"价格",4);
 let need=brief(det,"谁要它",3);const g=det.find(s=>s[0]==="送礼");const love=g&&g[1].find(x=>x[0].startsWith("最爱"));
 if(love)need=(need==="—"?"":need+"\n")+"送礼最爱："+(love[1].length<=40?love[1]:love[1].slice(0,38)+"…");
 r[C.block]=need;
 const rules=((det.find(s=>s[0]==="其他规则")||[0,[]])[1]).filter(x=>x[0]!=="类别");
 r[C.note]=rules.slice(0,4).map(([lb,v])=>v?lb+"："+v:lb).join("\n")||"—";}
tb.innerHTML=ROWS.map((r,i)=>{
 const im=IMG[r[C.img]];
 const pic=im?'<button class="pic" type="button" data-i="'+i+'" aria-label="看大图"><img src="'+P+im[0]+'" alt="" width="'+Math.min(48,im[7])+'"></button>':'<span class="pic none">无图</span>';
 const tags=r[C.tools].map(t=>'<span class="tag">'+esc(t)+'</span>').join("");
 const db=r[C.det]?'<button class="dbtn" type="button" data-d="'+i+'" aria-expanded="false">详情 ▸</button>':'';
 return '<tr><td class="c-name"><div class="cn">'+pic+'<div class="nm"><b>'+esc(r[C.name])+'</b><code>'+esc(r[C.id])+'</code>'+db+'</div></div></td>'+
 '<td class="w-cat">'+esc(CATN[r[C.cat]])+'<br><small>'+esc(r[C.sub])+'</small></td>'+
 '<td><span class="k '+kcls(r[C.kind])+'">'+esc(r[C.kind])+'</span></td>'+
 '<td class="w-how"><div class="cl">'+(tags?tags+"<br>":"")+txt(r[C.how])+'</div></td>'+
 '<td class="w-drop"><div class="cl">'+txt(r[C.drops])+'</div></td>'+
 '<td class="w-again"><div class="cl">'+txt(r[C.again])+'</div></td>'+
 '<td class="w-block">'+txt(r[C.block])+'</td>'+
 '<td class="w-where"><div class="cl">'+txt(r[C.where])+'</div></td>'+
 '<td class="w-note"><div class="cl">'+txt(r[C.note])+'</div></td>'+
 '<td class="w-src"><div class="cl">'+txt(r[C.src])+'</div></td></tr>';
}).join("");
const trs=[...tb.rows];
const hay=ROWS.map(r=>[r[C.name],r[C.id],r[C.sub],r[C.how],r[C.tools].join(" "),r[C.drops],r[C.again],r[C.where],r[C.note],r[C.src],
 r[C.det]?r[C.det].map(s=>s[0]+" "+s[1].map(x=>x.join(" ")).join(" ")).join(" "):""].join(" ").toLowerCase());
// 详情：点开时才画（[[分节名, [[标签, 内容]…]]…]，最后一块是这样东西在各张表里的全部引用，按 REFS 画）
const openDet=new Map();
function detHtml(r){
 const secs=r[C.det].map(([n,rows])=>'<div class="dsec"><h4>'+esc(n)+'</h4><ul>'+rows.map(([lb,v])=>'<li><b>'+esc(lb)+'</b>'+(v?'：'+txt(v):'')+'</li>').join("")+'</ul></div>');
 const refs=(RI.refs[r[C.key]]||[]);
 secs.push('<div class="dsec d-src"><h4>数据出处（反查到的全部引用 '+refs.reduce((a,x)=>a+x[2],0)+' 条；物品表自己的字段另算）</h4><ul><li><code>'+esc(r[C.src])+'</code></li>'+
  refs.map(([f,pa,n])=>'<li><code>'+esc(RI.files[f])+'</code> → <code>'+esc(pa)+'</code>'+(n>1?' ×'+n:'')+'</li>').join("")+'</ul></div>');
 return '<td colspan="10"><div class="dbox">'+secs.join("")+'</div></td>';
}
function toggleDet(i,btn){
 if(openDet.has(i)){openDet.get(i).remove();openDet.delete(i);btn.setAttribute("aria-expanded","false");btn.textContent="详情 ▸";return;}
 const tr=document.createElement("tr");tr.className="det";tr.innerHTML=detHtml(ROWS[i]);trs[i].after(tr);openDet.set(i,tr);
 btn.setAttribute("aria-expanded","true");btn.textContent="收起 ▾";
}
// 鱼、虫的出没（2026-11-15）：每种鱼、虫的每一种抓法一行，按季节、天气、时段、地点、水域或捉法、星级筛。
const tb2=document.querySelector("#t2 tbody");
tb2.innerHTML=CROWS.map((r,i)=>{
 const im=IMG[r[K.img]];
 const pic=im?'<button class="pic" type="button" data-c="'+i+'" aria-label="看大图"><img src="'+P+im[0]+'" alt="" width="'+Math.min(48,im[7])+'"></button>':'<span class="pic none">无图</span>';
 const bad=!r[K.status].startsWith("能")&&!r[K.status].startsWith("另有");
 return '<tr class="'+(r[K.first]?'first':'next')+'"><td class="c-name"><div class="cn">'+pic+'<div class="nm"><b>'+esc(r[K.name])+'</b><code>'+esc(r[K.id])+'</code></div></div></td>'+
 '<td class="w-star">'+"★".repeat(r[K.stars])+(r[K.diff]!=null?'<br><small title="钓鱼难度值（物品表 fish.difficulty，15～110）">难度 '+r[K.diff]+'</small>':'')+'</td>'+
 '<td class="w-way">'+esc(r[K.how])+'</td>'+
 '<td class="w-where"><div class="cl">'+txt(r[K.where])+'</div></td>'+
 '<td class="w-season">'+esc(r[K.set])+'</td>'+
 '<td class="w-when">'+esc(r[K.wint])+'</td>'+
 '<td class="w-weather"><div class="cl">'+txt(r[K.wet])+'</div></td>'+
 '<td class="w-note"><div class="cl">'+txt(r[K.special])+'</div></td>'+
 '<td class="w-status'+(bad?' bad':'')+'">'+txt(r[K.status])+'</td>'+
 '<td class="w-src"><div class="cl">'+txt(r[K.src])+'</div></td></tr>';
}).join("");
const trs2=[...tb2.rows];
const hay2=CROWS.map(r=>[r[K.name],r[K.id],r[K.how],r[K.where],r[K.set],r[K.wint],r[K.wet],r[K.special],r[K.status]].join(" ").toLowerCase());
const $=id=>document.getElementById(id);
function opts(sel,label,vals,cur){sel.innerHTML='<option value="">'+label+'：全部</option>'+vals.map(v=>'<option'+(v===cur?' selected':'')+'>'+esc(v)+'</option>').join("");}
function kopts(sel,label,pairs,cur){sel.innerHTML='<option value="">'+label+'：全部</option>'+pairs.map(([v,t])=>'<option value="'+esc(v)+'"'+(v===cur?' selected':'')+'>'+esc(t)+'</option>').join("");}
function catchMode(){return CATCH.includes(st.cat);}
function cmatch(r){
 if(cs.season&&!r[K.se].includes(cs.season))return false;
 if(cs.weather){const ss=cs.season?[cs.season]:Object.keys(r[K.we]);if(!ss.some(s=>(r[K.we][s]||[]).includes(cs.weather)))return false;}
 if(cs.slot!==""){const a=CM.slots[+cs.slot][1],b=CM.slots[+cs.slot][2];if(!r[K.win].some(w=>w[0]<b&&w[1]>a))return false;}
 if(cs.place&&!r[K.places].includes(cs.place))return false;
 if(cs.how&&r[K.how]!==cs.how)return false;
 if(cs.star&&String(r[K.stars])!==cs.star)return false;
 return true;
}
function refreshCatch(){
 const inCat=CROWS.filter(r=>r[K.cat]===st.cat);
 kopts($("f-season"),"季节",CM.seasons||[],cs.season);
 kopts($("f-weather"),"天气",CM.weathers||[],cs.weather);
 kopts($("f-slot"),"时段",(CM.slots||[]).map((s,i)=>[String(i),s[0]]),cs.slot);
 const places=(CM.maps||[]).filter(p=>inCat.some(r=>r[K.places].includes(p)));
 if(!places.includes(cs.place))cs.place="";
 opts($("f-place"),"地点",places,cs.place);
 const hows=[...new Set(inCat.map(r=>r[K.how]))];
 if(!hows.includes(cs.how))cs.how="";
 opts($("f-how"),st.cat==="fish"?"水域":"捉法",hows,cs.how);
 kopts($("f-star"),"星级",[1,2,3,4,5].map(n=>[String(n),"★".repeat(n)]),cs.star);
 const cn=$("cnote");
 cn.className=CM.stale&&CM.stale.length?"meta stale":"meta";
 cn.textContent=CM.missing?"没有核对结果：先跑 "+CM.run+" 再生成总览。":("这两页读 "+CM.run+" 照游戏实际的读法算好的表（生成于 "+CM.generated+"）。每种的每一种抓法一行；季节、天气、时段、地点一起选就是“这时候、在这儿能抓什么”。"+
  (CM.stale&&CM.stale.length?" 提醒：算完以后这些文件又改过，表可能过期，先重跑："+CM.stale.join("、"):""));
}
function refreshOpts(){
 setHead();
 if(catchMode()){refreshCatch();return;}
 const inCat=ROWS.filter(r=>!st.cat||r[C.cat]===st.cat);
 const subs=[...new Set(inCat.map(r=>r[C.sub]))];
 if(!subs.includes(st.sub))st.sub="";
 opts($("f-sub"),"小类",subs,st.sub);
 const kinds=[...new Set(inCat.map(r=>r[C.kind]))];
 if(!kinds.includes(st.kind))st.kind="";
 opts($("f-kind"),"能不能互动",kinds,st.kind);
 const tools=[...new Set(inCat.flatMap(r=>r[C.tools]))];
 if(!tools.includes(st.tool))st.tool="";
 opts($("f-tool"),"用什么工具",tools,st.tool);
}
function apply(){
 let n=0;
 const cm=catchMode();
 $("t").hidden=cm;$("t2").hidden=!cm;$("cnote").hidden=!cm;
 for(const e of document.querySelectorAll(".f-main"))e.hidden=cm;
 for(const e of document.querySelectorAll(".f-catch"))e.hidden=!cm;
 if(cm){
  // 同一种的几条抓法挨着放；筛完以后每种留下的第一条正常显示名字和小图，后面几条淡一些（原来按固定的第一条，第一条被筛掉时名字整行发灰）
  let all=0,last="";const kinds=new Set();
  for(let i=0;i<CROWS.length;i++){const r=CROWS[i];const mine=r[K.cat]===st.cat;if(mine)all++;
   const ok=mine&&cmatch(r)&&st.q.every(w=>hay2[i].includes(w));trs2[i].hidden=!ok;
   if(ok){n++;kinds.add(r[K.id]);const lead=r[K.id]!==last;trs2[i].classList.toggle("first",lead);trs2[i].classList.toggle("next",!lead);last=r[K.id];}}
  $("count").textContent="显示 "+kinds.size+" 种、"+n+" / "+all+" 行";
  return;
 }
 for(let i=0;i<ROWS.length;i++){const r=ROWS[i];
  const ok=(!st.exact||st.exact.includes(r[C.name]))&&(!st.cat||r[C.cat]===st.cat)&&(!st.kind||r[C.kind]===st.kind)&&(!st.tool||r[C.tools].includes(st.tool))&&(!st.sub||r[C.sub]===st.sub)&&st.q.every(w=>hay[i].includes(w));
  trs[i].hidden=!ok;if(ok)n++;const dr=openDet.get(i);if(dr)dr.hidden=!ok;}
 $("count").textContent="显示 "+n+" / "+ROWS.length+" 行";
}
const tabs=$("tabs");
const tabCount=k=>CATCH.includes(k)?new Set(CROWS.filter(r=>r[K.cat]===k).map(r=>r[K.id])).size:(k?ROWS.filter(r=>r[C.cat]===k).length:ROWS.length);
tabs.innerHTML=CATS.map(([k,n])=>'<button type="button" role="tab" data-c="'+k+'" aria-selected="'+(k===st.cat)+'">'+n+" "+tabCount(k)+'</button>').join("");
tabs.addEventListener("click",e=>{const b=e.target.closest("button");if(!b)return;st.cat=b.dataset.c;
 for(const x of tabs.children)x.setAttribute("aria-selected",String(x===b));refreshOpts();apply();try{history.replaceState(null,"","#"+st.cat)}catch(_){}});
$("q").addEventListener("input",e=>{st.exact=null;st.q=e.target.value.toLowerCase().split(/\s+/).filter(Boolean);apply();});
$("f-kind").addEventListener("change",e=>{st.kind=e.target.value;apply();});
$("f-tool").addEventListener("change",e=>{st.tool=e.target.value;apply();});
$("f-sub").addEventListener("change",e=>{st.sub=e.target.value;apply();});
for(const [id,key] of [["f-season","season"],["f-weather","weather"],["f-slot","slot"],["f-place","place"],["f-how","how"],["f-star","star"]])
 $(id).addEventListener("change",e=>{cs[key]=e.target.value;apply();});
const dlg=$("viewer");
function showBig(name,im){const v=$("vimg");
  const k=Math.max(1,Math.min(6,Math.floor(320/Math.max(im[2],im[3]))));
  v.src=P+im[1];v.style.width=(im[2]*k)+"px";v.style.imageRendering=k>1?"pixelated":"auto";
  $("vtitle").textContent=name;
  $("vcap").textContent="图："+im[6]+"（原图 "+im[4]+"×"+im[5]+"，这里存的是 "+im[2]+"×"+im[3]+"）";
  if(dlg.showModal)dlg.showModal();else dlg.setAttribute("open","");}
tb.addEventListener("click",e=>{
 const b=e.target.closest("button.pic");
 if(b){const r=ROWS[+b.dataset.i];showBig(r[C.name],IMG[r[C.img]]);return;}
 const d=e.target.closest("button.dbtn");if(d){toggleDet(+d.dataset.d,d);return;}
 const c=e.target.closest(".cl");if(c)c.classList.toggle("open");
});
tb2.addEventListener("click",e=>{
 const b=e.target.closest("button.pic");
 if(b){const r=CROWS[+b.dataset.c];showBig(r[K.name],IMG[r[K.img]]);return;}
 const c=e.target.closest(".cl");if(c)c.classList.toggle("open");
});
$("vclose").addEventListener("click",()=>dlg.close());
dlg.addEventListener("click",e=>{if(e.target===dlg)dlg.close();});
// 网址 #页/搜索词（如 #item/韭菜）：直接打开那一页、搜那个词，搜到 3 行以内的自动展开详情（2026-11-15，方便发链接）
const [h,hq]=(()=>{const x=decodeURIComponent(location.hash.slice(1));const k=x.indexOf("/");return k<0?[x,""]:[x.slice(0,k),x.slice(k+1)];})();
if(CATN[h]!==undefined&&h){st.cat=h;for(const x of tabs.children){x.setAttribute("aria-selected",String(x.dataset.c===h));if(x.dataset.c===h)x.scrollIntoView({block:"nearest",inline:"nearest"});}}
refreshOpts();apply();
// 搜索词前面加 = 只看名字正好是它的（#item/=韭菜）
if(hq){const ex=hq.startsWith("=");const w=ex?hq.slice(1):hq;
 if(ex){st.exact=w.split(/[,，]/);}else{$("q").value=w;st.q=w.toLowerCase().split(/\s+/).filter(Boolean);}apply();
 const vis=trs.map((tr,i)=>[tr,i]).filter(([tr,i])=>!tr.hidden&&ROWS[i][C.det]);
 if(vis.length<=3)for(const [tr,i] of vis)toggleDet(i,tr.querySelector("button.dbtn"));}
</script>
</body>
</html>
"""


def git_commit():
    try:
        return subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True, timeout=10).stdout.strip() or "?"
    except Exception:
        return "?"


BRIEF_COLS = ("how", "drops", "again", "block", "note")  # 物品行这几格网页里按详情现算（JS 的 briefs），这里不存


def build_html(rows, img_data, meta, crows=(), cmeta=None):
    packed_rows = [[("" if r["det"] and c in BRIEF_COLS else r[c]) for c in COLS] for r in rows]
    packed_catch = [[r[c] for c in CATCH_COLS] for r in crows]

    def j(o):
        return json.dumps(o, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    return (HTML.replace("__META__", j(meta)).replace("__IMG__", j(img_data)).replace("__ROWS__", j(packed_rows))
            .replace("__CROWS__", j(packed_catch)).replace("__CMETA__", j(cmeta or {"missing": True, "slots": TIME_SLOTS})))


def main():
    ap = argparse.ArgumentParser(description="生成全物品总览网页")
    ap.add_argument("--sample", type=int, default=0, help="另外打印随机几行和它们的出处（抽查用）")
    ap.add_argument("--seed", type=int, default=0, help="抽查的随机种子（默认按时间）")
    ap.add_argument("--out", default=str(OUT), help="输出路径")
    ap.add_argument("--dump-rows", default="", help="只把各行写成 JSON 到这个路径（不压图、不出网页，检查内容用）")
    args = ap.parse_args()

    d = Data()
    imgs = Images()
    decor, fills, placements, tex_slots, kind_cells, high_cells, styles = scan_maps(d)
    crows, cmeta, d.catch_where = catch_rows(d, imgs)
    rows = item_rows(d, imgs)
    rows += object_rows(d, imgs, placements)
    rows += decor_rows(d, imgs, decor)
    rows += ground_rows(d, imgs, fills, tex_slots, kind_cells, high_cells, styles)
    rows += rules_pages.rule_rows(d, imgs, row)
    for t in rules_pages.overview_tables():
        note_source(t["file"], "规则表：%s（表目录 %s）" % (t["title"], rules_pages.INDEX))

    missing = [r for r in rows if not r["img"] and r["cat"] in ("item", "object", "decor", "ground")]
    if args.sample:
        rnd = random.Random(args.seed or None)
        paths = {k: p for p, k in imgs.keys.items()}
        print("抽查 %d 行（种子 %s）：" % (args.sample, args.seed or "随机"))
        for i in sorted(rnd.sample(range(len(rows)), min(args.sample, len(rows)))):
            r = rows[i]
            print(json.dumps({"行": i, **{k: r[k] for k in COLS if k != "img"}, "图": paths.get(r["img"], "")}, ensure_ascii=False))
    if args.dump_rows:
        paths = {k: p for p, k in imgs.keys.items()}
        Path(args.dump_rows).write_text(json.dumps([dict(r, img=paths.get(r["img"], "")) for r in rows], ensure_ascii=False, indent=0), encoding="utf-8")
        catch_dump = Path(args.dump_rows).with_suffix(".catch.json")
        catch_dump.write_text(json.dumps([dict(r, img=paths.get(r["img"], "")) for r in crows], ensure_ascii=False, indent=0), encoding="utf-8")
        print("写出 %d 行到 %s（没图 %d 行），鱼、虫的出没 %d 行到 %s" % (len(rows), args.dump_rows, len(missing), len(crows), catch_dump))
        return 0
    meta = {"time": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"), "commit": git_commit(), "script": SCRIPT,
            "cmd": "uv run --offline --with pillow python " + SCRIPT, "thumb": THUMB_PX, "big": 0,
            "missing": len(missing), "sources": SOURCES,
            "data_fingerprint": rules_pages.data_fingerprint(), "rules": rules_pages.summary(), "refs_info": getattr(d, "refs_info", {}),
            "gifts": getattr(d, "gift_info", {})}
    html_text, used = "", 0
    for big in BIG_STEPS:
        img_data = imgs.render(big)
        meta["big"] = big
        html_text = build_html(rows, img_data, meta, crows, cmeta)
        used = len(html_text.encode("utf-8"))
        print("大图最长边 %d 像素：文件 %.2f MB" % (big, used / 1e6))
        if used <= LIMIT_BYTES:
            break
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(html_text, encoding="utf-8", newline="\n")

    per = collections.Counter(r["cat"] for r in rows)
    names = {"item": "物品", "object": "地上能碰的东西", "decor": "背景装饰", "ground": "地板地面"}
    print("写出 %s（%.2f MB，%d 张图）" % (out.relative_to(ROOT) if out.is_relative_to(ROOT) else out, used / 1e6, len(imgs.keys)))
    for c, label in (("weather", "天气节日"), ("balance", "基础数值"), ("mine", "矿洞"), ("reward", "奖励"), ("battle", "斗虫"), ("insect_life", "虫子养成"), ("game_rules", "汇总规则"), ("gear", "渔具"), ("story", "主线与收集")):
        print("  %s：%d 行" % (label, per[c]))
    print("  数据指纹 %s（规则表 %d 张）" % (meta["data_fingerprint"][:16], len(rules_pages.overview_tables())))
    for c in ("item", "object", "decor", "ground"):
        miss = [r for r in missing if r["cat"] == c]
        print("  %s：%d 行，没图 %d 行" % (names[c], per[c], len(miss)))
        for r in miss:
            reason = imgs.missing_reason.get((c, r["id"].split("（")[0]), "")
            print("    没图：%s（%s）%s" % (r["name"], r["id"], "：" + reason if reason else ""))
    for c, label in (("fish", "鱼的出没"), ("insect", "虫的出没")):
        mine = [r for r in crows if r["cat"] == c]
        print("  %s：%d 种、%d 行（每种抓法一行），没图 %d 种，抓不到 %d 种" % (label, len({r["id"] for r in mine}), len(mine),
              len({r["id"] for r in mine if not r["img"]}), len({r["id"] for r in mine if r["status"].startswith("抓不到")})))
    if cmeta.get("stale"):
        print("  提醒：鱼、虫两页的核对结果是旧的，先跑 %s" % CATCH_RUN)
    return 0


if __name__ == "__main__":
    sys.exit(main())
