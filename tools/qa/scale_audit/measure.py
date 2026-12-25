"""世界尺寸、底图裁框和实例记录。坐标均不含摄像机倍率。"""
import csv
import json
import math
import re
import struct
import sys
from collections import Counter
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageChops, ImageOps

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "reports/scale_audit_20261120"
sys.path.insert(0, str(ROOT / "tools/qa/world_catalog"))
from build_overview import parse_scene, scene_res, tile_cells, vec
from map_rules import MapRules, gd_const


def read(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")


def data(path):
    return json.loads(read(path))


def config(key):
    return data("config/" + key + ".json")


def table(name, header, rows):
    with (OUT / (name + ".csv")).open("w", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)


def nums(s):
    return tuple(float(x) for x in re.findall(r"[-+]?(?:\d*\.)?\d+(?:[eE][-+]?\d+)?", s.partition("(")[2]))


def fmt(x):
    return f"{x:.4f}".rstrip("0").rstrip(".") or "0"


def pair(values):
    return "×".join(fmt(v) for v in values)


def facts():
    """读取 Godot 4 bytes_to_var 的实际子集；未知类型及尾随字节直接报错。"""
    raw = (ROOT / "config/tile_map_facts.bin").read_bytes()
    pos = 0

    def unpack(code):
        nonlocal pos
        v, = struct.unpack_from("<" + code, raw, pos)
        pos += struct.calcsize("<" + code)
        return v

    def value():
        nonlocal pos
        tag = unpack("I")
        kind = tag & 255
        wide = bool(tag & 65536)
        if kind in (4, 29):
            n = unpack("I")
            v = raw[pos:pos+n]
            pos += (n + 3) & ~3
            return v.decode() if kind == 4 else v
        if kind == 2:
            return unpack("q" if wide else "i")
        if kind in (5, 6, 7, 8):
            code = ("d" if wide else "f") if kind in (5, 7) else "i"
            return tuple(unpack(code) for _ in range(2 if kind < 7 else 4))
        if kind == 27:
            return {value(): value() for _ in range(unpack("I") & 0x7fffffff)}
        if kind == 28:
            # 带元素类型的数组先存内建类型编号。
            if (tag >> 16) & 3:
                unpack("I")
            return [value() for _ in range(unpack("I") & 0x7fffffff)]
        raise ValueError(f"地图缓存类型 {tag:#x}，偏移 {pos-4}")

    result = value()
    assert pos == len(raw)
    return result["maps"]


@lru_cache(None)
def image_size(path):
    with Image.open(ROOT / path) as im:
        return im.size


@lru_cache(maxsize=110)
def sprite(path, box=(), flip=False, angle=0, recipe=""):
    with Image.open(ROOT / path) as f:
        im = f.convert("RGBA")
    if recipe == "主角分层":
        who = (ROOT / path).parent
        tints = {"top": "#eee5cf", "bottom": "#3e4f78", "shoes": "#6a4a2f"}
        for key in ("bottom", "top", "shoes", "hairskin", "hair", "face"):
            file = who / f"walk_{key}.png"
            if file.is_file():
                with Image.open(file) as layer:
                    rgba = layer.convert("RGBA")
                    if key in tints:
                        rgba = ImageChops.multiply(rgba, Image.new("RGBA",rgba.size,tints[key]))
                    im.alpha_composite(rgba)
    if box:
        im = im.crop(box)
    if flip:
        im = ImageOps.mirror(im)
    if angle:
        im = im.rotate(-angle, resample=Image.Resampling.BICUBIC, expand=True)
    return im


@lru_cache(None)
def visible(path, box, flip, angle, recipe):
    im = sprite(path, box, flip, angle, recipe)
    bounds = im.getchannel("A").point(lambda a: 255 if a >= 16 else 0).getbbox()
    if not bounds:
        raise ValueError(f"画面全透明 {path} {box}")
    return bounds


@dataclass
class Item:
    group: str
    sub: str
    name: str
    path: str
    scale: tuple
    source: str
    box: tuple = ()
    angle: float = 0
    recipe: str = ""
    note: str = ""
    physical: Counter = field(default_factory=Counter)
    areas: set = field(default_factory=set)
    blocks: set = field(default_factory=set)
    conditions: set = field(default_factory=set)

    @property
    def bbox(self):
        return visible(self.path, self.box, False, self.angle, self.recipe)

    @property
    def tiles(self):
        l, t, r, b = self.bbox
        return ((r-l)*self.scale[0]/16, (b-t)*self.scale[1]/16)

    @property
    def frame(self):
        if self.box:
            l,t,r,b = self.box
            return r-l,b-t
        return image_size(self.path)


class Inventory:
    def __init__(self):
        self.items = {}
        self.places = []
        self.exits = []
        self.ground = []
        self.map_names = {}
        self.engine_counts = []
        self.seasons = []
        self.sources = Counter()

    def add(self, group, sub, name, path, *, scale=(.25,.25), source, box=(), angle=0,
            recipe="", note="", area="", count=None, block="", pos="", tag="", node="", condition=""):
        path = str(path).removeprefix("res://")
        if not (ROOT / path).is_file():
            raise FileNotFoundError(path)
        key = (group, sub, name, path, tuple(scale), source, tuple(box), angle, recipe, note)
        item = self.items.get(key)
        if item is None:
            item = self.items[key] = Item(*key)
            item.uid = f"A{len(self.items):05d}"
        if block:
            item.blocks.add(block)
        if area:
            item.areas.add(area)
        if condition:
            item.conditions.add(condition)
        if count is not None:
            item.physical[area] += count
            self.places.append((item.uid, area, node, pos, count, block, tag, condition, source))
        return item


def classify(name, path, node="", indoor=False):
    stem = Path(path).stem
    s = name + " " + node
    for test, cat, sub in [
        (stem.startswith(("house_", "later_牧棚")) or node=="房子","建筑","建筑外观"),
        (stem.startswith("wildtree_") or "能砍的树" in s,"可砍树","成树"),
        (any(x in node for x in ("林子","装饰树")) or stem.startswith("tree_"),"装饰树","林木"),
        ("窗" in name and not any(x in name for x in ("窗帘","窗下","窗台","窗边")) or stem.startswith("window_"),"窗","独立窗"),
        (stem.startswith("door_") or name.endswith(("扇门","木门","拉门")),"门","独立门"),
        ("被褥" in name or "铺盖" in name or "布团" in name,"被褥","双人被褥" if "双" in name else "单人被褥"),
        ("冰箱" in name or "冰柜" in name,"冰箱","商用宽冰柜" if "冰柜" in name else "小冰箱" if "小冰箱" in name else "家用冰箱"),
        ("床头柜" in name,"柜","床头柜"),
        ("床" in name and not any(w in name for w in ("灯","画","凳","桌","柜","床边","床铺旁")),"床","双层床" if "双层" in name else "双人床" if "双" in name else "儿童床" if any(w in name for w in ("儿童","小床")) else "诊疗床" if any(w in name for w in ("处置","诊疗")) else "床台" if "床台" in name else "单人床"),
        ("书架" in name or "书柜" in name,"书架","书架"),
        ("沙发" in name or "卡座" in name,"沙发","沙发"),
        (any(w in name for w in ("椅","凳","坐垫","长椅")),"椅凳","坐垫" if "垫" in name else "长椅" if "长" in name else "凳" if "凳" in name else "椅"),
        (any(w in name for w in ("电视","显像管")),"电视","电视"),
        ("告示板" in name,"标牌","告示板"),
        ("光斑" in name,"户外景物","光照投影"),
        ("路灯" in s or "街灯" in s,"路灯","路灯"),
        (any(w in name for w in ("灯","烛")),"灯具","落地灯" if "落地" in name else "灯具"),
        (any(w in name for w in ("柜","橱","箪笥")),"柜","公共更衣排柜" if "成排衣柜" in name else "衣柜" if any(w in name for w in ("衣柜","箪笥","衣橱")) else "展柜" if any(w in name for w in ("展柜","台座柜","陈列柜")) else "柜台" if "柜台" in name else "储物柜"),
        (any(w in name for w in ("桌","几","书案")),"桌","矮桌" if any(w in name for w in ("矮","茶几")) else "桌"),
        (any(w in s for w in ("栅","篱笆","围栏","栏杆")),"栅栏","栏段"),
        (any(w in s for w in ("灌木","绿篱","矮树丛")) or stem.startswith("shrub"),"灌木","灌木"),
        (any(w in s for w in ("标牌","站牌","路牌","告示","指示牌","招牌","牌坊","立牌")),"标牌","标牌"),
        (any(w in s for w in ("礁石","石块","岩块","大石","石头")) or stem.startswith(("reef_","rock_")),"石头","岩石"),
        (any(w in name for w in ("地毯","脚垫","地席","壁纸","挂画","壁画","屏风","挂毯","门帘")),"挂饰与软装","室内软装"),
        (any(w in name for w in ("盆栽","盆景","插花","花盆","盆花")),"盆栽","室内盆栽"),
    ]:
        if test:
            return cat,sub
    return ("室内陈设","陈设") if indoor else ("户外景物","场景摆件")
