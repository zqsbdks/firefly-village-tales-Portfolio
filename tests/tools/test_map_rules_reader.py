#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""背景和地面规则的 Python 读表入口（tools/qa/world_catalog/map_rules.py，2026-11-15）：和游戏的 runtime/map_rules.gd 读同一张表、
同样的查法（节点名类别 + 图，换季的图换回春天那张），地面那几张表按规则表 ground 一节写的位置去读。全物品总览只通过它拿这些规则。"""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
_SPEC = importlib.util.spec_from_file_location("map_rules", ROOT / "tools/qa/world_catalog/map_rules.py")
map_rules = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(map_rules)


class MapRulesReaderTest(unittest.TestCase):
    def setUp(self):
        self.rules = map_rules.MapRules(ROOT)

    def test_ground_rules_come_from_where_the_table_points(self):
        self.assertEqual(self.rules.ground_source, "tools/art/map_format/map_defs.gd")
        ground = {g["id"]: g for g in self.rules.ground_kinds()}
        self.assertTrue(ground["grass"]["walk"])
        self.assertFalse(ground["river"]["walk"])
        self.assertTrue(ground["soil"]["till"])
        self.assertEqual(ground["pond"]["water"], "池塘")
        self.assertEqual([f["id"] for f in self.rules.floor_kinds()][:1], ["floor_stone"])
        self.assertEqual([t["id"] for t in self.rules.tilled_kinds()], ["tilled", "tilled_wet"])
        with self.assertRaises(KeyError):
            self.rules.ground_table("WALLPAPERS")  # 表里只指了地面、地砖、耕地

    def test_lookup_matches_the_game(self):
        self.assertEqual(self.rules.kind_for("res://assets/map_farm/spring/shipping_bin.png", "美术_设施_666"), "shipping_bin")
        # 换季的图换回春天那张；同一张图几种用法按节点名里的类别分
        tree = "res://assets/map_village_c/autumn/img_287x320_8a5e7bb1.png"
        self.assertEqual(self.rules.kind_for(tree, "美术_装饰树_3"), "img_287x320_8a5e7bb1@装饰树")
        self.assertEqual(self.rules.kind_for(tree, "美术_林子_120"), "img_287x320_8a5e7bb1@林子")
        self.assertEqual(self.rules.node_category("美术_石垣_4_16"), "石垣")
        self.assertEqual(self.rules.node_category("美术_sv_f01_02_left_7"), "sv_f01_02_left")
        self.assertEqual(self.rules.kind_for("res://assets/no_such.png"), "")

    def test_every_kind_is_complete(self):
        kinds = self.rules.kinds()
        self.assertGreater(len(kinds), 500)
        for kid, k in kinds.items():
            self.assertTrue(k.get("name") and k.get("node"), kid)
            self.assertIn(k.get("layer"), ("摆设", "贴地"), kid)
            self.assertIn(k.get("block", {}).get("rule"), map_rules.RULE_TEXT, kid)
            self.assertTrue((ROOT / k["art"].replace("res://", "", 1)).is_file(), kid)
            for it in k.get("interact", []):
                self.assertTrue((ROOT / it["code"].replace("res://", "", 1)).is_file(), kid)
                self.assertTrue(it.get("what") and it.get("entry"), kid)

    def test_shipping_bin_and_mailbox_are_interactive(self):
        self.assertIn("出货", self.rules.interact_text("shipping_bin"))
        self.assertIn("near_mailbox", self.rules.interact_text("mailbox_h116"))
        self.assertTrue(self.rules.blocks("shipping_bin"))
        self.assertIn("3×2", self.rules.block_text("shrub_round_h142"))
        self.assertTrue(self.rules.block_text("window_shoji").startswith("不挡路"))
        self.assertEqual(len(self.rules.exceptions("farm")), 1)


if __name__ == "__main__":
    unittest.main()
