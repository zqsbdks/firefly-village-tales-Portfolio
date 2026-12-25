#!/usr/bin/env python3
"""Build presentation-only content from local design docs; never changes game rules.

Source IDs are not legacy game IDs. Regeneration preserves existing asset paths.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re

SOURCE_KEY = 'farm_game/docs/游戏档案.md'
ROOT = Path(__file__).resolve().parents[2]
GROUPS = {'crops': 'crop', 'fruit_trees': 'fruit_tree', 'fish': 'fish', 'insects': 'insect'}
SUMMARY = {'工具': 'tool', '种子': 'seed', '作物': 'crop', '材料': 'material', '矿物': 'mineral',
           '野生物产': 'forage', '畜产品': 'animal_product', '其他': 'supply', '鱼': 'fish',
           '虫子食物': 'insect_food', '可摆放': 'device', '料理': 'food', '虫卵': 'insect_egg',
           '化石': 'fossil', '加工品': 'processed_good', '家具': 'furniture', '墙纸/地板': 'decoration',
           '肥料': 'fertilizer', '果树苗': 'sapling', 'animal_tool': 'animal_tool',
           'recipe': 'recipe', 'cookware': 'cookware', '诱虫': 'insect_lure'}
# Exact-name, explicit adapters, not inferred by transliteration or table ordering.
RUNTIME = {
 'crop': {'turnip': ('crop', '萝卜'), 'potato': ('crop', '土豆')},
 'tree': {'cherry': ('fruit_tree', '樱桃树'), 'peach': ('fruit_tree', '桃树'),
          'apple': ('fruit_tree', '苹果树'), 'persimmon': ('fruit_tree', '柿子树')},
 'insect': {'cricket': ('insect', '蟋蟀')},
 'fish': {'fish': ('fish', '鲤鱼')},
 'animal': {'chicken': ('animal', '鸡'), 'cow': ('animal', '牛'), 'sheep': ('animal', '羊')},
 'item': {'hoe': ('tool', '锄头'), 'net': ('tool', '捕虫网'), 'watering_can': ('tool', '水壶'),
          'rod': ('tool', '钓竿'), 'milker': ('animal_tool', '挤奶器'), 'shears': ('animal_tool', '剪刀'),
          'turnip': ('crop', '萝卜'), 'potato': ('crop', '土豆'), 'turnip_seed': ('seed', '萝卜种子'),
          'potato_seed': ('seed', '土豆种子'), 'fish': ('fish', '鲤鱼'), 'bait': ('supply', '鱼饵'),
          'wood': ('material', '木材'), 'hay': ('supply', '干草'), 'egg': ('animal_product', '鸡蛋'),
          'large_egg': ('animal_product', '大鸡蛋'), 'milk': ('animal_product', '牛奶'),
          'large_milk': ('animal_product', '大牛奶'), 'wool': ('animal_product', '羊毛')}
}
# v6 adapters: these names already exist in the source item total. Bind, do not copy.
RUNTIME['item'].update({
    'mutant_turnip': ('crop_variant', '变异萝卜'),
    'mutant_potato': ('crop_variant', '变异土豆'),
    'fertilizer_normal': ('fertilizer', '普通肥料'),
    'fertilizer_advanced': ('fertilizer', '高级肥料'),
    'fertilizer_harvest': ('fertilizer', '丰收肥料'),
    'fertilizer_strange': ('fertilizer', '奇异肥料'),
})
for key, tree, fruit in [('cherry', '樱桃', '樱桃'), ('peach', '桃', '桃子'), ('apple', '苹果', '苹果'), ('persimmon', '柿子', '柿子')]:
    RUNTIME['item'][key] = ('fruit', fruit)
    RUNTIME['item'][key + '_sapling'] = ('sapling', tree + '树苗')


def stable_id(category, name):
    return 'content:' + category + ':' + hashlib.sha256((category + '\x1f' + name).encode()).hexdigest()[:20]


def cells(line):
    return [v.strip() for v in line.strip().strip('|').split('|')]


def placeholder(category, identity):
    digest = hashlib.sha256(identity.encode()).digest()
    color = '#%02x%02x%02x' % tuple(80 + c % 140 for c in digest[:3])
    accent = '#%02x%02x%02x' % tuple(min(245, 145 + c % 100) for c in digest[3:6])
    shape = {'crop': 'sprout', 'fruit_tree': 'tree', 'wild_tree': 'tree', 'fish': 'fish',
             'insect': 'bug', 'animal': 'animal', 'seed': 'seed', 'sapling': 'sprout',
             'forage': 'sprout', 'tool': 'tool', 'animal_tool': 'tool'}.get(category, 'block')
    # Coordinates on a 16x16 logical pixel grid, no raster art or map image.
    shapes = {
      'block': [[4, 4, 8, 8]], 'seed': [[6, 8, 4, 3]],
      'sprout': [[7, 7, 2, 7], [3, 5, 5, 3], [8, 3, 5, 3], [5, 12, 6, 2]],
      'tree': [[7, 9, 3, 7], [2, 3, 12, 7], [5, 1, 6, 3]],
      'fish': [[4, 5, 8, 6], [1, 4, 3, 3], [1, 9, 3, 3], [11, 6, 3, 4]],
      'bug': [[6, 4, 4, 8], [3, 5, 3, 2], [10, 5, 3, 2], [2, 10, 4, 2], [10, 10, 4, 2]],
      'animal': [[3, 5, 9, 6], [10, 3, 4, 5], [4, 11, 2, 3], [9, 11, 2, 3]],
      'tool': [[7, 4, 2, 10], [3, 2, 10, 3]]}
    blocks = [{'rect': rect, 'color': color if i == 0 else accent} for i, rect in enumerate(shapes[shape])]
    def stage(key, label, rectangles, scale=1.0, tint=None):
        return {'id': key, 'label': label, 'scale': scale, 'asset_path': '', 'duration_days': None,
                'blocks': [{'rect': r, 'color': tint or (color if i == 0 else accent)} for i, r in enumerate(rectangles)]}
    stages = [stage('default', '默认', shapes[shape])]
    aliases = {}
    if category == 'crop':
        stages += [stage('empty', '空地', []), stage('seed', '种子', shapes['seed']),
                   stage('seedling', '幼苗', [[7, 10, 2, 5], [4, 8, 4, 3], [8, 7, 4, 3]]),
                   stage('half_mature', '半成熟', shapes['sprout']),
                   stage('harvest', '可收获', shapes['sprout'] + [[3, 2, 5, 5], [9, 5, 4, 4]]),
                   stage('withered', '枯萎', [[7, 9, 2, 6], [4, 11, 4, 2], [9, 12, 3, 2]], tint='#8d7658')]
        aliases = {'growing': 'half_mature', 'harvestable': 'harvest'}
    elif category == 'fruit_tree':
        stages += [stage('seedling', '树苗', shapes['sprout']),
                   stage('mature', '长成', shapes['tree']),
                   stage('fruiting', '结果', shapes['tree'] + [[3, 5, 2, 2], [10, 6, 2, 2], [7, 3, 2, 2]])]
        aliases = {'sapling': 'seedling', 'growing': 'seedling'}
    elif category == 'animal':
        stages += [stage('ready', '可收集产物', shapes['animal'] + [[1, 1, 3, 3]])]
    return {'style': 'pixel_blocks', 'visual_policy': 'temporary_not_canonical_art', 'shape': shape,
            'pixel_size': [16, 16], 'canvas_size': [16, 16], 'anchor': 'bottom_center',
            'color': color, 'accent_color': accent, 'blocks': blocks, 'stage_aliases': aliases,
            'stage_policy': 'presentation_only_not_growth_rules', 'stages': stages}



def build(source_dir, reference, existing=None):
    source = source_dir / '游戏档案.md'
    raw = source.read_bytes()
    lines = raw.decode('utf-8-sig').splitlines()
    if hashlib.sha256(raw).hexdigest() != reference['source']['sha256']:
        raise ValueError('Source hash differs from reference_catalog.json; update reference intentionally first')
    entries = {}
    def add(category, name, provenance, raw_fields=None, reference_id=None, values=None):
        key = (category, name)
        if key not in entries:
            identity = stable_id(category, name)
            entries[key] = {'id': identity, 'name': name, 'original_name': name, 'category': category,
                            'tags': [category], 'asset_key': identity.replace(':', '/'), 'asset_path': '',
                            'placeholder': placeholder(category, identity), 'source_records': [],
                            'runtime_bindings': [], 'playability': {'status': 'registered_only', 'unlocks_unchanged': True},
                            'omissions': ['original_internal_id_unavailable', 'final_art_unavailable']}
        evidence = {'source': provenance, 'raw_fields': raw_fields or {}, 'reference_id': reference_id,
                    'source_values': values or {}}
        if evidence not in entries[key]['source_records']:
            entries[key]['source_records'].append(evidence)
        return entries[key]
    for group, category in GROUPS.items():
        for row in reference['records'][group]:
            e = add(category, row['original_name'], row['source'], row['raw_fields'], row['reference_id'], row['values'])
            if category in ('crop', 'fruit_tree'):
                e['omissions'].append('source_stage_durations_unavailable')
            if category == 'crop':
                e['source_growth'] = {'maturity_days': row['values']['成熟天数'], 'stage_durations': None,
                    'source_stage_count': 5, 'runtime_presentation_stage_count': 4,
                    'mapping_policy': 'no_source_timing_inferred', 'source_stage_text': '种子、幼苗、两段生长、成熟'}
            if category == 'fruit_tree':
                e['source_growth'] = {'maturity_days': row['values']['长成天数'], 'stage_durations': None, 'source_stage_count': None}
                add('fruit', row['raw_fields']['果子'], row['source'], row['raw_fields'], row['reference_id'], row['values'])
            if category == 'insect':
                e['source_form'] = row['raw_fields']['形态']
    # Summary is an explicit item-name list, not a fabricated list of plant species.
    summary_section = False
    for number, line in enumerate(lines, 1):
        if line.startswith('## '):
            summary_section = line.startswith('## 23. ')
        if not summary_section:
            continue
        match = re.fullmatch(r'\*\*(.+?)（(\d+)）\*\*：(.+)', line)
        if not match or match[1] not in SUMMARY:
            continue
        label, tokens = match[1], match[3].split('、')
        if len(tokens) != int(match[2]):
            raise ValueError('Summary count mismatch on line ' + str(number))
        for token in tokens:
            part = re.fullmatch(r'(.+?)(?: (\d+)G)?', token)
            name = part[1]
            category = SUMMARY[label]
            if label == '作物' and ('fruit', name) in entries: category = 'fruit'
            elif label == '作物' and name.startswith('变异'): category = 'crop_variant'
            add(category, name, {'relative_file': SOURCE_KEY, 'line': number, 'section': '23. 物品总表',
                'raw_text': line, 'name_token': token}, {'source_group': label, 'source_name': name},
                values={'source_sale_price': int(part[2]) if part[2] else None})
    # Keep physical world objects separate from inventory items with the same name.
    section, headers, header_line = '', None, None
    for number, line in enumerate(lines, 1):
        if line.startswith('## '): section = line[3:]
        if not line.startswith('|'):
            headers = None
            continue
        values = cells(line)
        if headers is None:
            headers, header_line = values, number
            continue
        if all(re.fullmatch(r':?-+:?', v) for v in values): continue
        if not ((section.startswith('5. ') and headers[0] == '动物') or (section.startswith('6. ') and headers[0] == '物件')): continue
        category = 'animal' if headers[0] == '动物' else ('wild_tree' if values[0] == '树' else 'world_object')
        e = add(category, values[0], {'relative_file': SOURCE_KEY, 'line': number, 'header_line': header_line,
            'section': section, 'headers': headers, 'raw_row': line}, dict(zip(headers, values)))
        if category == 'wild_tree':
            e['classification'] = 'generic_object_not_named_species'
            e['omissions'] += ['wild_tree_species_unspecified', 'source_growth_stages_unspecified']
    # Shop offers add provenance, never duplicate an item by shop or season.
    for row in reference['records']['shop_offers']:
        matching = [key for key in entries if key[1] == row['original_name'] and key[0] != 'world_object']
        if len(matching) > 1: raise ValueError('Ambiguous shop name: ' + row['original_name'])
        category = matching[0][0] if matching else 'supply'
        add(category, row['original_name'], row['source'], row['raw_fields'], row['reference_id'], row['values'])
    # Flower is a browsing tag over the original canonical entry, never a new species.
    for key in [('crop', '向日葵'), ('forage', '蒲公英')]:
        entries[key]['tags'].append('flower')
        entries[key]['tag_basis'] = 'presentation_grouping_of_existing_named_plants_not_source_flower_table'
    for category, name in entries:
        e = entries[(category, name)]
        if category in ('fruit_tree', 'wild_tree'): e['tags'].append('tree')
        if category == 'crop_variant': e['omissions'].append('not_a_separate_base_crop_species')
    bindings = {}
    for kind, rows in RUNTIME.items():
        bindings[kind] = {}
        for runtime_id, key in rows.items():
            e = entries[key]
            bindings[kind][runtime_id] = e['id']
            e['runtime_bindings'].append({'kind': kind, 'id': runtime_id})
            e['playability']['status'] = 'runtime_bound'
    # Carry future art replacements through regeneration, including per-stage art.
    prior = {e['id']: e for e in (existing or {}).get('entries', [])}
    for e in entries.values():
        old = prior.get(e['id'], {})
        e['asset_path'] = old.get('asset_path', '')
        old_stages = {s['id']: s for s in old.get('placeholder', {}).get('stages', [])}
        for stage in e['placeholder']['stages']:
            stage['asset_path'] = old_stages.get(stage['id'], {}).get('asset_path', '')
    result = {'schema_version': 1, 'purpose': 'presentation_registry_not_gameplay_rules',
        'id_policy': 'content IDs are stable category+canonical-name hashes, not recovered legacy internal IDs; retain IDs across future display renames',
        'source': reference['source'],
        'reviewed_document_manifest': [{'relative_file': 'farm_game/docs/' + p.name, 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(source_dir.glob('*.md'))],
        'runtime_binding_policy': 'explicit_existing_adapter_only; runtime_bound does not bypass shop/season/story locks or guarantee world placement',
        'runtime_bindings': bindings, 'entries': list(entries.values()),
        'coverage': {'base_crops': 34, 'fruit_tree_species': 4, 'fish_entries': 32, 'insect_entries': 63,
                     'named_wild_tree_species': 0, 'generic_wild_tree_objects': 1, 'flower_tagged_existing_entries': 2},
        'omissions': [
          {'kind': 'wild_tree_species_unspecified', 'detail': 'Source names only generic 树; 松果/橡子 and 千年杉林 are not evidence for registered 松树/橡树/杉树 species.'},
          {'kind': 'dedicated_flower_species_table_unavailable', 'detail': 'Browse existing 向日葵 (crop) and 蒲公英 (forage) via flower tag; do not reinterpret 蔷薇墙纸 or 兰花螳螂 as flower species. 狐铃草 remains forage; its flower type is unspecified.'},
          {'kind': 'source_stage_durations_unavailable', 'detail': 'Source crop text lists five stages; current four-stage presentation remains separate. Null means unknown, never zero days.'},
          {'kind': 'runtime_fixtures_not_source_content', 'runtime_ids': ['water', 'leaf_feed', 'meal'], 'detail': 'These runtime fixtures have no exact canonical item-name binding; use caller fallback instead of mislabelling source content.'}
        ]}
    result['counts'] = dict(sorted(Counter(e['category'] for e in result['entries']).items()))
    validate(result, lines, reference)
    return result


def safe_asset_path(path):
    return isinstance(path, str) and (not path or (path.startswith('res://') and '..' not in path and '\\' not in path and path.rsplit('.', 1)[-1].lower() in {'png', 'webp', 'jpg', 'jpeg', 'svg', 'avif'}))


def validate(data, lines, reference):
    ids, assets, names = set(), set(), set()
    for e in data['entries']:
        assert e['id'] == stable_id(e['category'], e['name'])
        assert e['id'] not in ids and e['asset_key'] not in assets
        assert (e['category'], e['name']) not in names
        ids.add(e['id']); assets.add(e['asset_key']); names.add((e['category'], e['name']))
        assert e['name'] == e['original_name'] and e['source_records']
        assert safe_asset_path(e['asset_path'])
        for record in e['source_records']:
            src = record['source']
            assert src['relative_file'] == SOURCE_KEY
            assert lines[src['line'] - 1] == src.get('raw_row', src.get('raw_text'))
            assert e['name'] in lines[src['line'] - 1]
        for stage in e['placeholder']['stages']:
            assert stage['duration_days'] is None
            assert safe_asset_path(stage['asset_path'])
        assert len({s['id'] for s in e['placeholder']['stages']}) == len(e['placeholder']['stages'])
    for group, category in GROUPS.items():
        assert {e['name'] for e in data['entries'] if e['category'] == category} == {r['original_name'] for r in reference['records'][group]}
    for values in data['runtime_bindings'].values(): assert set(values.values()) <= ids
    assert data['counts']['crop'] == 34 and data['counts']['wild_tree'] == 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-dir', required=True, type=Path, help='Existing local farm_game/docs directory')
    parser.add_argument('--reference', type=Path, default=ROOT / 'config/reference_catalog.json')
    parser.add_argument('--output', type=Path, default=ROOT / 'config/content_registry.json')
    parser.add_argument('--check', action='store_true', help='Read-only deterministic/source-exact validation')
    args = parser.parse_args()
    existing = json.loads(args.output.read_text()) if args.output.exists() else None
    data = build(args.source_dir, json.loads(args.reference.read_text()), existing)
    serialized = json.dumps(data, ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if not args.output.exists() or args.output.read_text() != serialized: raise SystemExit('FAIL: content registry differs from source extraction')
    else:
        if args.output.name != 'content_registry.json': parser.error('Output basename must be content_registry.json')
        args.output.write_text(serialized)
    print(json.dumps({'ok': True, 'check_only': args.check, 'entries': len(data['entries']), 'counts': data['counts'], 'coverage': data['coverage']}, ensure_ascii=False))

if __name__ == '__main__': main()
