#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""背景和地面的规则：Python 这边的读规则入口（2026-11-15）。和游戏里的 runtime/map_rules.gd 读同一张表、用同样的查法：
- 背景装饰：config/decor_rules.json（每种一行：挡不挡路、挡哪几格、前后遮挡、影子、能不能互动、四季）；
- 地面、玩家地砖、耕地：表里 ground 一节写的位置（tools/art/map_format/map_defs.gd 的 GROUND、FLOOR、TILLED），按那里去读，不抄一份。
全物品总览（build_overview.py）只通过这里拿背景和地面的规则。说明见 docs/gameplay/地上的东西总表.md 的“背景和地面的规则”。
"""
import json
import re
from pathlib import Path

TABLE = "config/decor_rules.json"
SEASON_DIRS = ("/summer/", "/autumn/", "/winter/")
RULE_TEXT = {"none": "不挡路", "foot": "挡脚下那格", "rect": "挡占地", "cells": "挡占地", "base": "矮的：整个底面挡",
             "row": "细长、贴地薄的：只挡脚下一行", "trunk": "只挡树干，树冠底下能走", "pillars": "只挡两根柱子", "strip": "挡它挂着的那一排坎格"}


# ---------------------------------------------------------------- GDScript 常量读取（总览也从这里用）

def gd_const(text, name):
    """读 GDScript 里 `const NAME := 字面量`（字典、数组、字符串），返回 Python 值。"""
    m = re.search(r"^const\s+%s\s*(?::\s*[A-Za-z]+\s*)?:?=\s*" % re.escape(name), text, re.M)
    if not m:
        raise KeyError(name)
    i = m.end()
    if text[i] == '"':
        return text[i + 1:text.index('"', i + 1)]
    if text[i] not in "{[":
        return gd_literal(text[i:text.index("\n", i)])
    opener = text[i]
    closer = "}" if opener == "{" else "]"
    depth, in_str, j = 0, False, i
    while j < len(text):
        c = text[j]
        if in_str:
            if c == "\\":
                j += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == "#":
            k = text.find("\n", j)
            j = len(text) if k < 0 else k
            continue
        elif c == opener:
            depth += 1
        elif c == closer:
            depth -= 1
            if depth == 0:
                return gd_literal(text[i:j + 1])
        j += 1
    raise ValueError(name)


def gd_literal(src):
    out, in_str, j = [], False, 0
    while j < len(src):  # 去掉字符串外的注释
        c = src[j]
        if in_str:
            out.append(c)
            if c == "\\":
                out.append(src[j + 1])
                j += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
            out.append(c)
        elif c == "#":
            k = src.find("\n", j)
            j = len(src) if k < 0 else k
            continue
        else:
            out.append(c)
        j += 1
    s = "".join(out)
    s = re.sub(r'Color\("([^"]*)"\)', r'"\1"', s)
    s = re.sub(r"Vector2i?\(([^()]*)\)", r"[\1]", s)
    s = re.sub(r",(\s*[}\]])", r"\1", s)
    return json.loads(s)


class MapRules:
    def __init__(self, root):
        """root：项目根目录。"""
        self.root = Path(root)
        self.doc = json.loads((self.root / TABLE).read_text(encoding="utf-8"))
        g = self.doc.get("ground", {})
        self.ground_source = str(g.get("source", "")).replace("res://", "", 1)
        self.ground_text = (self.root / self.ground_source).read_text(encoding="utf-8")
        self._by_art = {}
        for kid, k in self.kinds().items():
            self._by_art.setdefault(str(k.get("art", "")), []).append(kid)
        self._exc = {}
        for e in self.doc.get("exceptions", []):
            self._exc.setdefault((str(e.get("map", "")), str(e.get("kind", ""))), set()).update(tuple(c) for c in e.get("cells", []))

    # ---- 地面、地砖、耕地（map_defs.gd）
    def ground_table(self, name):
        if name not in self.doc.get("ground", {}).get("tables", {}):
            raise KeyError("规则表 ground.tables 里没有 %s" % name)
        return gd_const(self.ground_text, name)

    def ground_kinds(self):
        return self.ground_table("GROUND")

    def floor_kinds(self):
        return self.ground_table("FLOOR")

    def tilled_kinds(self):
        return self.ground_table("TILLED")

    # ---- 背景装饰（decor_rules.json）
    def kinds(self):
        return self.doc.get("kinds", {})

    def kind(self, kid):
        return self.kinds().get(kid, {})

    @staticmethod
    def spring_path(path):
        for s in SEASON_DIRS:
            path = path.replace(s, "/spring/")
        return path

    @staticmethod
    def node_category(node_name):
        """同 map_rules.gd：节点名“美术_<类别>_<序号>”里的类别（石垣横条“美术_石垣_<x>_<y>”）。"""
        n = node_name[3:] if node_name.startswith("美术_") else node_name
        parts = n.split("_")
        if len(parts) > 1 and re.fullmatch(r"-?\d+", parts[-1]):
            parts = parts[:-1]
        if len(parts) > 1 and parts[0] == "石垣" and re.fullmatch(r"-?\d+", parts[-1]):
            return "石垣"
        return "_".join(parts)

    def kind_for(self, art, node_name=""):
        """一张图（res:// 路径，加上节点名）是哪种装饰，表里没有为 ""。同 map_rules.gd 的 kind_for。"""
        ids = self._by_art.get(self.spring_path(art if art.startswith("res://") else "res://" + art), [])
        if not ids:
            return ""
        if len(ids) > 1 and node_name:
            cat = self.node_category(node_name)
            for kid in ids:
                if str(self.kind(kid).get("node", "")) == cat:
                    return kid
        return ids[0]

    def blocks(self, kid):
        return str(self.kind(kid).get("block", {}).get("rule", "none")) != "none"

    def interact(self, kid):
        return self.kind(kid).get("interact", [])

    def exceptions(self, map_id=""):
        return [e for e in self.doc.get("exceptions", []) if not map_id or str(e.get("map", "")) == map_id]

    # ---- 给人看的文字
    def block_text(self, kid):
        """挡不挡路、挡哪几格：如“挡 3×2 格（脚下那格往左 1 格起、往上 1 格起）：矮的：整个底面挡”。"""
        k = self.kind(kid)
        rule = str(k.get("block", {}).get("rule", "none"))
        why = str(k.get("note", ""))
        if rule == "none":
            return "不挡路" + ("（%s）" % why if why else "")
        cells = k.get("cells")
        if rule == "pillars":
            head = "挡路：只挡两根柱子"
        elif rule == "strip":
            head = "挡路：挡它挂着的那一排坎格（布局的坎格本来就挡）"
        elif cells:
            dx, dy, w, h = (int(v) for v in cells)
            pos = []
            pos.append("脚下那格" if dx == 0 else ("往左 %d 格起" % -dx if dx < 0 else "往右 %d 格起" % dx))
            if dy:
                pos.append("往上 %d 格起" % -dy if dy < 0 else "往下 %d 格起" % dy)
            head = "挡路：%d×%d 格（相对脚下那格：%s）" % (w, h, "、".join(pos))
        else:
            head = "挡路"
        if rule in ("base", "row", "trunk"):
            head += "，按实际大小算"
        return head + "；" + RULE_TEXT.get(rule, rule) + ("（%s）" % why if why and why not in RULE_TEXT.get(rule, "") else "")

    def interact_text(self, kid, map_name=lambda m: m):
        """能怎么互动：“出货（农场；runtime/clear_farm_map.gd → SITES.shipping_bin）”这样一条一行。"""
        out = []
        for it in self.interact(kid):
            maps = "、".join(map_name(m) for m in it.get("maps", []))
            out.append("%s（%s%s → %s%s）" % (it.get("what", ""), maps + "；" if maps else "", str(it.get("code", "")).replace("res://", "", 1),
                                           it.get("entry", ""), "；" + it["note"] if it.get("note") else ""))
        return "\n".join(out)
