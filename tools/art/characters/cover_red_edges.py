"""新上衣边上露出的红棕旧描边盖掉（2026-11-17 主管：立像袖口有红色杂点）。
身体层里旧衣服的红棕描边（不是皮肤）紧挨着新上衣（上下左右 1 像素内）、新上衣这里透明的：在新上衣层补一个描边灰，
游戏里乘上衣颜色就成深色描边。只动新造型的上衣部件，不碰默认图。

用法：uv run --offline --with pillow python tools/art/characters/cover_red_edges.py <角色目录> <上衣件号> <表名…>
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

OUTLINE = 70


def red_edge(p):
    if p[3] < 120:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    if 0.02 <= h <= 0.12 and v > 0.72:
        return False  # 皮肤
    return (h < 0.08 or h > 0.95) and s > 0.35 and v < 0.75


def main():
    d, pid = Path(sys.argv[1]), sys.argv[2]
    for sheet in sys.argv[3:]:
        tp_path = d / "parts" / f"top_{pid}" / f"{sheet}_top.png"
        if not tp_path.exists():
            continue
        body = Image.open(d / f"{sheet}_body.png").convert("RGBA")
        top = Image.open(tp_path).convert("RGBA")
        bp, tp = body.load(), top.load()
        W, H = top.size
        n = 0
        for _ in range(2):
            add = []
            for y in range(H):
                for x in range(W):
                    if tp[x, y][3] > 0 or not red_edge(bp[x, y]):
                        continue
                    if any(0 <= x + a < W and 0 <= y + b < H and tp[x + a, y + b][3] > 120 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        add.append((x, y))
            for (x, y) in add:
                tp[x, y] = (OUTLINE, OUTLINE, OUTLINE, 255)
            n += len(add)
        # 上衣里三面以上被围住的小洞（露出底下皮肤色的点）：用旁边的上衣灰补上
        for _ in range(2):
            fill = []
            for y in range(1, H - 1):
                for x in range(1, W - 1):
                    if tp[x, y][3] > 0 or bp[x, y][3] < 120:
                        continue
                    nb = [tp[x + a, y + b] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if tp[x + a, y + b][3] > 120]
                    if len(nb) >= 3:
                        g = sorted(q[0] for q in nb)[len(nb) // 2]
                        fill.append((x, y, g))
            for x, y, g in fill:
                tp[x, y] = (g, g, g, 255)
            n += len(fill)
        top.save(tp_path)
        print(sheet, "盖掉红棕边", n)


if __name__ == "__main__":
    main()
