# 钓鱼动作图量竿尖（2026-11-11）：tools/art/fishing/slice_fishing.gd 切好 assets/characters/<主角>/fishcast_<层>.png、fishwait_<层>.png 以后跑。
# 每格（224×224）把四层叠成整个人的剪影，开运算（半径 2.5 像素的圆）去掉细长的竹竿和线轮杆，剩下的是身体；
# 身体层（竿子在这一层）里离身体最远的那一点就是竿尖。按颜色找竿子不稳（每帧竿子颜色深浅不一，头发、脸也是浅棕），按形状找。
# 写进同目录 anchors.json 的 fishcast_tip、fishwait_tip（16 个 [x, y]，格内源像素，ui/clear_farm/prop.gd 的 rod_tip 用），
# 出预览 reports/fishing_polish_20261111/切图预览_<主角>_<图>.png（竿尖红点、脚底线蓝线）。
# 用法：uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/fishing/rod_tips.py
import json
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
CELL = 224
FOOT = 28
LAYERS = ["body", "top", "bottom", "shoes"]
DISK = 2.5


def disk(r):
    n = int(np.ceil(r))
    y, x = np.mgrid[-n:n + 1, -n:n + 1]
    return x * x + y * y <= r * r + 0.01


def tips_of(hero, kind):
    d = os.path.join(ROOT, "assets", "characters", hero)
    imgs = {l: np.asarray(Image.open(os.path.join(d, "%s_%s.png" % (kind, l))).convert("RGBA")) for l in LAYERS}
    alpha = np.max(np.stack([imgs[l][..., 3] for l in LAYERS]), axis=0) > 128
    body_a = imgs["body"][..., 3] > 128
    tips = []
    for i in range(16):
        r, c = i // 4, i % 4
        sl = (slice(r * CELL, (r + 1) * CELL), slice(c * CELL, (c + 1) * CELL))
        a = alpha[sl]
        core = ndimage.binary_opening(a, structure=disk(DISK))
        lab, n = ndimage.label(core)
        if n > 1:  # 只留最大的一块（人），开运算后零星剩下的竿子碎段不算身体
            sizes = ndimage.sum(core, lab, range(1, n + 1))
            core = lab == (int(np.argmax(sizes)) + 1)
        dist = ndimage.distance_transform_edt(~core)
        cand = body_a[sl] & a
        dist = np.where(cand, dist, -1)
        y, x = np.unravel_index(int(np.argmax(dist)), dist.shape)
        tips.append([int(x), int(y)])
    return tips, imgs


def main():
    out_dir = os.path.join(ROOT, "reports", "fishing_polish_20261111")
    os.makedirs(out_dir, exist_ok=True)
    for hero in ["protagonist", "protagonist_female"]:
        path = os.path.join(ROOT, "assets", "characters", hero, "anchors.json")
        doc = json.load(open(path, encoding="utf-8"))
        for kind in ["fishcast", "fishwait"]:
            tips, imgs = tips_of(hero, kind)
            doc[kind + "_tip"] = tips
            sheet = Image.new("RGBA", (CELL * 4, CELL * 4), (237, 242, 230, 255))
            for l in ["body", "bottom", "top", "shoes"]:
                im = imgs[l].astype(np.float32)
                if l != "body":  # 衣服层是灰度明暗：预览按游戏默认颜色上色
                    tint = {"top": (238, 229, 207), "bottom": (62, 79, 120), "shoes": (106, 74, 47)}[l]
                    im[..., :3] = im[..., :3] * np.array(tint) / 255.0
                sheet.alpha_composite(Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), "RGBA"))
            dr = ImageDraw.Draw(sheet)
            for i, (x, y) in enumerate(tips):
                ox, oy = (i % 4) * CELL, (i // 4) * CELL
                dr.line([(ox, oy + CELL - FOOT), (ox + CELL, oy + CELL - FOOT)], fill=(150, 150, 230, 255))
                dr.ellipse([ox + x - 3, oy + y - 3, ox + x + 3, oy + y + 3], fill=(255, 0, 0, 255))
            sheet.convert("RGB").save(os.path.join(out_dir, "切图预览_%s_%s.png" % (hero, kind)))
            print(hero, kind, tips)
        with open(path, "w", encoding="utf-8") as fp:
            json.dump(doc, fp, ensure_ascii=False, indent=" ")


main()
