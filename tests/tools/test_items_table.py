# -*- coding: utf-8 -*-
"""物品表 config/items_v2.json 自查（2026-11-15 规则表统一：物品表是唯一的一份，直接改表生效）。

原来由 tools/data/build_items_v2.py 从 items_v2_*.py 生成，生成脚本里的校验搬到这里：
同名、配方机器合成商店建筑工具升级里写的物品编号查不到、图不在、树苗少图标。
"""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TABLE = ROOT / "config/items_v2.json"
ART_FIELDS = ("icon", "map", "codex", "on_tree", "texture", "rig")
# 换装系统暂不做（用户 2026-11-09）：衣服、帽子、鞋不进物品表。
CLOTHING = {"top", "bottom", "outfit", "hat", "shoes"}


def load():
    return json.loads(TABLE.read_text(encoding="utf-8"))


class ItemsTable(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.doc = load()
        cls.items = cls.doc["items"]

    def ref_ok(self, key):
        return key in self.items or (isinstance(key, str) and key.startswith("@"))

    def test_rows_complete(self):
        rids = {}
        for key, e in self.items.items():
            for field in ("name", "cls", "price", "rid"):
                self.assertIn(field, e, "%s 少 %s" % (key, field))
            self.assertIsInstance(e["price"], int, key)
            self.assertGreaterEqual(e["price"], 0, key)
            self.assertNotIn(e["cls"], CLOTHING, key)
            self.assertNotIn(e["rid"], rids, "运行编号重复：%s 和 %s" % (key, rids.get(e["rid"])))
            rids[e["rid"]] = key

    def test_no_duplicate_names(self):
        seen = {}
        for key, e in self.items.items():
            self.assertNotIn(e["name"], seen, "同名：%s %s 和 %s" % (e["name"], key, seen.get(e["name"])))
            seen[e["name"]] = key

    def test_art_exists(self):
        missing = []
        for key, e in self.items.items():
            for field in ART_FIELDS:
                if field in e and not (ROOT / e[field]).is_file():
                    missing.append("%s.%s %s" % (key, field, e[field]))
            for field, path in e.get("art", {}).items() if isinstance(e.get("art"), dict) else []:
                if isinstance(path, str) and path.endswith(".png") and not (ROOT / path).is_file():
                    missing.append("%s.art.%s %s" % (key, field, path))
        for section in ("livestock", "pets", "buildings"):
            for key, e in self.doc[section].items():
                for field, path in e.get("art", {}).items():
                    if isinstance(path, str) and not (ROOT / path).is_file():
                        missing.append("%s.%s.art.%s %s" % (section, key, field, path))
        self.assertEqual(missing, [])

    def test_grows_and_icon_from(self):
        for key, e in self.items.items():
            for field in ("grows", "icon_from"):
                if field in e:
                    self.assertIn(e[field], self.items, "%s.%s" % (key, field))

    def test_sections_reference_items(self):
        bad = []
        for key, r in self.doc["recipes"].items():
            bad += [("recipes", key, i) for i in [key, *r["in"]] if not self.ref_ok(i)]
        for key, r in self.doc["craft"].items():
            bad += [("craft", key, i) for i in [key, *r["in"]] if not self.ref_ok(i)]
        for key, rows in self.doc["machines"].items():
            bad += [("machines", key, key)] if key not in self.items else []
            for m in rows:
                bad += [("machines", key, i) for i in [*m["in"], m["out"]] if not self.ref_ok(i)]
        for key, shop in self.doc["shops"].items():
            bad += [("shops", key, i) for i in shop["offers"] if not self.ref_ok(i)]
        for key, b in self.doc["buildings"].items():
            bad += [("buildings", key, i) for i in b["in"] if not self.ref_ok(i)]
            for up in b.get("upgrades", []):
                bad += [("buildings", key, i) for i in up.get("in", {}) if not self.ref_ok(i)]
        for key, a in self.doc["livestock"].items():
            if a.get("product"):
                bad += [("livestock", key, a["product"])] if not self.ref_ok(a["product"]) else []
        for key, t in self.doc["tool_upgrades"].items():
            bad += [("tool_upgrades", key, t["material"])] if not self.ref_ok(t["material"]) else []
        self.assertEqual(bad, [])

    def test_saplings_have_icons(self):
        saplings = [e for e in self.items.values() if e["cls"] == "sapling"]
        self.assertEqual(len(saplings), 20)
        for e in saplings:
            self.assertTrue(e.get("icon"), e["name"])

    def test_crops_and_trees_well_formed(self):
        for key, e in self.items.items():
            crop = e.get("crop")
            if crop:
                self.assertEqual(sum(crop["stage_days"]), crop["days"], key)
                self.assertTrue(crop["seasons"], key)
                self.assertIn(key + "_seed", self.items, key)
            if e.get("tree"):
                self.assertIn(key + "_sapling", self.items, key)


if __name__ == "__main__":
    unittest.main()
