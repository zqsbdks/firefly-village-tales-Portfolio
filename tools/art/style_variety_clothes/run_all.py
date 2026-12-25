# 为已到的衣服原图逐件写任务 JSON 并调用 process_clothes.gd（普通衣物：top、bottom、full、shoes）。
# 帽子另用 process_hats.py。每件取最新且没写进 rejected.json 的版本。
# 用法：python -X utf8 tools/art/style_variety_clothes/run_all.py <Godot 控制台程序> [只处理的编号前缀...]
import json, os, re, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
B = 'art_work/style_variety_formal_20261109/clothes'
SLOT = {'top_bottom': 'full', 'top': 'top', 'bottom': 'bottom', 'shoes': 'shoes', 'accessory': 'accessory'}
godot = sys.argv[1]
only = sys.argv[2:]
jobs = json.load(open(os.path.join(ROOT, B, 'jobs.json'), encoding='utf-8'))['jobs']
rej_path = os.path.join(ROOT, B, 'rejected.json')
REJECT = set(json.load(open(rej_path, encoding='utf-8-sig'))) if os.path.exists(rej_path) else set()
raws = os.listdir(os.path.join(ROOT, B, 'raw'))
summary = []
for j in jobs:
    base = j['id'][:-3]  # c01_m_walk
    if j['slot'] not in SLOT or (only and not any(base.startswith(o) for o in only)):
        continue
    vers = sorted([f for f in raws if re.fullmatch(base + r'_v(\d+)\.png', f) and f[:-4] not in REJECT],
                  key=lambda f: int(re.search(r'_v(\d+)', f).group(1)))
    if not vers:
        continue
    ver = vers[-1][:-4]
    task = {'schema_version': 1, 'item_id': j['item_id'], 'name': j['name'], 'hero': j['hero'], 'motion': j['motion'],
            'slot': SLOT[j['slot']], 'source': 'res://%s/raw/%s.png' % (B, ver),
            'output': 'res://%s/processed/%s.png' % (B, base),
            'report_prefix': 'res://reports/style_variety_clothes_20261109/%s' % ver}
    tp = os.path.join(ROOT, B, 'tasks', ver + '.json')
    os.makedirs(os.path.dirname(tp), exist_ok=True)
    json.dump(task, open(tp, 'w', encoding='utf-8'), ensure_ascii=False, indent=2)
    rep = os.path.join(ROOT, 'reports/style_variety_clothes_20261109', ver + '_processing.json')
    if os.path.exists(rep) and os.path.getmtime(rep) > os.path.getmtime(os.path.join(ROOT, B, 'raw', ver + '.png')):
        r = json.load(open(rep, encoding='utf-8'))
    else:
        p = subprocess.run([godot, '--headless', '--path', ROOT, '--script', 'res://tools/art/style_variety_clothes/process_clothes.gd',
                            '--', 'res://%s/tasks/%s.json' % (B, ver)], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=600)
        r = json.load(open(rep, encoding='utf-8')) if os.path.exists(rep) else {'issues': [p.stderr[-400:]]}
    summary.append({'id': ver, 'written': r.get('output_written'), 'status': r.get('processing_status'), 'issues': r.get('issues', [])[:3]})
    print(ver, r.get('output_written'), (r.get('issues') or [''])[0][:120])
json.dump(summary, open(os.path.join(ROOT, 'reports/style_variety_clothes_20261109/run_summary.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('处理', len(summary), '件，成功', sum(1 for s in summary if s['written']))
