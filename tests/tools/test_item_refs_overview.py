# -*- coding: utf-8 -*-
"""全物品总览“物品”页列全了每样东西在各张表里的引用（2026-11-15，用户：“关于这一样东西的所有信息，你都得写上”）。

这里不用总览脚本的扫描，另扫一遍游戏加载的表（表目录 config/rules_index.json 的规则表、内容表，加上 item_refs.EXTRA_FILES），
凡是写到物品编号（物品表的键、运行时编号）或中文物品名的地方都算一条引用；排除的只认 item_refs.NOT_SCANNED（不扫的文件）
和 item_refs.NOT_ITEM（和物品同名但不是物品的位置，每条带理由，总览说明里也列着）。
每条引用都要出现在总览网页的 META.refs_info.refs 里（物品详情最后的“数据出处”按它画），条数也要对得上；
另查每样物品都有一行带详情，运行时资料表 tools/qa/world_catalog/item_facts.json 没过期。
"""
import hashlib
import json
import re
import sys
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/qa/world_catalog"))
import item_refs  # noqa: E402  只取它的排除清单（数据），扫描在下面另写

OVERVIEW = ROOT / "reports/全物品总览/全物品总览.html"
CMD = "uv run --offline --with pillow python tools/qa/world_catalog/build_overview.py"


def load(f):
    return json.loads((ROOT / f).read_text(encoding="utf-8"))


def const(text, name):
    m = re.search(r"const %s=(.*?);\n" % name, text, re.S)
    return json.loads(m.group(1)) if m else None


class ItemRefsOverview(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = OVERVIEW.read_text(encoding="utf-8") if OVERVIEW.is_file() else ""
        doc = load("config/items_v2.json")
        cls.items = doc["items"]
        cls.rid = {v.get("rid", k): k for k, v in cls.items.items()}
        cls.name = {}
        for k, v in cls.items.items():
            cls.name.setdefault(v["name"], k)

    def key(self, s):
        if not isinstance(s, str):
            return ""
        if s in self.items:
            return s
        return self.rid.get(s) or self.name.get(s, "")

    def scan(self):
        files = [t["file"] for t in load("config/rules_index.json")["tables"]
                 if t["kind"] in ("rules", "content") and t["file"].endswith(".json") and t["file"] not in item_refs.NOT_SCANNED]
        files += [f for f, _ in item_refs.EXTRA_FILES if (ROOT / f).is_file()]
        skip = [(f, re.compile(p)) for f, p, _ in item_refs.NOT_ITEM]
        found = Counter()

        def seg(p):
            if isinstance(p, int):
                return "#"
            return "*" if self.key(p) else str(p).replace(".", "·")

        def add(k, f, path, is_key):
            dotted = ".".join(str(p).replace(".", "·") for p in path) + ("@键" if is_key else "")
            if any(ff == f and rx.search(dotted) for ff, rx in skip):
                return
            if f == "config/items_v2.json" and len(path) >= 2 and path[0] == "items" and path[1] == k:
                return  # 物品自己的字段
            found[(k, f, ".".join(seg(p) for p in path) + ("@键" if is_key else ""))] += 1

        def walk(o, path, f):
            if isinstance(o, dict):
                for k, v in o.items():
                    if self.key(k):
                        add(self.key(k), f, path + [k], True)
                    walk(v, path + [k], f)
            elif isinstance(o, list):
                for i, v in enumerate(o):
                    walk(v, path + [i], f)
            elif self.key(o):
                add(self.key(o), f, path, False)

        for f in files:
            walk(load(f), [], f)
        return files, found

    def test_every_reference_is_listed(self):
        self.assertTrue(self.text, "没有全物品总览，先跑 " + CMD)
        meta = const(self.text, "META")
        ri = (meta or {}).get("refs_info")
        self.assertTrue(ri, "总览里没有物品反查（旧版脚本生成的），重跑 " + CMD)
        files, found = self.scan()
        self.assertEqual(sorted(ri["files"]), sorted(files), "反查扫的表和测试扫的不一样，重跑 " + CMD)
        shown = Counter()
        for k, lst in ri["refs"].items():
            for fi, path, n in lst:
                shown[(k, ri["files"][fi], path)] += n
        missing = ["%s（%s）：%s → %s ×%d" % (self.items[k]["name"], k, f, p, n) for (k, f, p), n in found.items() if shown.get((k, f, p), 0) != n]
        self.assertFalse(missing, "这些引用没在总览里列全（表改了没重跑总览，或总览脚本漏了）：\n" + "\n".join(missing[:40]))
        extra = [x for x in shown if x not in found]
        self.assertFalse(extra, "总览列了表里已经没有的引用：%s" % extra[:10])

    def test_every_item_has_details(self):
        rows = const(self.text, "ROWS") or []
        keys = {r[15] for r in rows if len(r) > 15 and r[0] == "item" and r[14]}
        lost = [k for k in self.items if k not in keys]
        self.assertFalse(lost, "这些物品在总览里没有带详情的一行：%s" % lost[:20])

    def test_runtime_facts_fresh(self):
        p = ROOT / item_refs.FACTS
        self.assertTrue(p.is_file(), "没有物品运行时资料表，先跑 " + item_refs.FACTS_RUN)
        stale = [f for f, h in json.loads(p.read_text(encoding="utf-8")).get("inputs", {}).items()
                 if not (ROOT / f).is_file() or hashlib.sha256((ROOT / f).read_bytes()).hexdigest() != h]
        self.assertFalse(stale, "物品运行时资料是旧的（这些文件改过：%s），先跑 %s 再跑 %s" % ("、".join(stale), item_refs.FACTS_RUN, CMD))


if __name__ == "__main__":
    unittest.main()
