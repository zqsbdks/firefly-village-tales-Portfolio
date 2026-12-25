"""把 fit_house_cells.gd 算出的房子挡路格写回 config/decor_rules.json（2026-11-15 空气墙）。
每种房子一行：block 改成 {"rule": "cells", "list": [...]}，cells 改成这些格的外框，note 补一句。只改这几行，别的行原样不动。
用法：uv run python tools/qa/walls_hitch/apply_house_cells.py .test_runs/house_cells.json [跳过的种类 ...]
"""
import json
import sys

src = json.load(open(sys.argv[1], encoding='utf8'))
skip = set(sys.argv[2:])
path = 'config/decor_rules.json'
lines = open(path, encoding='utf8').read().split('\n')
done = 0
for i, line in enumerate(lines):
    s = line.strip()
    if not s.startswith('"'):
        continue
    key = s.split('"')[1]
    if key not in src or key in skip:
        continue
    head, body = s.split(': ', 1)
    comma = body.endswith(',')
    obj = json.loads(body.rstrip(','))
    cells = src[key]
    xs = [c[0] for c in cells]
    ys = [c[1] for c in cells]
    obj['block'] = {'rule': 'cells', 'list': cells}
    obj['cells'] = [min(xs), min(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1]
    extra = '；图上透明的格（屋后、二楼两侧这些画面上是草地的）不挡（2026-11-15 空气墙，tools/qa/walls_hitch/fit_house_cells.gd 算的）'
    if extra not in obj.get('note', ''):
        obj['note'] = obj.get('note', '') + extra
    lines[i] = line[:len(line) - len(line.lstrip())] + head + ': ' + json.dumps(obj, ensure_ascii=False) + (',' if comma else '')
    done += 1
open(path, 'w', encoding='utf8', newline='\n').write('\n'.join(lines))
print('改了', done, '种')
