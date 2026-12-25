"""审查第4、9项：索引增量合并与树苗图标生成回归。"""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


def module_at(name, relative):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class ItemReportFixes(unittest.TestCase):
    def test_filtered_rebuild_and_file_patch_preserve_other_records(self):
        merger = module_at("item_index_merge", "tools/art/items_20261108/merge_index.py")
        (ROOT / ".test_runs").mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT / ".test_runs") as temp:
            root = Path(temp)
            parts = root / ".test_runs/items_index"
            partial = root / ".test_runs/items_index_test"
            parts.mkdir(parents=True)
            partial.mkdir()
            (root / "assets/items").mkdir(parents=True)
            original = [{"file": "tool/a.png", "kind": "tool", "width": 32}, {"file": "tool/b.png", "kind": "tool", "width": 32}]
            (parts / "part_0.json").write_text(json.dumps(original), encoding="utf-8")
            self.assertEqual(merger.merge(root), original)
            patch = partial / "part_0.json"
            patch.write_text(json.dumps([dict(original[0], width=64)]), encoding="utf-8")
            self.assertEqual(merger.merge(root), original)
            merged = merger.merge(root, [patch])
            self.assertEqual(merged[0]["width"], 64)
            self.assertEqual(merged[1], original[1])
            self.assertEqual(len(merged), 2)

    # 原来的“生成工具登记 20 棵树苗”一条（2026-11-15 生成工具删了，物品表直接改）搬进 tests/tools/test_items_table.py。


if __name__ == "__main__":
    unittest.main()
