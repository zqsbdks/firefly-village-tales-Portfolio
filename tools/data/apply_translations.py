"""把一批译文写回文本表（config/localization/*.json），只改该语言那一行和状态，别的字节不动。

用法：
    python -X utf8 tools/data/apply_translations.py <批次.json> [--lang ja] [--status draft] [--check]

批次文件：{"<文本键>": "<译文>", ...}。每个键自己找所在的表；键不存在、简中为空、
占位符和简中对不上，都报错不写。--check 只检查不写。

写法：按行改，原表是展开还是一行写的状态都保留（tv.json 等手排的表不被重新排版）；
写完重新解析，核对除这一语言和状态外其他字段一个不变。
"""
from __future__ import annotations

import argparse
import copy
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "config/localization"
NAMED = re.compile(r"\{([A-Za-z_][A-Za-z0-9_:]*)\}")


def _tokens(text: str) -> list[str]:
	return sorted(set(NAMED.findall(text)))


def _edit_entry(lines: list[str], key: str, lang: str, text: str, status: str) -> None:
	head = f'  {json.dumps(key, ensure_ascii=False)}: {{'
	try:
		start = lines.index(head)
	except ValueError:
		raise SystemExit(f"表里找不到这一条的起始行：{key}")
	end = start + 1
	while not re.match(r"^  \}", lines[end]):
		end += 1
	value_line = f'   "{lang}": {json.dumps(text, ensure_ascii=False)},'
	block = range(start + 1, end)
	at = next((i for i in block if lines[i].startswith(f'   "{lang}": ')), None)
	if at is not None:
		lines[at] = value_line
	else:
		after = next((i for i in block if lines[i].startswith('   "en": ')), None)
		if after is None:
			after = next(i for i in block if lines[i].startswith('   "zh": '))
		lines.insert(after + 1, value_line)
		end += 1
	st = next((i for i in range(start + 1, end) if lines[i].startswith('   "status": ')), None)
	if st is None:
		raise SystemExit(f"这一条没有 status：{key}")
	line = lines[st]
	if line.rstrip().rstrip(",").endswith("}"):
		# 一行写的：{"en": "machine", "ja": "missing"}
		comma = "," if line.rstrip().endswith(",") else ""
		obj = json.loads(line.split(": ", 1)[1].rstrip().rstrip(","))
		obj[lang] = status
		lines[st] = '   "status": ' + json.dumps(obj, ensure_ascii=False) + comma
	else:
		close = st + 1
		while not lines[close].startswith("   }"):
			close += 1
		sub = next((i for i in range(st + 1, close) if lines[i].startswith(f'    "{lang}": ')), None)
		if sub is not None:
			comma = "," if lines[sub].rstrip().endswith(",") else ""
			lines[sub] = f'    "{lang}": {json.dumps(status)}' + comma
		else:
			if not lines[close - 1].rstrip().endswith(","):
				lines[close - 1] = lines[close - 1].rstrip() + ","
			lines.insert(close, f'    "{lang}": {json.dumps(status)}')


def main(argv=None) -> int:
	parser = argparse.ArgumentParser(description="把一批译文写回文本表")
	parser.add_argument("batch")
	parser.add_argument("--lang", default="ja")
	parser.add_argument("--status", default="draft")
	parser.add_argument("--check", action="store_true")
	args = parser.parse_args(argv)
	batch: dict = json.loads(Path(args.batch).read_text(encoding="utf-8"))
	index = json.loads((BASE / "index.json").read_text(encoding="utf-8"))
	where: dict[str, str] = {}
	tables: dict[str, dict] = {}
	for name in index["tables"]:
		tables[name] = json.loads((BASE / name).read_text(encoding="utf-8"))
		for key in tables[name]["entries"]:
			where[key] = name
	errors = []
	long_ones = []
	for key, text in batch.items():
		if key not in where:
			errors.append(f"没有这个键：{key}")
			continue
		entry = tables[where[key]]["entries"][key]
		zh = str(entry.get("zh", ""))
		if not zh or not str(text).strip():
			errors.append(f"简中或译文为空：{key}")
			continue
		if _tokens(zh) != _tokens(text):
			errors.append(f"占位符对不上：{key} 简中 {_tokens(zh)}，译文 {_tokens(text)}")
		if text.count("\n") != zh.count("\n"):
			errors.append(f"换行数和简中不一样：{key}")
		if len(text) > max(len(zh) * 1.5, len(zh) + 4):
			long_ones.append(f"{key}：简中 {len(zh)} 字，译文 {len(text)} 字")
	for e in errors:
		print("错误：", e)
	for l in long_ones:
		print("偏长：", l)
	if errors:
		return 1
	by_table: dict[str, dict] = {}
	for key, text in batch.items():
		by_table.setdefault(where[key], {})[key] = text
	for name, items in by_table.items():
		path = BASE / name
		raw = path.read_text(encoding="utf-8")
		lines = raw.split("\n")
		for key, text in items.items():
			_edit_entry(lines, key, args.lang, text, args.status)
		new = "\n".join(lines)
		want = copy.deepcopy(tables[name])
		for key, text in items.items():
			want["entries"][key][args.lang] = text
			want["entries"][key].setdefault("status", {})[args.lang] = args.status
		got = json.loads(new)
		if got != want:
			raise SystemExit(f"{name} 写完核对不上，没有写入")
		if not args.check:
			path.write_text(new, encoding="utf-8", newline="\n")
		print(f"{name}：{'可写' if args.check else '写了'} {len(items)} 条")
	return 0


if __name__ == "__main__":
	sys.exit(main())
