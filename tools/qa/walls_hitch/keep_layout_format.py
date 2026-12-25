"""narrow_door_aprons.gd 用 Godot 写回布局 JSON 时会整份重新排版；这一步按 git 里的原文件只替换变了的 rows 行，保持原格式。
用法（项目根目录，先跑完 narrow_door_aprons.gd；合并时用 LAYOUT_REF=main 按 main 的版本保持格式）：python -X utf8 tools/qa/walls_hitch/keep_layout_format.py 地图1 地图2 ...
"""
import json
import os
import subprocess
import sys

for mid in sys.argv[1:]:
    p = f"tools/art/map_grid/layouts/{mid}.json"
    if not __import__("os").path.exists(p):
        print(mid, "没有布局，跳过")
        continue
    new = json.load(open(p, encoding="utf-8"))["rows"]
    txt = subprocess.run(["git", "show", f"{os.environ.get('LAYOUT_REF', 'HEAD')}:{p}"], capture_output=True, text=True, encoding="utf-8", check=True).stdout
    old = json.loads(txt)["rows"]
    start = txt.index('"rows"')
    n = 0
    for o, nw in zip(old, new):
        i = txt.index('"' + o + '"', start)
        if o != nw:
            txt = txt[:i] + '"' + nw + '"' + txt[i + len(o) + 2:]
            n += 1
        start = i + len(nw) + 2
    open(p, "w", encoding="utf-8").write(txt)
    print(mid, "改了", n, "行")
