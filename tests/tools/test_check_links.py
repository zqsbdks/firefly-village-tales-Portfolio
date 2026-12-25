import tempfile
import unittest
from pathlib import Path

from tools.docs import check_links


class CheckLinksTests(unittest.TestCase):
	def test_scan_and_fix_history_links_without_touching_history(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			root = Path(tmp)
			(root / "docs" / "history").mkdir(parents=True)
			(root / "docs" / "gameplay").mkdir(parents=True)
			(root / "docs" / "history" / "旧计划.md").write_text(
				"[坏](不存在.md)\n", encoding="utf-8"
			)
			(root / "docs" / "gameplay" / "指南.md").write_text(
				"见 [旧计划](旧计划.md#L1) 与 [缺报告](../reports/missing.md)\n",
				encoding="utf-8",
			)
			(root / "README.md").write_text(
				"[指南](docs/gameplay/指南.md)\n", encoding="utf-8"
			)

			total, broken = check_links.scan_links(root)
			self.assertEqual(total, 4)
			active = [b for b in broken if not b.in_history]
			self.assertEqual(len(active), 2)

			applied = check_links.fix_history_links(root, broken)
			self.assertEqual(len(applied), 1)

			guide_text = (root / "docs" / "gameplay" / "指南.md").read_text(encoding="utf-8")
			self.assertIn("(../history/旧计划.md#L1)", guide_text)
			self.assertIn("(../reports/missing.md)", guide_text)
			# history 内部文件不得被修改
			hist_text = (root / "docs" / "history" / "旧计划.md").read_text(encoding="utf-8")
			self.assertEqual(hist_text, "[坏](不存在.md)\n")

	def test_generic_names_do_not_false_match_history(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			root = Path(tmp)
			(root / "docs" / "history" / "sub").mkdir(parents=True)
			(root / "docs" / "history" / "sub" / "README.md").write_text("x", encoding="utf-8")
			(root / "docs" / "PROGRESS.md").write_text(
				"[报告](../reports/other/README.md)\n", encoding="utf-8"
			)
			_, broken = check_links.scan_links(root)
			self.assertEqual(len(broken), 1)
			self.assertIsNone(broken[0].history_match)


if __name__ == "__main__":
	unittest.main()
