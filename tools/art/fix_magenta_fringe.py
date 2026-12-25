"""去掉品红底去底后留下的一圈品红残边（2026-11-15 界面检查 UI-04，拨草丛近景）。

判断“偏品红”：不透明度 > 8，红 > 120、蓝 > 100，绿 < 红蓝里小的那个 × 0.75。
- 半透明的偏品红像素：直接透明（是去底时没去干净的边）。
- 不透明、挨着透明处（上下左右有不透明度 < 200 的）的偏品红像素：换成 2 格内不偏品红的不透明邻居的平均色；找不到就透明。
- 离透明处远的不透明像素不动（可能是画里本来的粉花）。

用法：uv run --offline --with pillow python -X utf8 tools/art/fix_magenta_fringe.py 图1.png 图2.png ...（原地改写，改前用 git 留底）
"""
import sys

from PIL import Image


def magenta(p):
    r, g, b, a = p
    return a > 8 and r > 120 and b > 100 and g < min(r, b) * 0.75


def fix(path):
    im = Image.open(path).convert("RGBA")
    src = im.load()
    w, h = im.size
    out = im.copy()
    dst = out.load()
    dropped = recolored = 0
    for y in range(h):
        for x in range(w):
            p = src[x, y]
            if not magenta(p):
                continue
            if p[3] < 250:
                dst[x, y] = (0, 0, 0, 0)
                dropped += 1
                continue
            near_clear = any(src[min(w - 1, max(0, x + dx)), min(h - 1, max(0, y + dy))][3] < 200 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if not near_clear:
                continue
            acc = [0, 0, 0]
            n = 0
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    q = src[min(w - 1, max(0, x + dx)), min(h - 1, max(0, y + dy))]
                    if q[3] >= 250 and not magenta(q):
                        acc[0] += q[0]; acc[1] += q[1]; acc[2] += q[2]; n += 1
            if n:
                dst[x, y] = (acc[0] // n, acc[1] // n, acc[2] // n, 255)
                recolored += 1
            else:
                dst[x, y] = (0, 0, 0, 0)
                dropped += 1
    out.save(path)
    print("%s：透明 %d、换色 %d" % (path, dropped, recolored))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        fix(p)
