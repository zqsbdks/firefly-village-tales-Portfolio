# 家具、装饰地图版的同倍率检查板：每格 64 源像素的地板网格上，按锚点（脚底/挂点）排开，左边放现有主角首帧和现有室内椅子、床作比例参照。
# 用法：python -X utf8 tools/art/style_variety/qa_board.py furniture|decor（需要 PIL）
import json, os, sys
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
kind = sys.argv[1]
idx = json.load(open(os.path.join(ROOT, 'assets/items/style_variety/index_%s.json' % kind), encoding='utf-8'))
out_dir = os.path.join(ROOT, 'reports', 'formal_furniture_20261109' if kind == 'furniture' else 'style_variety_decor_20261109')
os.makedirs(out_dir, exist_ok=True)
player = Image.open(os.path.join(ROOT, 'assets/map_format/player/player_walk.png')).convert('RGBA').crop((0, 0, 96, 120))
refs = [player] + [Image.open(os.path.join(ROOT, 'assets/map_interior', n)).convert('RGBA') for n in ('f_dchair.png', 'f_bed.png', 'f_dtable.png')]
maps = [f for f in idx['files'] if f['use'] == 'map']
groups = {}
for f in maps:
    groups.setdefault(f['set_id'], []).append(f)
for gid, fs in groups.items():
    rows = {}
    for f in fs:
        rows.setdefault(f['direction'], []).append(f)
    order = [d for d in ('down', 'up', 'left', 'right') if d in rows]
    row_h = max(256, max(Image.open(os.path.join(ROOT, 'assets/items', f['file'])).height for f in fs) + 64)
    width = 64 * 4 + sum(96 + 32 for _ in refs) + max(sum(Image.open(os.path.join(ROOT, 'assets/items', f['file'])).width + 48 for f in rows[d]) for d in order)
    width = (width // 64 + 1) * 64
    W = Image.new('RGBA', (width, row_h * len(order)), (214, 190, 150, 255))
    d = ImageDraw.Draw(W)
    for x in range(0, width, 64):
        d.line([(x, 0), (x, W.height)], fill=(190, 166, 128, 255))
    for y in range(0, W.height, 64):
        d.line([(0, y), (width, y)], fill=(190, 166, 128, 255))
    for r, dname in enumerate(order):
        base = row_h * (r + 1) - 32
        x = 32
        for im in refs:
            W.alpha_composite(im, (x, base - im.height))
            x += im.width + 32
        x += 64
        for f in rows[dname]:
            im = Image.open(os.path.join(ROOT, 'assets/items', f['file'])).convert('RGBA')
            ax, ay = f['anchor_px']
            top = base - int(ay) if f['anchor_mode'] != 'mount' else base - im.height - 40
            W.alpha_composite(im, (x, max(0, top)))
            d.text((x, base + 6), f['id'] + ' ' + dname, fill=(60, 30, 10, 255))
            x += im.width + 48
    p = os.path.join(out_dir, 'qa_%s.png' % gid)
    W.save(p)
    print(p, W.size)
