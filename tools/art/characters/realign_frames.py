"""重画后的动作表逐帧对回原来的位置（2026-11-17 等鱼前臂重画：Codex 整张重画，人物左右差 8～14 像素，钓竿握点会对不上）。
每一格把新、旧的整个人（身体＋衣裤＋鞋＋头发叠起来）轮廓在 ±16 像素里找重合最多的位移，新表这一格所有层一起挪过去。

用法：uv run --offline --with pillow python tools/art/characters/realign_frames.py <角色目录> <表名> <旧层目录>
"""
import sys
from pathlib import Path

from PIL import Image

CELL = 224
LAYERS = ("body", "bottom", "top", "shoes", "hair")


def mask(d, sheet):
    m = Image.new("L", Image.open(d / f"{sheet}_body.png").size)
    for l in LAYERS:
        p = d / f"{sheet}_{l}.png"
        if p.exists():
            a = Image.open(p).convert("RGBA").getchannel("A").point(lambda v: 255 if v > 100 else 0)
            m.paste(255, mask=a)
    return m


def score(a, b, dx, dy):
    pa, pb = a.load(), b.load()
    n = 0
    for y in range(8, CELL - 8, 2):
        for x in range(8, CELL - 8, 2):
            xs, ys = x - dx, y - dy
            if 0 <= xs < CELL and 0 <= ys < CELL and pa[x, y] and pb[xs, ys]:
                n += 1
    return n


def main():
    d, sheet, old_dir = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    mo, mn = mask(old_dir, sheet), mask(d, sheet)
    layers = {l: Image.open(d / f"{sheet}_{l}.png").convert("RGBA") for l in LAYERS if (d / f"{sheet}_{l}.png").exists()}
    W, H = mo.size
    out = {l: Image.new("RGBA", (W, H)) for l in layers}
    for r in range(H // CELL):
        row = []
        for f in range(W // CELL):
            box = (f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)
            a, b = mo.crop(box), mn.crop(box)
            best = max(((dx, dy) for dx in range(-16, 17, 2) for dy in range(-12, 13, 2)), key=lambda t: score(a, b, *t))
            best = max(((best[0] + ex, best[1] + ey) for ex in (-1, 0, 1) for ey in (-1, 0, 1)), key=lambda t: score(a, b, *t))
            for l, im in layers.items():
                out[l].alpha_composite(im.crop(box), (box[0] + best[0], box[1] + best[1]))
            row.append(best)
        print("行", r, row)
    for l, im in out.items():
        # 挪出格子的部分裁掉，免得压到隔壁格
        clean = Image.new("RGBA", (W, H))
        for r in range(H // CELL):
            for f in range(W // CELL):
                box = (f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)
                clean.alpha_composite(im.crop(box), box[:2])
        clean.save(d / f"{sheet}_{l}.png")


if __name__ == "__main__":
    main()
