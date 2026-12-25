"""空气墙改前改后对比截图（2026-11-15）：把整图截图（capture_overview.gd 带 blocked，挡路格涂红）裁出同一块，左改前右改后，
改前的空气墙格（run_air_walls.gd 的结果）描紫框。
用法：uv run --with pillow python tools/qa/walls_hitch/compare_shots.py <图> <x0> <y0> <x1> <y1> <改前PNG> <改后PNG> <改前空气墙JSON目录> <输出>
坐标是格（16 像素一格）。
"""
import json
import sys
from PIL import Image, ImageDraw

m, x0, y0, x1, y1 = sys.argv[1], *map(int, sys.argv[2:6])
before, after, jd, out = sys.argv[6:10]
cells = json.load(open(f'{jd}/{m}.json', encoding='utf8'))['cells']
box = (x0 * 16, y0 * 16, x1 * 16, y1 * 16)
a = Image.open(before).convert('RGB')
d = ImageDraw.Draw(a)
for e in cells:
    if e.get('evident') or not e.get('reach', True) or e['cover'] >= 0.1:
        continue
    x, y = e['x'] * 16, e['y'] * 16
    d.rectangle([x + 1, y + 1, x + 14, y + 14], outline=(255, 0, 255), width=2)
a = a.crop(box)
b = Image.open(after).convert('RGB').crop(box)
k = 2 if a.width < 700 else 1
a = a.resize((a.width * k, a.height * k), Image.NEAREST)
b = b.resize((b.width * k, b.height * k), Image.NEAREST)
c = Image.new('RGB', (a.width * 2 + 12, a.height), (255, 255, 255))
c.paste(a, (0, 0))
c.paste(b, (a.width + 12, 0))
c.save(out, quality=88)
print(out, c.size)
