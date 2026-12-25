# 帽子（C41～C44，男女各一张 1 行×4 列：朝下、朝上、朝左、朝右）的去底、切件、缩放和叠头检查。
# 每顶按该主角朝下站立帧的头宽（含头发）× 帽宽系数缩放，四个方向同一倍率；只缩不放。
# 成品（服饰整类取消，只存档）：art_work/style_variety_formal_20261109/clothes/processed/<c41>_<m|f>_hat.png，384×96，每格 96×96，帽口中心（锚点）在格内 (48, 80)。
# 接入时把锚点对到 anchors.json 的头顶点往下 HEAD_DEPTH 像素处（帽子压住头顶）。检查图叠在走路四个方向的站立帧上。
# 用法：python -X utf8 tools/art/style_variety_clothes/process_hats.py（需要 PIL、numpy、scipy）
import json, os, re
import numpy as np
from PIL import Image
from scipy.ndimage import label

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
RAW = os.path.join(ROOT, 'art_work/style_variety_formal_20261109/clothes/raw')
OUT = os.path.join(ROOT, 'art_work/style_variety_formal_20261109/clothes/processed')  # 服饰整类取消，只存档
REP = os.path.join(ROOT, 'reports/style_variety_clothes_20261109')
WIDTH = {'C41': 1.55, 'C42': 1.3, 'C43': 1.2, 'C44': 1.08}  # 帽宽 / 头宽（宽檐草帽、渔夫帽、贝雷帽、毛线帽）
CELL, ANCHOR, HEAD_DEPTH = 96, (48, 80), 20
rej_p = os.path.join(ROOT, 'art_work/style_variety_formal_20261109/clothes/rejected.json')
REJECT = set(json.load(open(rej_p, encoding='utf-8-sig'))) if os.path.exists(rej_p) else set()


def key_magenta(a):
    rgb = a[..., :3].astype(np.float32) / 255
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    bg = (r > 0.75) & (b > 0.75) & (g < 0.35)
    alpha = np.where(bg, 0.0, 1.0)
    spill = np.minimum(r, b) - g
    edge = (~bg) & (spill > 0.15)
    k = np.clip(1 - spill, 0.05, 1)
    out = rgb.copy()
    out[..., 0] = np.where(edge, np.clip((r - spill) / k, 0, 1), r)
    out[..., 2] = np.where(edge, np.clip((b - spill) / k, 0, 1), b)
    alpha = np.where(edge, k, alpha)
    return np.dstack([out, alpha])


def head_width(hero):
    d = os.path.join(ROOT, 'assets/characters', 'protagonist_female' if hero == 'f' else 'protagonist')
    body = np.asarray(Image.open(os.path.join(d, 'walk_body.png')).convert('RGBA'))[:128, :96, 3] > 128
    top = np.asarray(Image.open(os.path.join(d, 'walk_top.png')).convert('RGBA'))[:128, :96, 3] > 128
    neck = np.where(top.any(axis=1))[0].min()
    w = 0
    for y in range(neck):
        xs = np.where(body[y])[0]
        if len(xs):
            w = max(w, xs.max() - xs.min() + 1)
    return w


summary = []
for f in sorted(os.listdir(RAW)):
    m = re.fullmatch(r'(c4[1-4])_([mf])_idle_(v\d+)\.png', f)
    if not m or f[:-4] in REJECT:
        continue
    item, hero, ver = m.groups()
    a = np.asarray(Image.open(os.path.join(RAW, f)).convert('RGBA'))
    img = key_magenta(a)
    mask = img[..., 3] > 0.5
    lab, n = label(mask)
    sizes = np.bincount(lab.ravel())[1:]
    big = [i + 1 for i in np.argsort(sizes)[::-1][:8] if sizes[i] > 0.02 * mask.sum()]
    boxes = []
    for i in big:
        ys, xs = np.where(lab == i)
        boxes.append([xs.min(), ys.min(), xs.max() + 1, ys.max() + 1, i])
    # 把相互重叠或很近的块并成一顶（帽带、绒球可能分开），再按 x 排出 4 顶
    boxes.sort(key=lambda b: b[0])
    merged = []
    for b in boxes:
        if merged and b[0] < merged[-1][2] + 10:
            m2 = merged[-1]
            merged[-1] = [min(m2[0], b[0]), min(m2[1], b[1]), max(m2[2], b[2]), max(m2[3], b[3]), m2[4]]
        else:
            merged.append(list(b))
    status = 'ok' if len(merged) == 4 else '切出 %d 顶，不是 4 顶' % len(merged)
    if len(merged) != 4:
        summary.append({'id': f[:-4], 'status': status})
        print(f, status)
        continue
    pieces = []
    for b in merged:
        x0, y0, x1, y1 = b[:4]
        pieces.append(img[y0:y1, x0:x1])
    hw = head_width(hero)
    k = WIDTH[item.upper()] * hw / pieces[0].shape[1]
    sheet = Image.new('RGBA', (CELL * 4, CELL), (0, 0, 0, 0))
    ok = k <= 1
    for d, p in enumerate(pieces):
        pim = Image.fromarray((p * 255).astype(np.uint8), 'RGBA')
        # 预乘后缩小，避免透明边发黑
        pre = np.asarray(pim).astype(np.float32) / 255
        pre[..., :3] *= pre[..., 3:4]
        pim2 = Image.fromarray((pre * 255).astype(np.uint8), 'RGBA').resize((max(1, round(pim.width * k)), max(1, round(pim.height * k))), Image.LANCZOS)
        q = np.asarray(pim2).astype(np.float32) / 255
        q[..., :3] = np.where(q[..., 3:4] > 0, np.clip(q[..., :3] / np.maximum(q[..., 3:4], 1e-4), 0, 1), 0)
        pim2 = Image.fromarray((q * 255).astype(np.uint8), 'RGBA')
        if pim2.width > CELL or pim2.height > ANCHOR[1]:
            ok = False
        sheet.alpha_composite(pim2, (d * CELL + ANCHOR[0] - pim2.width // 2, max(0, ANCHOR[1] - pim2.height)))
    out = os.path.join(OUT, '%s_%s_hat.png' % (item, hero))
    if ok:
        sheet.save(out)
    # 检查图：叠在走路四个方向的站立帧上（身体、裤子、上衣、鞋都按游戏层）
    d = os.path.join(ROOT, 'assets/characters', 'protagonist_female' if hero == 'f' else 'protagonist')
    anchors = json.load(open(os.path.join(d, 'anchors.json'), encoding='utf-8'))['walk']
    TOP = 64  # 检查图上方留白，帽子可以高出原格子
    qa = Image.new('RGBA', (96 * 4, 128 + TOP), (210, 220, 205, 255))
    for di, fr in enumerate([0, 4, 8, 12]):
        cell = Image.new('RGBA', (96, 128 + TOP), (0, 0, 0, 0))
        for n in ('body', 'bottom', 'top', 'shoes'):
            cell.alpha_composite(Image.open(os.path.join(d, 'walk_%s.png' % n)).convert('RGBA').crop(((fr % 4) * 96, (fr // 4) * 128, (fr % 4) * 96 + 96, (fr // 4) * 128 + 128)), (0, TOP))
        ax, ay = anchors[fr]
        hat = sheet.crop((di * CELL, 0, di * CELL + CELL, CELL))
        tmp = Image.new('RGBA', cell.size, (0, 0, 0, 0))
        tmp.paste(hat, (int(ax - ANCHOR[0]), int(TOP + ay + HEAD_DEPTH - ANCHOR[1])), hat)
        cell.alpha_composite(tmp)
        qa.alpha_composite(cell, (di * 96, 0))
    qa.save(os.path.join(REP, '%s_%s_hat_%s_qa.png' % (item, hero, ver)))
    summary.append({'id': f[:-4], 'status': status if ok else '需要放大或超出格子', 'scale': round(k, 4), 'head_width': int(hw),
                    'output': os.path.relpath(out, ROOT).replace('\\', '/') if ok else None})
    print(f, summary[-1])
json.dump(summary, open(os.path.join(REP, 'hats_summary.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
