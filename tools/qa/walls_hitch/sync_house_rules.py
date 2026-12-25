"""换了房子图以后同步背景规则表（2026-11-17 房子重新设计）：
1. fit_house_cells.gd 按新图重算的挡路格，只写回已经换上新图的房子（art_work/house_redo_20261116/tuned.json 里有的），交给 apply_house_cells.py；
2. 这些房子的 seasons 按 assets/map_world/<季节>/ 里实际有的文件改。
用法（项目根目录，先跑 fit_house_cells.gd -- out=res://.test_runs/house_redo/house_cells.json）：
uv run --offline python -X utf8 tools/qa/walls_hitch/sync_house_rules.py
"""
import json
import os
import re
import subprocess
import sys

tuned = json.load(open("art_work/house_redo_20261116/tuned.json", encoding="utf-8"))
new = {os.path.basename(p)[:-4] for p in tuned if p.startswith("assets/map_world/spring/house_")}
cells = json.load(open(".test_runs/house_redo/house_cells.json", encoding="utf-8"))
mine = {k: v for k, v in cells.items() if k in new}
json.dump(mine, open(".test_runs/house_redo/house_cells_mine.json", "w", encoding="utf-8"), ensure_ascii=False)
subprocess.run([sys.executable, "-X", "utf8", "tools/qa/walls_hitch/apply_house_cells.py", ".test_runs/house_redo/house_cells_mine.json"], check=True)
p = "config/decor_rules.json"
lines = open(p, encoding="utf-8").read().split("\n")
n = 0
for i, line in enumerate(lines):
    s = line.strip()
    if not s.startswith('"house_'):
        continue
    key = s.split('"')[1]
    if key not in new:
        continue
    have = [x for x in ["spring", "summer", "autumn", "winter"] if os.path.exists(f"assets/map_world/{x}/{key}.png")]
    want = '"seasons": [' + ", ".join(f'"{x}"' for x in have) + "]"
    new_line = re.sub(r'"seasons": \[[^\]]*\]', want, line)
    if new_line != line:
        lines[i] = new_line
        n += 1
open(p, "w", encoding="utf-8").write("\n".join(lines))
json.load(open(p, encoding="utf-8"))
print("四季登记改了", n, "种")
