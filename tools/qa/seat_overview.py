"""坐卧总览（2026-11-16 用户：游戏里有很多椅子跟床，换成别的椅子和床还有这个效果吗？）：
把 config/seats.json 里所有坐椅子类（pose chair）和床（pose lie）用同一个人每个方向坐一遍、躺一遍，排成一张大图，
并量出对不上的地方写成清单（脚悬空、脚插进地里、头不在床上、被子比床窄）。

对位和游戏里一样（ui/clear_farm/npc_sprite.gd）：
- 坐：坐椅子的姿势图 chair.png（0 朝下、1 朝上、2 侧面，侧面按 side_faces 翻），对位点 chair_anchors.json 的 seat（屁股底边）对到座位的坐点；
  有前挡的（朝上的靠背、扶手）把家具图那几块再画在人上面。没有 chair.png 的人退回 pose.png 的矮坐姿。
- 躺（2026-11-16 主管更正，照星露谷）：床 → 人（pose.png 第 3 格，躺床的新图 lie.png 到了用它）→ 这张床自己的被子：
  美术画的“有人躺着的被子” <床图>_quilt.png（双人床 _quilt_l / _quilt_r / _quilt_lr）有就整张盖上，没有就切床图里被子那块（座位表 front）。
- 家具图、人物图都是 1 源像素 = 0.25 世界单位，直接按源像素拼。

用法：uv run --offline --with pillow python -X utf8 tools/qa/seat_overview.py [人物编号=kuno_saku] [输出目录=reports/seat_overview_20261116]
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

WHO = sys.argv[1] if len(sys.argv) > 1 else 'kuno_saku'
OUT = sys.argv[2] if len(sys.argv) > 2 else 'reports/seat_overview_20261116'
FAM = json.load(open('config/seats.json', encoding='utf-8'))['families']
POSE_A = json.load(open('assets/characters/pose_anchors.json', encoding='utf-8')).get(WHO, {})
CHAIR_A = json.load(open('assets/characters/chair_anchors.json', encoding='utf-8')).get(WHO, {})
LIE_PATH = 'assets/characters/lie_anchors.json'
LIE_A = json.load(open(LIE_PATH, encoding='utf-8')).get(WHO, {}) if os.path.exists(LIE_PATH) else {}
DIR = 'assets/characters/%s/' % WHO
POSE = Image.open(DIR + 'pose.png').convert('RGBA')
CHAIR = Image.open(DIR + 'chair.png').convert('RGBA') if os.path.exists(DIR + 'chair.png') else None
LIE = Image.open(DIR + 'lie.png').convert('RGBA') if os.path.exists(DIR + 'lie.png') else None
FONT = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 13)
SMALL = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 11)
CELL = (96, 128)
TOL_FLOAT, TOL_SINK = 6, 3   # 脚比家具脚底线高出多少算悬空、低多少算插进地里（源像素）


def cell(sheet, i):
    return sheet.crop((i * CELL[0], 0, i * CELL[0] + CELL[0], CELL[1]))


def face_of(spec, d, seat):
    f = seat.get('face', spec['face'])
    if f == 'dir':
        return d
    if f == 'any':
        return 'down'
    return f


def sit_art(face):
    """[人那一格, 对位点 (x, y), 脚底行或 None, 用的哪张图]"""
    slot = {'down': 0, 'up': 1}.get(face, 2)
    if CHAIR is not None and CHAIR_A:
        im = cell(CHAIR, slot)
        sx, sy = CHAIR_A['seat']
        feet = CHAIR_A.get('feet', 126)
        if slot == 2 and face != CHAIR_A.get('side_faces', 'right'):
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
            sx = 95 - sx
        return im, (sx, sy), (feet if slot != 1 else None), 'chair.png'
    key = ['chair_down', 'chair_up', 'chair_side'][slot]
    a = POSE_A.get(key, {})
    im = cell(POSE, slot)
    sx, sy = a.get('seat', [48, 105])
    if slot == 2 and face != a.get('faces', 'right'):
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
        sx = 95 - sx
    return im, (sx, sy), None, 'pose.png（矮坐姿）'


def compose(fam, spec, d, entry):
    furn = Image.open(entry['art'].replace('res://', '')).convert('RGBA')
    w, h = furn.size
    pad_x, pad_top, pad_bot = 40, 70, 16
    cv = Image.new('RGBA', (w + pad_x * 2, h + pad_top + pad_bot), (214, 176, 118, 255))
    fx, fy = pad_x, pad_top
    cv.alpha_composite(furn, (fx, fy))
    notes = []
    over = []
    for seat in entry['seats']:
        sx_, sy_ = seat['at']
        if spec['pose'] == 'lie':
            if LIE is not None and LIE_A.get('lie'):
                im, (ax, ay) = cell(LIE, 0), LIE_A['lie']['head']
            else:
                im, (ax, ay) = cell(POSE, 3), POSE_A.get('lie', {}).get('head', [48, 64])
            cv.alpha_composite(im, (fx + sx_ - ax, fy + sy_ - ay))
            if d in ('left', 'right'):
                notes.append('横放的床：人还是竖着躺（要横躺姿势）')
            continue
        face = face_of(spec, d, seat)
        im, (ax, ay), feet, used = sit_art(face)
        cv.alpha_composite(im, (fx + sx_ - ax, fy + sy_ - ay))
        if used.startswith('pose'):
            notes.append('没有坐椅子的图，用矮坐姿')
        if feet is not None:
            gap = h - (sy_ + feet - ay)   # 家具脚底线（图底）比脚底低多少：正数是脚悬空
            if gap > TOL_FLOAT:
                notes.append('脚悬空 %d 像素' % gap)
            elif gap < -TOL_SINK:
                notes.append('脚低于家具脚底 %d 像素' % -gap)
    base = entry['art'].replace('res://', '')[:-4]
    n = len(entry['seats'])
    quilt = None
    for q in (['_quilt_lr'] if n >= 2 else ['_quilt_l', '_quilt']):
        if spec['pose'] == 'lie' and os.path.exists(base + q + '.png'):
            quilt = Image.open(base + q + '.png').convert('RGBA')
            break
    if quilt is not None:
        cv.alpha_composite(quilt, (fx, fy))
    else:
        if spec['pose'] == 'lie':
            notes.append('还没有这张床的“有人躺着的被子”图，用床图里的被子')
        for f in entry['front']:
            x, y, fw, fh = f
            cv.alpha_composite(furn.crop((x, y, x + fw, y + fh)), (fx + x, fy + y))
    if spec['pose'] == 'lie' and entry['front']:
        fw = max(f[0] + f[2] for f in entry['front']) - min(f[0] for f in entry['front'])
        if fw < w - 8:
            notes.append('被子比床窄（%d / %d）' % (fw, w))
    dr = ImageDraw.Draw(cv)
    dr.line([(fx - 6, fy + h - 1), (fx + w + 6, fy + h - 1)], fill=(200, 40, 40, 255))
    return cv, notes


def main():
    os.makedirs(OUT, exist_ok=True)
    tiles = []
    for fam, spec in FAM.items():
        if spec['pose'] not in ('chair', 'lie'):
            continue
        for d, entry in spec['dirs'].items():
            im, notes = compose(fam, spec, d, entry)
            tiles.append(('%s · %s' % (fam, d), spec['pose'], im, notes))
    tiles.sort(key=lambda t: t[0])
    report = []
    for pose, title, cols in (('chair', '坐', 8), ('lie', '躺', 4)):
        page = [t for t in tiles if t[1] == pose]
        S = 2
        col_w = max(t[2].size[0] for t in page) * S + 20
        rows = [page[i:i + cols] for i in range(0, len(page), cols)]
        heights = [max(t[2].size[1] for t in r) * S + 70 for r in rows]
        sheet = Image.new('RGB', (col_w * cols, sum(heights) + 50), (60, 62, 70))
        dr = ImageDraw.Draw(sheet)
        dr.text((10, 10), '%s：%s（坐：%s；躺：%s）  红线 = 家具脚底线' % (title, WHO, 'chair.png 新坐姿' if CHAIR is not None else 'pose.png 矮坐姿', 'lie.png 新躺姿' if LIE is not None else 'pose.png 第 3 格'), fill=(255, 255, 255), font=FONT)
        y = 50
        for r, hgt in zip(rows, heights):
            for c, (name, _pose, im, notes) in enumerate(r):
                big = im.resize((im.size[0] * S, im.size[1] * S), Image.NEAREST)
                x = c * col_w + 10
                sheet.paste(big, (x, y + 20))
                dr.text((x, y + 2), name, fill=(255, 255, 255), font=FONT)
                for k, n in enumerate(dict.fromkeys(notes)):
                    dr.text((x, y + 22 + big.size[1] + k * 14), n, fill=(255, 210, 90), font=SMALL)
                if notes:
                    report.append('%s：%s' % (name, '；'.join(dict.fromkeys(notes))))
            y += hgt
        path = os.path.join(OUT, '%s_%s.png' % (title, WHO))
        sheet.save(path)
        print('总览图', path, sheet.size, '格数', len(page))
    with open(os.path.join(OUT, '自动量出的问题_%s.txt' % WHO), 'w', encoding='utf-8') as f:
        f.write('\n'.join(report) + '\n')
    print('\n'.join(report))


main()
