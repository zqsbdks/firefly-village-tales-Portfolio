# -*- coding: utf-8 -*-
"""全物品总览一直是最新的（2026-11-15 规则表统一，用户：“以后我只需要看这个总览表”）。

总览网页里记着生成时规则表内容的数据指纹（表目录 config/rules_index.json 里带 overview 的表合起来的哈希，
算法在 tools/qa/world_catalog/rules_pages.py）。这里重算一遍：对不上就是表改了、总览没重跑。
"""
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/qa/world_catalog"))
import rules_pages  # noqa: E402

OVERVIEW = ROOT / "reports/全物品总览/全物品总览.html"
CMD = "uv run --offline --with pillow python tools/qa/world_catalog/build_overview.py"


class RulesOverview(unittest.TestCase):
    def test_overview_matches_tables(self):
        self.assertTrue(OVERVIEW.is_file(), "没有全物品总览，先跑 " + CMD)
        text = OVERVIEW.read_text(encoding="utf-8")
        m = re.search(r'"data_fingerprint":"([0-9a-f]{64})"', text)
        self.assertIsNotNone(m, "总览里没有数据指纹（旧版脚本生成的），重跑 " + CMD)
        now = rules_pages.data_fingerprint()
        self.assertEqual(m.group(1), now, "规则表改了但全物品总览没重跑：先跑 Godot 的 tools/qa/catch_audit/run_catch_audit.gd（鱼虫、地图改过时），再跑 " + CMD)

    def test_every_rules_table_has_overview_page(self):
        for t in rules_pages.index()["tables"]:
            if t["kind"] == "rules":
                self.assertTrue(t.get("overview"), "%s 要写对应总览哪一页" % t["id"])
                self.assertTrue((ROOT / t["file"]).exists(), t["file"])


if __name__ == "__main__":
    unittest.main()
