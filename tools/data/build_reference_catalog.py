#!/usr/bin/env python3
"""Extract a provenance-preserving, non-runtime catalog from a LOCAL archive."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re

SOURCE_KEY = 'farm_game/docs/游戏档案.md'
GROUPS = ('crops', 'fruit_trees', 'insects', 'insect_stats', 'fish', 'shop_offers', 'shop_services')
ATTRIBUTES = ['体力', '攻', '魔攻', '防', '魔防', '速度', '敏捷', '耐久']


def reference_id(group, scope, name, variant=''):
    # Independent of line offsets; NOT an original game/data ID.
    key = '\x1f'.join([SOURCE_KEY, group, scope, name, variant])
    return 'source_ref:' + group + ':' + hashlib.sha256(key.encode()).hexdigest()[:20]


def cells(line):
    return [v.strip() for v in line.strip().strip('|').split('|')]


def numeric(value):
    if not re.fullmatch(r'\d+(?:\.\d+)?', value):
        raise ValueError('Expected explicit numeric source value: ' + value)
    return float(value) if '.' in value else int(value)


def build(source):
    raw = source.read_bytes()
    lines = raw.decode('utf-8-sig').splitlines()
    result = {'schema_version': 1, 'purpose': 'reference_only_not_runtime_balance',
              'source': {'relative_file': SOURCE_KEY, 'sha256': hashlib.sha256(raw).hexdigest()},
              'id_policy': 'source-derived reference_id; original internal IDs unavailable; explicit adapter mapping required',
              'balance_status': 'unbalanced_source_reference_not_final',
              'attribute_order': ATTRIBUTES, 'records': {g: [] for g in GROUPS},
              'source_rules': [], 'missing_report': [],
              'compatibility': {'crop_stages': {'status': 'conflict_do_not_auto_migrate',
                'source_stage_count': 5, 'source_labels': ['种子', '幼苗', '两段生长', '成熟'],
                'current_requirement_stage_count': 4, 'runtime_mapping': None}}}
    section, scope, headers, header_line = '', '', None, None
    for number, line in enumerate(lines, 1):
        if line.startswith('## '):
            section, scope = line[3:], ''
        if line.startswith('### '):
            scope = line[4:]
        if section.startswith(('3. ', '4. ', '13. ', '14. ', '10. ')) and line and not line.startswith(('#', '|')):
            result['source_rules'].append({'relative_file': SOURCE_KEY, 'line': number, 'section': section, 'scope': scope, 'raw_text': line})
        if not line.startswith('|'):
            headers = None
            continue
        values = cells(line)
        if headers is None:
            headers, header_line = values, number
            continue
        if all(re.fullmatch(r':?-+:?', v) for v in values):
            continue
        group = None
        if section.startswith('3. ') and headers[0] == '作物': group = 'crops'
        elif section.startswith('4. ') and headers[0] == '果树': group = 'fruit_trees'
        elif section.startswith('13. ') and headers[0] == '鱼': group = 'fish'
        elif section.startswith('14. ') and headers == ['虫子', '基础值', '每级成长']: group = 'insect_stats'
        elif section.startswith('14. ') and headers[:2] == ['虫子', '属性']: group = 'insects'
        elif section.startswith('10. ') and headers[0] == '商品': group = 'shop_offers'
        elif section.startswith('10. ') and headers[0] == '工坊服务': group = 'shop_services'
        if not group: continue
        if len(values) != len(headers): raise ValueError(f'Malformed row at {number}')
        fields = dict(zip(headers, values))
        variant = fields.get('季节', '') if group == 'shop_offers' else ''
        row = {'reference_id': reference_id(group, scope, values[0], variant),
               'original_name': values[0], 'original_internal_id': None,
               'source': {'relative_file': SOURCE_KEY, 'line': number, 'header_line': header_line,
                          'section': section, 'scope': scope, 'headers': list(headers), 'raw_row': line},
               'raw_fields': fields, 'values': {}}
        typed = row['values']
        for header in ['成熟天数', '种子价', '售价', '长成天数', '树苗价', '果子售价', '价格']:
            if header in fields: typed[header] = numeric(fields[header])
        if group == 'insect_stats':
            typed['base_stats'] = [numeric(v) for v in fields['基础值'].split()]
            typed['growth_per_level'] = [numeric(v) for v in fields['每级成长'].split()]
            typed['growth_basis'] = '1★ 白色'
        if group == 'fish':
            typed['difficulty_stars'] = fields['难度'].count('★')
            typed['size_cm_range'] = [numeric(v) for v in fields['尺寸(cm)'].split('~')]
        if group == 'crops':
            text = fields['再次收获']
            typed['regrowth_days'] = numeric(re.fullmatch(r'每 (\d+) 天', text).group(1)) if text != '—' else None
            typed['regrowth_status'] = 'source_dash' if text == '—' else 'specified'
        result['records'][group].append(row)
    insects = {r['original_name']: r for r in result['records']['insects']}
    stats = {r['original_name']: r for r in result['records']['insect_stats']}
    for name, row in insects.items():
        row['stats_reference_id'] = stats.get(name, {}).get('reference_id')
        if name not in stats: result['missing_report'].append({'kind': 'insect_stats_missing', 'name': name})
    for name, row in stats.items():
        row['insect_reference_id'] = insects.get(name, {}).get('reference_id')
        if name not in insects: result['missing_report'].append({'kind': 'insect_metadata_missing', 'name': name})
    for group, rows in result['records'].items():
        result['missing_report'].append({'kind': 'original_internal_id_unavailable', 'group': group,
                                         'count': len(rows), 'action': 'explicit_adapter_mapping_required'})
    result['missing_report'] += [
        {'kind': 'crop_stage_durations_unavailable', 'action': 'do_not_infer_from_maturity_days'},
        {'kind': 'runtime_item_and_species_mapping_unavailable', 'action': 'do_not_infer_ids_from_names'},
        {'kind': 'shop_services_costs_kept_as_raw_text', 'action': 'no_guessed_material_ids'}]
    result['counts'] = {g: len(rows) for g, rows in result['records'].items()}
    validate(result, lines)
    return result


def validate(catalog, source_lines):
    ids = {}
    for group, rows in catalog['records'].items():
        if not rows: raise ValueError('Missing expected source table: ' + group)
        for row in rows:
            rid = row['reference_id']
            if rid in ids: raise ValueError('Duplicate reference ID: ' + rid)
            ids[rid] = row
            src = row['source']
            assert src['relative_file'] == SOURCE_KEY
            assert source_lines[src['line'] - 1] == src['raw_row']
            assert cells(source_lines[src['header_line'] - 1]) == src['headers']
            assert cells(src['raw_row'])[0] == row['original_name']
            assert row['original_internal_id'] is None
            if group == 'insect_stats':
                for field in ('base_stats', 'growth_per_level'):
                    array = row['values'][field]
                    assert len(array) == 8 and all(type(v) in (int, float) and math.isfinite(v) for v in array)
    for row in ids.values():
        for key in ('stats_reference_id', 'insect_reference_id'):
            if row.get(key) is not None:
                assert row[key] in ids and ids[row[key]]['original_name'] == row['original_name']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True, help='Existing local 游戏档案.md; never downloads')
    parser.add_argument('--output', type=Path, default=Path(__file__).resolve().parents[2] / 'config/reference_catalog.json')
    parser.add_argument('--check', action='store_true', help='Read-only full provenance/reproducibility check')
    args = parser.parse_args()
    if not args.source.is_file(): parser.error('Source must exist locally: ' + str(args.source))
    catalog = build(args.source)
    serialized = json.dumps(catalog, ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if args.output.read_text(encoding='utf-8') != serialized:
            raise SystemExit('FAIL: output differs from deterministic local-source extraction')
    else:
        # This tool never touches balance or any runtime config.
        if args.output.name != 'reference_catalog.json': parser.error('Output basename must be reference_catalog.json')
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(serialized, encoding='utf-8')
    print(json.dumps({'ok': True, 'check_only': args.check, 'counts': catalog['counts'], 'missing_report': catalog['missing_report']}, ensure_ascii=False))


if __name__ == '__main__':
    main()
