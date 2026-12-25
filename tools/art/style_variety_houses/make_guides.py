# 重画房子用的布局框参考图：浅灰大框 = 整栋（含屋顶）外轮廓范围（占地画布），蓝框 = 唯一大门（高 128、宽 80 成品像素），
# 门脚在画布底边、门中心在冻结门位。按 3 倍放大画，品红底。只给 ChatGPT 定比例用，不进游戏。
# 用法：python -X utf8 tools/art/style_variety_houses/make_guides.py H07 H10 ...（需要 PIL）
import json, os, sys
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
idx = json.load(open(os.path.join(ROOT, 'assets/map_world/style_variety_houses/index.json'), encoding='utf-8'))
files = {f['id']: f for f in idx['houses']}
out_dir = os.path.join(ROOT, 'art_work/style_variety_formal_20261109/houses/guides')
os.makedirs(out_dir, exist_ok=True)
K = 3
for hid in sys.argv[1:]:
    f = files[hid]
    w, h = int(f['canvas_px'][0]), int(f['canvas_px'][1])
    dx, dy = f['door_bottom_px']
    pad = 40
    im = Image.new('RGB', (w * K + pad * 2, h * K + pad * 2), (255, 0, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([pad, pad, pad + w * K, pad + h * K], fill=(225, 225, 225), outline=(90, 90, 90), width=6)
    dw, dh = 80, 128
    d.rectangle([pad + (dx - dw / 2) * K, pad + (dy - dh) * K, pad + (dx + dw / 2) * K, pad + dy * K], fill=(70, 120, 230), outline=(20, 40, 120), width=6)
    p = os.path.join(out_dir, hid + '_guide.png')
    im.save(p)
    print(hid, im.size, p)
