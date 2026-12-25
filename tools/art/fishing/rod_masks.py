# 钓鱼动作图拆竿子遮罩（2026-11-12，钓鱼重做第 2 步第 5 项“地图上看得出装了什么”：四根竿按竿换颜色）。
# 照 rod_tips.py 的办法：每格（224×224）把四层叠成剪影，开运算去掉细长的竿子，剩下最大的一块是人（半径 4.5：竿身比 rod_tips.py
# 量竿尖时的 2.5 粗，2.5 只去得掉竿尖那一小段；4.5 整根竿去掉、手臂和头发还留着，预览里核对过）；
# 身体层（竿子在这一层）里不在人身上（人往外扩 1 像素）、而且连着竿尖（anchors.json 的 fishcast_tip、fishwait_tip）的那一片就是竿子。
# 存成灰度（按亮度，每帧最亮处为白），透明度照原图：assets/characters/<主角>/fishcast_rod.png、fishwait_rod.png，
# ui/clear_farm/prop.gd 画钓鱼动作时叠在身体层上，乘这根竿的颜色。另出预览 .test_runs/rod_masks/<主角>_<图>.png（四种颜色各一排）。
# 切完 slice_fishing.gd、跑完 rod_tips.py 以后跑：
# uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8 tools/art/fishing/rod_masks.py
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
CELL = 224
LAYERS = ["body", "top", "bottom", "shoes"]
DISK = 4.5
PREVIEW_COLORS = [(217, 178, 90), (155, 42, 34), (233, 241, 244), (60, 64, 70)]  # 竹竿、和竿、玻璃钢竿、碳素竿（同 farm.gd 的 ROD_COLORS）


def disk(r):
    n = int(np.ceil(r))
    y, x = np.mgrid[-n:n + 1, -n:n + 1]
    return x * x + y * y <= r * r + 0.01


def mask_of(hero, kind):
    d = os.path.join(ROOT, "assets", "characters", hero)
    imgs = {l: np.asarray(Image.open(os.path.join(d, "%s_%s.png" % (kind, l))).convert("RGBA")) for l in LAYERS}
    tips = json.load(open(os.path.join(d, "anchors.json"), encoding="utf-8"))[kind + "_tip"]
    body = imgs["body"]
    out = np.zeros(body.shape, dtype=np.float32)
    alpha = np.max(np.stack([imgs[l][..., 3] for l in LAYERS]), axis=0) > 128
    found = 0
    for i in range(16):
        r, c = i // 4, i % 4
        sl = (slice(r * CELL, (r + 1) * CELL), slice(c * CELL, (c + 1) * CELL))
        core = ndimage.binary_opening(alpha[sl], structure=disk(DISK))
        lab, n = ndimage.label(core)
        if n > 1:
            sizes = ndimage.sum(core, lab, range(1, n + 1))
            core = lab == (int(np.argmax(sizes)) + 1)
        core = ndimage.binary_dilation(core, iterations=1)
        cand = (body[sl][..., 3] > 128) & ~core
        lab, n = ndimage.label(cand, structure=np.ones((3, 3)))
        if n == 0:
            continue
        tx, ty = int(tips[i][0]), int(tips[i][1])
        pick = lab[min(max(ty, 0), CELL - 1), min(max(tx, 0), CELL - 1)]
        if pick == 0:  # 竿尖正好落在边上：取离竿尖最近的那一片
            ys, xs = np.nonzero(lab)
            k = int(np.argmin((xs - tx) ** 2 + (ys - ty) ** 2))
            if (xs[k] - tx) ** 2 + (ys[k] - ty) ** 2 > 16:
                continue
            pick = lab[ys[k], xs[k]]
        rod = lab == pick
        rod = ndimage.binary_dilation(rod, iterations=1) & (body[sl][..., 3] > 0) & ~core  # 带上半透明的边
        rgb = body[sl][..., :3].astype(np.float32)
        lum = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
        top = max(1.0, float(lum[rod].max()))
        cell = out[sl]
        cell[rod, 0] = cell[rod, 1] = cell[rod, 2] = np.clip(lum[rod] / top * 255.0, 0, 255)
        cell[rod, 3] = body[sl][..., 3][rod]
        found += 1
    return out, imgs, found


def main():
    pre = os.path.join(ROOT, ".test_runs", "rod_masks")
    os.makedirs(pre, exist_ok=True)
    for hero in ["protagonist", "protagonist_female"]:
        for kind in ["fishcast", "fishwait"]:
            mask, imgs, found = mask_of(hero, kind)
            Image.fromarray(mask.astype(np.uint8), "RGBA").save(os.path.join(ROOT, "assets", "characters", hero, "%s_rod.png" % kind))
            # 预览：每种颜色一张整图（4×4），缩一半横着排
            sheets = []
            for color in PREVIEW_COLORS:
                sheet = Image.new("RGBA", (CELL * 4, CELL * 4), (237, 242, 230, 255))
                for l in ["body", "bottom", "top", "shoes"]:
                    sheet.alpha_composite(Image.fromarray(imgs[l]))
                tinted = mask.copy()
                tinted[..., :3] = tinted[..., :3] * np.array(color, dtype=np.float32) / 255.0
                sheet.alpha_composite(Image.fromarray(np.clip(tinted, 0, 255).astype(np.uint8), "RGBA"))
                sheets.append(sheet.resize((CELL * 2, CELL * 2)))
            row = Image.new("RGBA", (CELL * 2 * 4, CELL * 2))
            for k, s in enumerate(sheets):
                row.paste(s, (k * CELL * 2, 0))
            row.convert("RGB").save(os.path.join(pre, "%s_%s.png" % (hero, kind)))
            print(hero, kind, "找到竿子的格数", found)


if __name__ == "__main__":
    main()
