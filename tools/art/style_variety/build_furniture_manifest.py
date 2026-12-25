# 按 specs.json 和已存在的原图写家具处理清单（process_furniture.gd 用）。
# 四方向件（2×2 排）按四个象限切：左上朝下、右上朝上、左下朝左、右下朝右。
# 用法：python -X utf8 tools/art/style_variety/build_furniture_manifest.py
import json, os, re, struct

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
B = 'art_work/style_variety_formal_20261109/furniture'
FOUR = {'f01_02', 'f02_01', 'f03_01', 'f05_02', 'f06_01', 'f08_01', 'f09_01', 'f09_05',
        'f01_04', 'f02_05', 'f03_04', 'f04_04', 'f05_04', 'f06_04', 'f08_04', 'f09_04', 'f07_05',
        'f04_01', 'f07_01'}
# 采用的原图版本：默认取最新一版；不采用的版本写在这里（原因见生成记录）。
REJECT = set(json.load(open(os.path.join(ROOT, B, 'rejected.json'), encoding='utf-8-sig'))) if os.path.exists(os.path.join(ROOT, B, 'rejected.json')) else set()


def png_size(p):
    with open(p, 'rb') as f:
        h = f.read(24)
    return struct.unpack('>II', h[16:24])


specs = json.load(open(os.path.join(ROOT, B, 'specs.json'), encoding='utf-8'))
raws = os.listdir(os.path.join(ROOT, B, 'raw'))
items, missing = [], []
for st in specs['sets']:
    for n, it in enumerate(st['items'], 1):
        vers = sorted([f for f in raws if re.fullmatch(it['id'] + r'_v(\d+)\.png', f) and f[:-4] not in REJECT],
                      key=lambda f: int(re.search(r'_v(\d+)', f).group(1)))
        if not vers:
            missing.append(it['id'])
            continue
        raw = B + '/raw/' + vers[-1]
        base = {'id': it['id'], 'name': it['name'], 'set_id': st['id'], 'n': n, 'raw_file': raw,
                'width_px': it['width_px'], 'footprint_tiles': it['footprint_tiles'], 'anchor_mode': it['anchor_mode'],
                'layer': it['layer'], 'format_reference': it['format_reference']}
        if it['id'] in FOUR:
            w, h = png_size(os.path.join(ROOT, raw))
            hw, hh = w // 2, h // 2
            for d, r in zip(['down', 'up', 'left', 'right'], [[0, 0, hw, hh], [hw, 0, w - hw, hh], [0, hh, hw, h - hh], [hw, hh, w - hw, h - hh]]):
                items.append(dict(base, direction=d, source_rect=r))
        else:
            items.append(dict(base, direction='down'))
out = os.path.join(ROOT, B, 'manifest.json')
json.dump({'items': items}, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('清单', len(items), '项；缺原图', len(missing), missing)
