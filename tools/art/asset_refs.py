# -*- coding: utf-8 -*-
"""素材引用普查（2026-11-20，建素材现行版本表用）。
把代码、配置、场景、数据、测试、工具里出现的字符串收集起来，对 assets/ 下每个素材文件判断：
  直接：完整路径、去掉 res:// 的路径或文件名（含/不含扩展名）在语料里出现；
  目录：没有直接引用，但它所在的某一级目录（assets/ 下第二级起）在语料里出现（可能是拼路径动态加载）；
  无：都没有。
输出 .test_runs/asset_refs/summary.tsv（每个叶子目录一行：文件数、直接、目录、无、命中的最深目录）。
用法：uv run --offline python -X utf8 tools/art/asset_refs.py
"""
import re
import subprocess
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CODE_DIRS = ("core", "runtime", "ui", "config", "data", "tests", "tools", "examples", "assets")
CODE_EXT = {".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".py", ".gdshader", ".csv", ".txt", ".sh", ".ps1", ".js", ".md"}
ASSET_EXT = {".png", ".jpg", ".jpeg", ".webp", ".svg", ".ogg", ".wav", ".mp3", ".ttf", ".otf", ".tres", ".tscn", ".json", ".gdshader"}


def tracked():
	out = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True).stdout.decode("utf-8")
	return [p for p in out.split("\0") if p]


def main():
	files = tracked()
	corpus_parts = []
	for p in files:
		pp = Path(p)
		if pp.suffix.lower() not in CODE_EXT or pp.parts[0] not in CODE_DIRS and len(pp.parts) > 1:
			continue
		if pp.suffix == ".md" and pp.parts[0] != "tools":
			continue
		if p.endswith(".import"):
			continue
		try:
			corpus_parts.append((ROOT / p).read_text(encoding="utf-8", errors="ignore"))
		except OSError:
			pass
	corpus = "\n".join(corpus_parts)
	tokens = set(re.findall(r"[A-Za-z0-9_\-./一-鿿]+", corpus))
	stems = set()
	for t in tokens:
		b = t.rsplit("/", 1)[-1]
		stems.add(b)
		if "." in b:
			stems.add(b.rsplit(".", 1)[0])
	assets = [p for p in files if p.startswith("assets/") and Path(p).suffix.lower() in ASSET_EXT]
	dir_hit = {}

	def dir_ref(d):
		if d not in dir_hit:
			dir_hit[d] = d in corpus
		return dir_hit[d]

	rows = defaultdict(lambda: [0, 0, 0, 0, ""])
	none_list = []
	for p in assets:
		pp = Path(p)
		leaf = str(pp.parent).replace("\\", "/")
		r = rows[leaf]
		r[0] += 1
		# 素材自身（.tres/.tscn/.json）不算引用自己：语料里的同名出现若只来自它自己，误差可接受
		if p in corpus or pp.name in stems or pp.stem in stems:
			r[1] += 1
			continue
		parts = pp.parent.parts
		hit = ""
		for i in range(len(parts), 1, -1):
			d = "/".join(parts[:i])
			if dir_ref(d + "/") or dir_ref(d + '"') or dir_ref(d + "'"):
				hit = d
				break
		if hit:
			r[2] += 1
			r[4] = r[4] if len(r[4]) >= len(hit) else hit
		else:
			r[3] += 1
			none_list.append(p)
	out = ROOT / ".test_runs/asset_refs"
	out.mkdir(parents=True, exist_ok=True)
	with open(out / "summary.tsv", "w", encoding="utf-8") as f:
		f.write("目录\t文件数\t直接\t目录级\t无\t命中目录\n")
		for k in sorted(rows):
			v = rows[k]
			f.write(f"{k}\t{v[0]}\t{v[1]}\t{v[2]}\t{v[3]}\t{v[4]}\n")
	(out / "none.txt").write_text("\n".join(none_list), encoding="utf-8")
	print("素材", len(assets), "叶子目录", len(rows), "无引用", len(none_list))


if __name__ == "__main__":
	main()
