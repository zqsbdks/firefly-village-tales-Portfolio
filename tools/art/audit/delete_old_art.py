# -*- coding: utf-8 -*-
"""按 reports/old_art_audit_20261114/删除复查.tsv 删旧图（2026-11-14，主管定）：复查结论为“删”的图连同 .import 用 git rm 删掉，
同目录 catalog.json（standard_v1 游戏读、village_v1 工具读）里指向这些图的条目一起删。先跑 verify_old_art_delete.py。
用法：uv run --offline --no-project python -X utf8 tools/art/audit/delete_old_art.py
"""
import csv
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TSV = ROOT / "reports/old_art_audit_20261114/删除复查.tsv"

rows = list(csv.reader(TSV.open(encoding="utf-8"), delimiter="\t"))[1:]
paths = [r[1] for r in rows if r[2] == "删"]
tracked = set(subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True).stdout.decode("utf-8").split("\0"))
targets = []
for p in paths:
    for f in (p, p + ".import"):
        if f in tracked:
            targets.append(f)
for i in range(0, len(targets), 100):
    subprocess.run(["git", "rm", "-q", "--"] + targets[i:i + 100], cwd=ROOT, check=True)
print("git rm", len(targets), "个文件（图", len(paths), "张）")

gone = {Path(p).name: str(Path(p).parent).replace("\\", "/") for p in paths}
for cat_path in ["assets/clear_farm/standard_v1/catalog.json", "assets/clear_farm/village_v1/catalog.json"]:
    f = ROOT / cat_path
    raw = f.read_text(encoding="utf-8")
    data = json.loads(raw)
    d = str(Path(cat_path).parent).replace("\\", "/")
    table = data["assets"] if "assets" in data else data
    drop = [k for k, v in table.items() if isinstance(v, dict) and gone.get(str(v.get("path", v.get("file", ""))).rsplit("/", 1)[-1]) == d]
    for k in drop:
        del table[k]
    indent = "\t" if "\n\t" in raw[:200] else (1 if "\n \"" in raw[:200] else 2)
    f.write_text(json.dumps(data, ensure_ascii=False, indent=indent, sort_keys="standard_v1" in cat_path) + "\n", encoding="utf-8")
    print(cat_path, "删条目", len(drop))
