"""女主角挥动数据（2026-11-17）：照男主角 tool_swing.json 抄一份，只把每帧手心点换成女主角这一帧身体图上的拳头中心
（以男主角的手心为起点、在附近 R 像素里找皮肤色、没被上衣下装盖住的像素，取离起点最近的一团的中心）。

用法：uv run --offline --with pillow python tools/art/characters/female_swing.py [R=14]
  读 assets/characters/protagonist/tool_swing.json，写 assets/characters/protagonist_female/tool_swing.json；打印每处移动了多少。
"""
import colorsys
import copy
import json
import sys
from pathlib import Path

from PIL import Image

CELL = 224
M = Path("assets/characters/protagonist")
F = Path("assets/characters/protagonist_female")
ROWS = {"down": 0, "up": 1, "left": 2, "right": 3}
# 每把工具用哪张身体表（女主角）
SHEET = {"hoe": "work_hoe", "pickaxe": "work_pickaxe", "axe": "work_axe", "net": "work_net", "scythe": "work_scythe",
         "watering_can": "work_watering_can"}


def skin(p):
    if p[3] < 150:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return 0.02 <= h <= 0.12 and 0.12 <= s <= 0.55 and v > 0.75


def fist(sheet, row, frame, x0, y0, r):
    body = Image.open(F / f"{sheet}_body.png").convert("RGBA")
    top = Image.open(F / f"{sheet}_top.png").convert("RGBA") if (F / f"{sheet}_top.png").exists() else None
    pts = []
    for y in range(int(y0) - r, int(y0) + r + 1):
        for x in range(int(x0) - r, int(x0) + r + 1):
            if not (0 <= x < CELL and 0 <= y < CELL):
                continue
            q = (frame * CELL + x, row * CELL + y)
            if skin(body.getpixel(q)) and (top is None or top.getpixel(q)[3] < 128):
                pts.append((x, y))
    if not pts:
        return [x0, y0]
    # 离起点最近的那一团：从最近的点往外扩
    start = min(pts, key=lambda q: (q[0] - x0) ** 2 + (q[1] - y0) ** 2)
    s = set(pts)
    blob, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n in s and n not in blob:
                blob.add(n)
                todo.append(n)
    return [round(sum(x for x, _ in blob) / len(blob)), round(sum(y for _, y in blob) / len(blob))]


def main():
    r = int(sys.argv[1]) if len(sys.argv) > 1 else 14
    src = json.loads((M / "tool_swing.json").read_text(encoding="utf-8"))
    out = copy.deepcopy(src)
    for tool, sw in out.items():
        for key, row in sw.get("rows", {}).items():
            if "/" in key:
                sheet, face = key.split("/")
            else:
                sheet, face = SHEET.get(tool), key
            if sheet is None or not (F / f"{sheet}_body.png").exists():
                continue
            new = []
            for f, h in enumerate(row.get("hand", [])):
                n = fist(sheet, ROWS[face], f, h[0], h[1], r)
                new.append(n)
                d = ((n[0] - h[0]) ** 2 + (n[1] - h[1]) ** 2) ** 0.5
                if d > 8:
                    print(f"{tool} {key} 第{f}帧 手心移了 {d:.0f} 像素 {h} -> {n}")
            row["hand"] = new
    (F / "tool_swing.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print("ok")


if __name__ == "__main__":
    main()
