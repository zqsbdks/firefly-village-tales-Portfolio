"""把 4×4 的生成图（每两行是一个方向的 8 帧）重排成每个方向一行 8 格，给 split_work.py 用（2026-11-16 镰刀逐帧版）。

用法：uv run --offline --with pillow python tools/art/characters/regrid.py <生成图> <输出图> [每方向行数=2] [每行格数=4]
"""
import sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
per = int(sys.argv[3]) if len(sys.argv) > 3 else 2
cols = int(sys.argv[4]) if len(sys.argv) > 4 else 4
im = Image.open(src).convert("RGB")
rows = im.height * cols // im.width  # 格子是正方形
s = im.width // cols
n_dir = rows // per
res = Image.new("RGB", (s * cols * per, s * n_dir), (255, 0, 255))
for d in range(n_dir):
    for k in range(per):
        for c in range(cols):
            cell = im.crop((c * s, (d * per + k) * s, (c + 1) * s, (d * per + k + 1) * s))
            res.paste(cell, ((k * cols + c) * s, d * s))
res.save(out)
print(res.size)
