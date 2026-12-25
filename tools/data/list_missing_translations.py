"""列出文本表里缺某种译文的条目（按表分组），可导出 JSON 给翻译批次用。

用法：
    python -X utf8 tools/data/list_missing_translations.py            # 默认 ja，按表统计
    python -X utf8 tools/data/list_missing_translations.py --lang en
    python -X utf8 tools/data/list_missing_translations.py --dump out.json   # 导出 {表: {键: {zh, context, source}}}

判定和 check_localization.py 一致：zh 有原文、该语言译文为空即算缺译。
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def missing(lang: str) -> dict[str, dict[str, dict]]:
	base = ROOT / "config/localization"
	index = json.loads((base / "index.json").read_text(encoding="utf-8"))
	out: dict[str, dict[str, dict]] = {}
	for name in index.get("tables", []):
		table = json.loads((base / name).read_text(encoding="utf-8"))
		for key, entry in table.get("entries", {}).items():
			if not str(entry.get("zh", "")) or str(entry.get(lang, "")):
				continue
			out.setdefault(name, {})[key] = {
				"zh": entry.get("zh", ""),
				"context": entry.get("context", ""),
				"source": entry.get("source", ""),
				"placeholders": entry.get("placeholders", []),
			}
	return out


def main() -> int:
	parser = argparse.ArgumentParser()
	parser.add_argument("--lang", default="ja")
	parser.add_argument("--dump", help="把缺译条目导出成 JSON")
	args = parser.parse_args()
	found = missing(args.lang)
	total = 0
	for name, items in found.items():
		print(f"{name}\t{len(items)}")
		total += len(items)
	print(f"合计\t{total}")
	if args.dump:
		Path(args.dump).write_text(json.dumps(found, ensure_ascii=False, indent=1), encoding="utf-8")
	return 0


if __name__ == "__main__":
	sys.exit(main())
