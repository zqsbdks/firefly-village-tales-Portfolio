"""校准 tool_swing.json 里每帧的手心点（2026-11-16 主管：工具握点要落在手上）：在给的大概位置附近 r 源像素内，
找身体层里的皮肤色像素（拳头），取离大概位置最近的一团的中心。两只手挨着时取两只拳头合起来的中心。

用法：uv run --offline --with pillow python tools/art/characters/hand_points.py <角色目录> <工具> <方向=行号> <x,y x,y ...> [r=14]
打印校准后的点（JSON）。
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

CELL = 224


def skin(p):
    if p[3] < 160:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return 0.02 <= h <= 0.12 and 0.12 <= s <= 0.55 and v > 0.75


def main():
    hero, tool, row = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
    pts = [tuple(float(v) for v in a.split(",")) for a in sys.argv[4:] if "," in a]
    r = int(sys.argv[-1]) if "," not in sys.argv[-1] else 14
    body = Image.open(hero / f"work_{tool}_body.png").convert("RGBA")
    out = []
    for f, (x0, y0) in enumerate(pts):
        cell = body.crop((f * CELL, row * CELL, (f + 1) * CELL, (row + 1) * CELL))
        px = cell.load()
        got = [(x, y) for y in range(int(y0) - r, int(y0) + r + 1) for x in range(int(x0) - r, int(x0) + r + 1)
               if 0 <= x < CELL and 0 <= y < CELL and (x - x0) ** 2 + (y - y0) ** 2 <= r * r and skin(px[x, y])]
        if not got:
            out.append([x0, y0])
            continue
        cx = sum(x for x, _ in got) / len(got)
        cy = sum(y for _, y in got) / len(got)
        out.append([round(cx), round(cy)])
    print(json.dumps(out))


if __name__ == "__main__":
    main()
