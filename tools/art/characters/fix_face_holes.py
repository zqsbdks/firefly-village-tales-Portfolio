"""补回动作表脸上的透明洞（2026-11-19，等鱼）。
11-17 等鱼按“头部范围浅色不进衣服层”重拆后，眼白、牙、嘴、脸颊高光既没进衣服层也没留在身体层，
默认形象合成后是透明洞（透出地面），换新造型时 cloth_template.py 封口又把洞补成衣服色（绿嘴）。
本脚本：每格把五层叠起来，从格子边缘泛洪找外部透明，剩下被人物围住的透明像素就是洞；
在原图（ChatGPT/Codex 出图，品红底，排法和游戏表一样；原图分几张出的先拼成一张）同一格里按人物外框估缩放和位移、再小范围微调到颜色最接近，
洞里对应的原图像素不是品红底的，原样补进身体层。只补头部（头发下沿往下 14 像素以内），身体其它缝隙不动。

用法：uv run --offline --with pillow python tools/art/characters/fix_face_holes.py <角色目录> <表名> <原图.png>
"""
import sys
from pathlib import Path

from PIL import Image

CELL = 224
LAYERS = ("body", "bottom", "top", "shoes", "hair")


def is_key(p):
    return p[0] - p[1] > 50 and p[2] - p[1] > 50  # 品红底和它的抗锯齿边（偏紫）


def main():
    d, sheet, raw_path = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
    ims = {l: Image.open(d / f"{sheet}_{l}.png").convert("RGBA") for l in LAYERS}
    comp = Image.new("RGBA", ims["body"].size)
    for l in LAYERS:
        comp.alpha_composite(ims[l])
    raw = Image.open(raw_path).convert("RGB")
    cols, rows = comp.width // CELL, comp.height // CELL  # 原图和游戏表同样排法（列×行），格子不必是正方形
    rcx, rcy = raw.width / cols, raw.height / rows
    cp, bp, hp = comp.load(), ims["body"].load(), ims["hair"].load()
    total = 0
    for r in range(rows):
        for f in range(cols):
            x0, y0 = f * CELL, r * CELL
            # 外部透明：从格子边缘泛洪
            outside, todo = set(), [(x0 + x, y0 + y) for x in range(CELL) for y in (0, CELL - 1)] + [(x0 + x, y0 + y) for x in (0, CELL - 1) for y in range(CELL)]
            todo = [q for q in todo if cp[q][3] <= 100]
            outside.update(todo)
            while todo:
                x, y = todo.pop()
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if x0 <= q[0] < x0 + CELL and y0 <= q[1] < y0 + CELL and q not in outside and cp[q][3] <= 100:
                        outside.add(q)
                        todo.append(q)
            hair_rows = [y for y in range(y0, y0 + CELL) if any(hp[x, y][3] > 100 for x in range(x0, x0 + CELL))]
            if not hair_rows:
                continue
            floor = max(hair_rows) + 14
            holes = [(x, y) for y in range(y0, min(floor, y0 + CELL)) for x in range(x0, x0 + CELL) if cp[x, y][3] <= 100 and (x, y) not in outside]
            if not holes:
                continue
            # 原图这一格的人物外框
            rcell = raw.crop((round(f * rcx), round(r * rcy), round((f + 1) * rcx), round((r + 1) * rcy)))
            rp = rcell.load()
            m = Image.new("L", rcell.size)
            mp = m.load()
            for y in range(rcell.height):
                for x in range(rcell.width):
                    mp[x, y] = 0 if is_key(rp[x, y]) else 255
            rb = m.getbbox()
            gb = comp.crop((x0, y0, x0 + CELL, y0 + CELL)).getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()
            s0 = (gb[3] - gb[1]) / (rb[3] - rb[1])
            # 微调：缩放 ±3%、位移 ±4，按人物不透明像素颜色差最小
            samples = [(x, y) for y in range(y0 + gb[1], y0 + gb[3], 3) for x in range(x0 + gb[0], x0 + gb[2], 3) if cp[x, y][3] > 200]
            best = None
            for ds in (-0.03, -0.015, 0, 0.015, 0.03):
                s = s0 * (1 + ds)
                for dx in range(-4, 5):
                    for dy in range(-4, 5):
                        ox = rb[0] - (gb[0] + dx) / s
                        oy = rb[3] - (gb[3] + dy) / s
                        err = 0
                        for (x, y) in samples:
                            u, v = int(ox + (x - x0) / s), int(oy + (y - y0) / s)
                            if 0 <= u < rcell.width and 0 <= v < rcell.height:
                                q, c = rp[u, v], cp[x, y]
                                err += abs(q[0] - c[0]) + abs(q[1] - c[1]) + abs(q[2] - c[2])
                            else:
                                err += 600
                        if best is None or err < best[0]:
                            best = (err, s, ox, oy)
            _, s, ox, oy = best
            n = 0
            for (x, y) in holes:
                u, v = int(ox + (x - x0 + 0.5) / s), int(oy + (y - y0 + 0.5) / s)
                if 0 <= u < rcell.width and 0 <= v < rcell.height and not is_key(rp[u, v]):
                    bp[x, y] = rp[u, v] + (255,)
                    n += 1
            total += n
            print(f"格 {r}.{f}：洞 {len(holes)} 补 {n}，缩放 {s:.3f}，平均色差 {best[0] / max(1, len(samples)) / 3:.1f}")
    ims["body"].save(d / f"{sheet}_body.png")
    print("共补", total)


if __name__ == "__main__":
    main()
