#!/usr/bin/env python3
"""扫描文档中的相对链接，检测坏链接并可自动修复指向 docs/history/ 的搬迁链接。"""

from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import unquote

LINK_RE = re.compile(r"(!?\[[^\]]*\])\(([^)\s]+(?:\s+\"[^\"]*\")?)\)")
FENCE_RE = re.compile(r"^\s*(`{3,}|~{3,})")


@dataclass
class BrokenLink:
	source: Path
	line: int
	raw_target: str
	target_path: str
	anchor: str
	in_history: bool
	history_match: Path | None
	candidates: list[Path]


def find_repo_root() -> Path:
	return Path(__file__).resolve().parents[2]


def iter_scan_files(root: Path, include_history: bool = True) -> list[Path]:
	files: list[Path] = []
	docs_dir = root / "docs"
	if docs_dir.is_dir():
		for path in sorted(docs_dir.rglob("*.md")):
			if not include_history and is_in_history(root, path):
				continue
			files.append(path)
	for extra in ("README.md", "tests/README.md", "tools/README.md"):
		candidate = root / extra
		if candidate.is_file():
			files.append(candidate)
	return files


def is_in_history(root: Path, path: Path) -> bool:
	try:
		rel = path.resolve().relative_to((root / "docs" / "history").resolve())
		return bool(rel)
	except ValueError:
		return False


def build_history_index(root: Path) -> tuple[dict[str, list[Path]], dict[str, Path]]:
	history_dir = root / "docs" / "history"
	by_name: dict[str, list[Path]] = {}
	by_rel: dict[str, Path] = {}
	if not history_dir.is_dir():
		return by_name, by_rel
	for item in sorted(history_dir.rglob("*")):
		if not item.is_file():
			continue
		by_name.setdefault(item.name, []).append(item)
		rel_posix = item.relative_to(history_dir).as_posix()
		by_rel[rel_posix] = item
	return by_name, by_rel


def is_external_or_anchor(target: str) -> bool:
	lower = target.lower()
	return (
		not target
		or target.startswith("#")
		or lower.startswith("http://")
		or lower.startswith("https://")
		or lower.startswith("mailto:")
		or lower.startswith("res://")
		or lower.startswith("file://")
		or lower.startswith("data:")
		or lower.startswith("conversation://")
	)


def strip_inline_code(line: str) -> str:
	return re.sub(r"`[^`]*`", lambda m: " " * len(m.group(0)), line)


def split_target(raw_inside: str) -> tuple[str, str, str]:
	"""返回 (原始路径部分, 去掉锚点后的路径, 锚点含#)。"""
	raw = raw_inside.strip()
	if raw.startswith("<") and ">" in raw:
		end = raw.index(">")
		path_part = raw[1:end]
		suffix = raw[end + 1 :]
	else:
		parts = raw.split(None, 1)
		path_part = parts[0]
		suffix = (" " + parts[1]) if len(parts) > 1 else ""
	if "#" in path_part:
		base, frag = path_part.split("#", 1)
		anchor = "#" + frag
	else:
		base, anchor = path_part, ""
	return path_part + suffix, unquote(base), anchor


GENERIC_NAMES = {"readme.md", "index.md", "result.md", "报告.md"}


def resolve_history_match(
	target_path: str,
	by_name: dict[str, list[Path]],
	by_rel: dict[str, Path],
) -> tuple[Path | None, list[Path]]:
	norm = target_path.replace("\\", "/").rstrip("/")
	if not norm:
		return None, []
	# 优先匹配多段相对后缀，例如 candidates/illustrated_village_c_tilemap/README.md
	parts = [p for p in norm.split("/") if p not in ("", ".", "..")]
	for i in range(len(parts)):
		sub = "/".join(parts[i:])
		if sub in by_rel:
			return by_rel[sub], [by_rel[sub]]
	name = parts[-1] if parts else ""
	if not name or name.lower() in GENERIC_NAMES:
		return None, []
	cands = by_name.get(name, [])
	if len(cands) == 1:
		return cands[0], cands
	return None, cands


def scan_links(root: Path, include_history: bool = True) -> tuple[int, list[BrokenLink]]:
	by_name, by_rel = build_history_index(root)
	files = iter_scan_files(root, include_history=include_history)
	broken: list[BrokenLink] = []
	total_links = 0

	for md_file in files:
		text = md_file.read_text(encoding="utf-8")
		in_fence = False
		fence_char = ""
		in_hist = is_in_history(root, md_file)
		for idx, raw_line in enumerate(text.splitlines(), start=1):
			fence_m = FENCE_RE.match(raw_line)
			if fence_m:
				marker = fence_m.group(1)
				if not in_fence:
					in_fence = True
					fence_char = marker[0]
				elif marker[0] == fence_char:
					in_fence = False
					fence_char = ""
				continue
			if in_fence:
				continue
			line = strip_inline_code(raw_line)
			for m in LINK_RE.finditer(line):
				inside = m.group(2)
				raw_target, base_path, anchor = split_target(inside)
				if is_external_or_anchor(raw_target) or not base_path:
					continue
				# 忽略明显不是路径的占位写法，如 [a](b) 或带空格/尖括号模板
				if "<" in base_path or ">" in base_path:
					continue
				total_links += 1
				resolved = (md_file.parent / base_path).resolve()
				if resolved.exists():
					continue
				match, cands = resolve_history_match(base_path, by_name, by_rel)
				broken.append(
					BrokenLink(
						source=md_file,
						line=idx,
						raw_target=raw_target,
						target_path=base_path,
						anchor=anchor,
						in_history=in_hist,
						history_match=match,
						candidates=cands,
					)
				)
	return total_links, broken


def compute_rel_link(source_file: Path, target_file: Path, anchor: str) -> str:
	rel = os.path.relpath(target_file, start=source_file.parent)
	return Path(rel).as_posix() + anchor


def fix_history_links(root: Path, broken: list[BrokenLink]) -> list[tuple[Path, int, str, str]]:
	by_file: dict[Path, list[BrokenLink]] = {}
	for item in broken:
		if item.in_history or item.history_match is None:
			continue
		by_file.setdefault(item.source, []).append(item)

	applied: list[tuple[Path, int, str, str]] = []
	for md_file, items in sorted(by_file.items()):
		lines = md_file.read_text(encoding="utf-8").splitlines(keepends=True)
		items_by_line: dict[int, list[BrokenLink]] = {}
		for it in items:
			items_by_line.setdefault(it.line, []).append(it)
		for line_no, line_items in items_by_line.items():
			line_text = lines[line_no - 1]
			for it in line_items:
				new_target = compute_rel_link(md_file, it.history_match, it.anchor)
				old_token = f"({it.target_path}{it.anchor})"
				new_token = f"({new_target})"
				if old_token in line_text:
					line_text = line_text.replace(old_token, new_token, 1)
					applied.append((md_file, line_no, it.target_path + it.anchor, new_target))
			lines[line_no - 1] = line_text
		md_file.write_text("".join(lines), encoding="utf-8")
	return applied


def main() -> int:
	parser = argparse.ArgumentParser(description="检查 docs/ 与主要 README 的相对链接。")
	parser.add_argument(
		"--fix-history",
		action="store_true",
		help="自动把非 history 文档中指向已移入 docs/history/ 的坏链接改为新路径。",
	)
	parser.add_argument(
		"--exclude-history",
		action="store_true",
		help="跳过扫描 docs/history/ 内部文档。",
	)
	args = parser.parse_args()

	root = find_repo_root()
	total, broken = scan_links(root, include_history=not args.exclude_history)

	if args.fix_history:
		applied = fix_history_links(root, broken)
		print(f"已修复 {len(applied)} 处指向 docs/history/ 的链接：")
		for src, ln, old_t, new_t in applied:
			rel_src = src.relative_to(root).as_posix()
			print(f"  {rel_src}:{ln}  {old_t} -> {new_t}")
		total, broken = scan_links(root, include_history=not args.exclude_history)

	active_broken = [b for b in broken if not b.in_history]
	history_broken = [b for b in broken if b.in_history]

	print(f"共扫描相对链接 {total} 处；非 history 坏链接 {len(active_broken)} 处，history 内坏链接 {len(history_broken)} 处。")
	if active_broken:
		print("\n[非 history 文档坏链接]")
		for b in active_broken:
			rel_src = b.source.relative_to(root).as_posix()
			hint = ""
			if b.history_match is not None:
				hint = f"  -> 可指向 {compute_rel_link(b.source, b.history_match, b.anchor)}"
			elif b.candidates:
				cand_str = ", ".join(c.relative_to(root).as_posix() for c in b.candidates)
				hint = f"  -> 候选: {cand_str}"
			print(f"  {rel_src}:{b.line}  ({b.raw_target}){hint}")

	if history_broken:
		print("\n[history 内部坏链接（按约定不修改）]")
		for b in history_broken:
			rel_src = b.source.relative_to(root).as_posix()
			print(f"  {rel_src}:{b.line}  ({b.raw_target})")

	return 1 if active_broken else 0


if __name__ == "__main__":
	sys.exit(main())
