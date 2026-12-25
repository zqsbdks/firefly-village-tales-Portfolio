# 把网页版批量出图的每张原图写进对应类别的 generation_records.json（records 里按 id 覆盖，保留以前 Codex 的记录）。
# 来源：web_batch/prompts_web.json（实际发出的提示词和附图）、uploads.json（附图来源与哈希）、conversations.json（对话地址）、
#       review.json（逐张的采用状态、画风检查、技术检查）、各类独立索引（处理输出）。
# 用法：python -X utf8 tools/art/style_variety_web/write_records.py houses|furniture|decor|clothes
import json, os, struct, sys, hashlib, datetime

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
B = 'art_work/style_variety_formal_20261109'
WB = os.path.join(ROOT, B, 'web_batch')
cat = sys.argv[1]


def jl(p, default=None):
    p = os.path.join(ROOT, p)
    if not os.path.exists(p):
        return default
    return json.load(open(p, encoding='utf-8-sig'))


lanes = jl(B + '/web_batch/prompts_web.json')
ups = jl(B + '/web_batch/uploads.json')
conv = jl(B + '/web_batch/conversations.json', {})
review = jl(B + '/web_batch/review.json', {})
TOOL = 'ChatGPT 网页版（用户 Chrome；cc_items.js 批量：每组一个新对话，首条附三张固定参考图（图1为首要基准）和上一批同类原图，后续条目在同一对话接着画）'
UPLOAD_NOTE = '上传的是同一张图的 JPEG 副本（质量 90、最长边不超过 1400，透明处垫米白），由 .test_runs/sv_upload 生成；记录原 PNG 的路径和哈希'
PROC = {
    'houses': 'Godot_v4.6.3 --headless --path tools/art/style_variety_houses --script prepare_houses.gd -- process；门位标注见 houses/raw_measurements.json；拼图 -- preview',
    'furniture': 'python tools/art/style_variety/build_furniture_manifest.py；Godot_v4.6.3 --headless --path tools/art/style_variety_houses --script tools/art/style_variety/process_furniture.gd -- furniture/manifest.json',
    'decor': 'python tools/art/style_variety/build_decor_manifest.py；Godot_v4.6.3 --headless --path tools/art/style_variety_houses --script tools/art/style_variety/process_furniture.gd -- decor/manifest.json',
    'clothes': 'python tools/art/style_variety_clothes/run_all.py <Godot>（逐件 tasks/*.json → process_clothes.gd）；帽子 process_hats.py；筛查 qa_clothes.py',
}
DEF = {
    'houses': ('已对照三张固定参考看原图和同倍率地图拼图：本色细描边、左上受光三档大块明暗、和星露谷一样正面正对的四分之三俯视、屋顶加正面墙门、细节少而大，和前三户及现有地图素材协调。',
               '纯品红底去底；整栋等比缩小进冻结占地画布、只缩不放；门脚对到冻结门位；地图局部拼图核对门位、占地和主角比例。'),
    'furniture': ('已对照三张固定参考看原图缩略总览和同倍率检查板：本色细描边、左上受光、正对画面的四分之三俯视、同套材质配色一致，和现有室内家具、主角比例协调。',
                  '纯品红底去底；母版最长边≤512、图标 128×128（主体 112）、地图版按 width_px 只缩不放；四方向件按象限切、同倍率；品红残色与画布边缘检查通过。'),
    'decor': ('已对照三张固定参考看原图缩略总览和同倍率检查板：本色细描边、左上受光、四分之三俯视、细节少而大；灯具熄灭、植物有盆器无可采果。',
              '纯品红底去底；母版、图标、地图版同一张原图缩出、只缩不放，地图版着色范围不超过清单 map_box_px；品红残色与画布边缘检查通过。'),
    'clothes': ('已看 4×4 合成总览：画法、配色与主角原图一致，只换本件衣物，未成年得体、不性感化。',
                '处理为 384×512 真透明层（每格 96×128，脚底 (48,126)）；去品红、头部对齐、去掉残留标记色；16 帧非空；自动筛查（漏头、出轮廓、缺帧）未报警。'),
}


def png_size(p):
    with open(p, 'rb') as f:
        h = f.read(24)
    return list(struct.unpack('>II', h[16:24]))


def sha(p):
    return hashlib.sha256(open(p, 'rb').read()).hexdigest()


def outputs_for(cat, iid):
    if cat == 'houses':
        idx = jl('assets/map_world/style_variety_houses/index.json', {'houses': []})
        return [h['path'] for h in idx['houses'] if h['id'] == iid]
    if cat in ('furniture', 'decor'):
        idx = jl('assets/items/style_variety/index_%s.json' % cat, {'files': []})
        return ['assets/items/' + f['file'] for f in idx['files'] if f['id'] == iid]
    base = iid  # c01_m_walk
    outs = []
    for n in (base + '.png', base.split('_')[0] + '_' + base.split('_')[1] + '_hat.png'):
        if os.path.exists(os.path.join(ROOT, B, 'clothes/processed', n)):
            outs.append(B + '/clothes/processed/' + n)
    return outs


gr_path = os.path.join(ROOT, B, cat, 'generation_records.json')
gr = json.load(open(gr_path, encoding='utf-8'))
recs = gr.get('records', [])
by_id = {r['id']: i for i, r in enumerate(recs)}
n_new = 0
for lane, items in lanes.items():
    for k, it in enumerate(items):
        if it['meta']['cat'] != cat:
            continue
        fname = it['tag'].split('|')[-1]
        raw = '%s/%s/raw/%s' % (B, cat, fname)
        rp = os.path.join(ROOT, raw)
        if not os.path.exists(rp):
            continue
        rid = fname[:-4]
        first = k == 0
        names = it['files'] if first else it['attach']
        rv = review.get(rid, {})
        iid = it['meta']['id']
        if cat == 'clothes':
            iid = rid.rsplit('_v', 1)[0]
        style, tech = DEF[cat]
        rec = {
            'id': rid, 'item_id': it['meta']['id'], 'round': it['meta']['ver'], 'tool': TOOL,
            'conversation': ('https://chatgpt.com/c/' + conv[lane]) if lane in conv else None,
            'lane': lane, 'position_in_conversation': k + 1,
            'inputs': [{'upload_name': n, 'path': ups[n]['path'], 'sha256': ups[n]['sha256']} for n in names],
            'inputs_note': UPLOAD_NOTE + ('' if first else '；本条之前同一对话已上传过三张固定参考图和首条附图'),
            'prompt': it['full'] if first else it['prompt'],
            'prompt_note': '若遇频率限制，脚本等待后以同一条“短说明”重发，或发“请直接按上一条的要求画出这张图片”催一次；画面要求不变',
            'raw_file': raw, 'raw_sha256': sha(rp), 'raw_pixels': png_size(rp),
            'processing': PROC[cat], 'outputs': [] if rv.get('adoption', '').startswith('不采用') else outputs_for(cat, iid),
            'adoption': rv.get('adoption', '采用'), 'style_check': rv.get('style_check', style),
            'technical_check': rv.get('technical_check', tech),
        }
        if cat == 'clothes':
            # 2026-11-09 用户决定换装系统先不做、服饰整类取消：只存档，不登记、不接入，未逐件验收
            outs = rec['outputs']
            rec['adoption'] = '存档：服饰整类取消（用户 2026-11-09），不登记素材索引、不接入游戏'
            rec['style_check'] = rv.get('style_check', '类别取消前看过部分 4×4 合成总览；未逐件验收')
            rec['technical_check'] = rv.get('technical_check', ('已处理成 384×512 透明层（存档）；未逐件验收' if outs else '未处理（类别取消）'))
        if rid in by_id:
            recs[by_id[rid]] = rec
        else:
            by_id[rid] = len(recs)
            recs.append(rec)
        n_new += 1
# 以前 Codex 生成、本会话才处理的原图：补采用状态和处理输出
for rid, patch in review.get('codex_patch', {}).get(cat, {}).items():
    if rid in by_id:
        r = recs[by_id[rid]]
        r.update(patch)
        if not patch.get('adoption', '').startswith('不采用'):
            r['outputs'] = outputs_for(cat, rid.rsplit('_v', 1)[0] if cat == 'clothes' else rid)
gr['records'] = recs
gr['web_batch_2026_11_09'] = {'tool': TOOL, 'prompts': B + '/web_batch/prompts_web.json', 'uploads': B + '/web_batch/uploads.json',
                              'conversations': B + '/web_batch/conversations.json', 'review': B + '/web_batch/review.json',
                              'builder': 'tools/art/style_variety_web/build_web_prompts.py', 'updated': datetime.date.today().isoformat()}
json.dump(gr, open(gr_path, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(cat, '写入网页版记录', n_new, '条；记录总数', len(recs))
