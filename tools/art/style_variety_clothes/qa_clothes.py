# 衣服层自动筛查（辅助人工检查，不代替看图）：对每件已输出的 384×512 衣服层，逐帧统计
#   head_leak：原上衣最高行以上 3 像素外的衣服像素（脸、头发漏进衣服层）；
#   outside：衣服像素落在原主角整身轮廓外扩 5 像素以外的比例（姿势和原帧对不上时很大）；
#   drop：本帧衣服像素少于同方向四帧中位数的 45%（侧面跑步蹲低的帧本来就少）。
# 再按游戏叠法（身体→未替换的裤子→未替换的上衣→本件→未替换的鞋）出 4×4 合成图，可疑的件单独出大图。
# 用法：python -X utf8 tools/art/style_variety_clothes/qa_clothes.py（需要 PIL、numpy、scipy）
import json, os, re
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
REP = os.path.join(ROOT, 'reports/style_variety_clothes_20261109')
OUT = os.path.join(ROOT, 'art_work/style_variety_formal_20261109/clothes/processed')
SLOTS = {'full': ('top', 'bottom'), 'top': ('top',), 'bottom': ('bottom',), 'shoes': ('shoes',), 'accessory': (), 'hat': ()}
CW, CH = 96, 128


def load(p):
    return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255.0


cache = {}


def hero_layers(hero, motion):
    k = (hero, motion)
    if k not in cache:
        d = os.path.join(ROOT, 'assets/characters', 'protagonist_female' if hero == 'female' else 'protagonist')
        cache[k] = {n: load(os.path.join(d, '%s_%s.png' % (motion, n))) for n in ('body', 'top', 'bottom', 'shoes')}
    return cache[k]


def over(dst, src):
    a = src[..., 3:4]
    out = dst.copy()
    out[..., :3] = src[..., :3] * a + dst[..., :3] * (1 - a)
    out[..., 3:4] = a + dst[..., 3:4] * (1 - a)
    return out


results = []
for f in sorted(os.listdir(REP)):
    m = re.fullmatch(r'(c\d\d)_([mf])_(walk|run)_v(\d+)_processing\.json', f)
    if not m:
        continue
    r = json.load(open(os.path.join(REP, f), encoding='utf-8'))
    if not r.get('output_written'):
        continue
    layer_p = os.path.join(OUT, os.path.basename(r['output']))
    if not os.path.exists(layer_p):
        continue
    L = load(layer_p)
    H = hero_layers(r['hero'], r['motion'])
    slots = SLOTS[r['slot']]
    sil = np.zeros(L.shape[:2], bool)
    for n in ('body', 'top', 'bottom', 'shoes'):
        sil |= H[n][..., 3] > 0.3
    la = L[..., 3] > 0.5
    frames = []
    counts = []
    for fr in range(16):
        x0, y0 = (fr % 4) * CW, (fr // 4) * CH
        cell = (slice(y0, y0 + CH), slice(x0, x0 + CW))
        top_rows = np.where((H['top'][cell][..., 3] > 0.3).any(axis=1))[0]
        neck = int(top_rows.min()) if len(top_rows) else CH // 3
        lay = la[cell]
        n = int(lay.sum())
        counts.append(n)
        leak = int(lay[:max(0, neck - 3)].sum())
        grown = binary_dilation(sil[cell], iterations=5)
        outside = float((lay & ~grown).sum()) / max(1, n)
        frames.append({'frame': fr, 'pixels': n, 'head_leak': leak, 'outside': round(outside, 3)})
    for fi in frames:
        row = counts[(fi['frame'] // 4) * 4:(fi['frame'] // 4) * 4 + 4]
        fi['drop'] = fi['pixels'] < 0.45 * float(np.median(row))
    worst_leak = max(fi['head_leak'] for fi in frames)
    worst_out = max(fi['outside'] for fi in frames)
    drops = sum(fi['drop'] for fi in frames)
    acc = r['slot'] == 'accessory'
    flag = (not acc and (worst_leak > 30 or drops > 0)) or worst_out > 0.18
    # 合成：身体 → 未替换的裤子 → 未替换的上衣 → 本件 → 未替换的鞋
    comp = H['body'].copy()
    for n in ('bottom', 'top'):
        if n not in slots:
            comp = over(comp, H[n])
    comp = over(comp, L)
    if 'shoes' not in slots:
        comp = over(comp, H['shoes'])
    bg = np.ones_like(comp)
    bg[..., :3] = (0.82, 0.86, 0.80)
    img = Image.fromarray((over(bg, comp) * 255).astype(np.uint8))
    name = f[:-len('_processing.json')]
    img.save(os.path.join(REP, name + '_composite.png'))
    results.append({'id': name, 'hero': r['hero'], 'motion': r['motion'], 'slot': r['slot'], 'worst_head_leak': worst_leak,
                    'worst_outside': worst_out, 'drop_frames': drops, 'flag': flag, 'frames': frames})
json.dump(results, open(os.path.join(REP, 'auto_qa.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for x in results:
    if x['flag']:
        print('可疑', x['id'], '漏头', x['worst_head_leak'], '出轮廓', x['worst_outside'], '缺帧', x['drop_frames'])
print('共', len(results), '件，可疑', sum(x['flag'] for x in results))
