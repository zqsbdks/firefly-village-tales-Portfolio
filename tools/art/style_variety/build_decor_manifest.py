# 按装饰 制作清单.json 和已存在的原图写处理清单（process_furniture.gd 共用，输出到装饰目录和独立索引）。
# 用法：python -X utf8 tools/art/style_variety/build_decor_manifest.py
import json, os, re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
B = 'art_work/style_variety_formal_20261109/decor'
rej_path = os.path.join(ROOT, B, 'rejected.json')
REJECT = set(json.load(open(rej_path, encoding='utf-8-sig'))) if os.path.exists(rej_path) else set()
# 安装表面 → 锚点与图层；挂墙、吊挂、门面件的锚点是顶边中点的挂点
SURF = {'桌面': ('bottom_center', '桌面摆设'), '家具表面': ('bottom_center', '家具表面'), '地面': ('bottom_center', '摆设'),
        '墙面': ('mount', '墙面'), '吊挂': ('mount', '吊挂'), '门面': ('mount', '门面')}
lst = json.load(open(os.path.join(ROOT, B, '制作清单.json'), encoding='utf-8'))
raws = os.listdir(os.path.join(ROOT, B, 'raw'))
items, missing = [], []
for d in lst:
    vers = sorted([f for f in raws if re.fullmatch(d['id'] + r'_v(\d+)\.png', f) and f[:-4] not in REJECT],
                  key=lambda f: int(re.search(r'_v(\d+)', f).group(1)))
    if not vers:
        missing.append(d['id'])
        continue
    mode, layer = SURF[d['placement_surface']]
    items.append({'id': d['id'], 'name': d['name'], 'set_id': '装饰', 'raw_file': B + '/raw/' + vers[-1],
                  'width_px': d['map_box_px'][0], 'map_box_px': d['map_box_px'],
                  'footprint_tiles': d['visual_footprint_tiles'], 'anchor_mode': mode, 'layer': layer,
                  'placement_surface': d['placement_surface'], 'direction': 'down',
                  'format_reference': B + '/references/' + d['reference']})
manifest = {'out_dir': 'assets/items/style_variety/decor/', 'index': 'assets/items/style_variety/index_decor.json',
            'metrics': 'reports/style_variety_decor_20261109/image_metrics.json',
            'batch': 'style_variety_formal_20261109/decor', 'category': '装饰', 'kind': 'decor', 'items': items}
json.dump(manifest, open(os.path.join(ROOT, B, 'manifest.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('清单', len(items), '项；缺原图', len(missing), missing)
