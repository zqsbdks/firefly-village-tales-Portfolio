import json, math
from PIL import Image
V = 'assets/items/tool/views/'
KINDS = ['bamboo', 'wa', 'glass', 'carbon']


def info(name):
    im = Image.open(V + name + '.png'); a = im.getchannel('A'); W, H = im.size
    pts = [(x, y) for y in range(H) for x in range(W) if a.getpixel((x, y)) > 128]
    gy = H - 3 - round(H * 0.08)
    xs = [x for x in range(W) if a.getpixel((x, gy)) > 128]
    # 握把中线取最左一段（渔轮在右边，别算进去）
    run = [xs[0]]
    for x in xs[1:]:
        if x == run[-1] + 1: run.append(x)
        else: break
    grip = [round(sum(run) / len(run), 1), gy]
    if 'straight' in name:
        top = min(y for _, y in pts)
        tx = [x for x, y in pts if y <= top + 1]
        tip = [round(sum(tx) / len(tx), 1), top]
    else:
        tip = list(max(pts, key=lambda q: q[0] * 3 + q[1]))
    return {"sprite": "res://" + V + name + ".png", "grip": grip, "tip_angle": -90, "scale": 1.0, "tip": tip}, H


views = {}
h0 = None
for k in KINDS:
    for kind in ['straight', 'bent']:
        v, h = info(f'rod_{k}_{kind}')
        views[f'{kind}_{k}'] = v
        if h0 is None: h0 = h
scale = round(27.0 / h0, 4)

CAST_E = [60, 150, 35, 20]
WAIT_E = [20, 78, 38, 30]
WAIT_V = ['straight', 'straight', 'bent', 'bent']


def screen(face, e):
    r = math.radians(e)
    if face == 'right': return -e, 1.0
    if face == 'left': return e - 180, 1.0
    if face == 'down':
        # 朝镜头伸：从手里斜向画面下方、偏右一点（不挡脸），透视缩短但至少七成长
        v = (0.45, 0.9 * math.cos(r) - 0.75 * math.sin(r))
        ext = max(0.7, min(1.0, math.hypot(*v)))
    else:
        # 背对镜头：竿从右肩斜向前（画面上方偏右）伸出去，竿尖在头顶前方
        v = (0.6, -0.55 * math.cos(r) - math.sin(r))
        ext = max(0.85, min(1.0, math.hypot(*v)))
    return round(math.degrees(math.atan2(v[1], v[0])), 1), round(ext, 3)


HANDS = {
    'fishcast': {'down': [[110, 159], [100, 138], [123, 137], [114, 157]], 'up': [[129, 140], [131, 133], [134, 135], [133, 151]],
                 'left': [[99, 154], [100, 126], [90, 133], [96, 154]], 'right': [[126, 153], [114, 126], [136, 130], [128, 150]]},
    'fishwait': {'down': [[119, 163], [121, 148], [126, 156], [123, 156]], 'up': [[105, 155], [132, 142], [134, 152], [134, 155]],
                 'left': [[85, 158], [87, 146], [87, 147], [89, 151]], 'right': [[128, 157], [130, 143], [133, 148], [133, 147]]},
}
rows = {}
for sheet, es in (('fishcast', CAST_E), ('fishwait', WAIT_E)):
    for face in ('down', 'up', 'left', 'right'):
        keys = []
        for i, e in enumerate(es):
            a, x = screen(face, e)
            view = WAIT_V[i] if sheet == 'fishwait' else 'straight'
            if face in ('down', 'up'): view = 'straight'
            keys.append([a, x, a, x, view, view])
        rows[f'{sheet}/{face}'] = {"hand": HANDS[sheet][face], "keys": keys, "flip": face == 'left', "hand_box": 16,
                                   "behind": False}
p = 'assets/characters/protagonist/tool_swing.json'
d = json.load(open(p, encoding='utf-8'))
d['rod'] = {"sprite": views['straight_bamboo']['sprite'], "grip": views['straight_bamboo']['grip'], "tip_angle": -90,
            "length": h0, "scale": scale, "views": views, "rows": rows}
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(scale, views['straight_bamboo'], views['bent_carbon'])
