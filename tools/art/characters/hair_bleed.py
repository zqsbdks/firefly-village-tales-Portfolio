"""换发型后盖住身体层里露出来的旧头发边（2026-11-17 新造型锄地、镰刀等表头发里有棕色碎点）。
身体层里有一些旧头发颜色的像素（拆层时没分到头发层），默认形象被棕发盖着看不出，换黑发后露出来。
做法：身体层里“像旧头发”（偏红棕、饱和、不太亮、不是皮肤）、没被新头发／上衣／下装／眼镜盖住、离新头发 R 像素以内的像素，
在新头发层同一位置补一个像素，颜色取离它最近的新头发像素。

用法：uv run --offline --with pillow python tools/art/characters/hair_bleed.py <角色目录> <件号> <表名…> [--r 6]
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def old_hair(p):
    if p[3] < 120:
        return False
    h, s, v = hsv(p)
    if 0.02 <= h <= 0.12 and 0.12 <= s <= 0.55 and v > 0.7:
        return False  # 皮肤
    return (h <= 0.1 or h >= 0.95) and s > 0.3 and 0.12 < v < 0.68


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    r = int(sys.argv[sys.argv.index("--r") + 1]) if "--r" in sys.argv else 6
    if "--r" in sys.argv:
        args.remove(str(r))
    d, pid = Path(args[0]), args[1]
    for sheet in args[2:]:
        body = Image.open(d / f"{sheet}_body.png").convert("RGBA")
        hp = d / "parts" / f"hair_{pid}" / f"{sheet}_hair.png"
        hair = Image.open(hp).convert("RGBA")
        covers = [hair]
        for slot, lay in (("top", "top"), ("bottom", "bottom"), ("face", "face")):
            for q in (d / "parts").glob(f"{slot}_*/{sheet}_{lay}.png"):
                covers.append(Image.open(q).convert("RGBA"))
        W, H = body.size
        bp, hpx = body.load(), hair.load()
        cps = [c.load() for c in covers]
        hair_pts = {(x, y) for y in range(H) for x in range(W) if hpx[x, y][3] > 160}
        n = 0
        for y in range(H):
            for x in range(W):
                if not old_hair(bp[x, y]) or any(c[x, y][3] > 120 for c in cps):
                    continue
                best = None
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        q = (x + dx, y + dy)
                        if q in hair_pts and (best is None or dx * dx + dy * dy < best[0]):
                            best = (dx * dx + dy * dy, q)
                if best:
                    c = hpx[best[1]]
                    hpx[x, y] = (c[0], c[1], c[2], 255)
                    n += 1
        # 新头发层里的小洞（生成图头发高光被分到别的层、或对位留下的缝）：上下左右至少三边 2 像素内都是头发的空位，用最近的头发色填上
        m = 0
        for _ in range(2):
            alpha = {(x, y) for y in range(H) for x in range(W) if hpx[x, y][3] > 160}
            for y in range(H):
                for x in range(W):
                    if (x, y) in alpha:
                        continue
                    hits = []
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        for k in (1, 2):
                            q = (x + dx * k, y + dy * k)
                            if q in alpha:
                                hits.append(q)
                                break
                    if len(hits) >= 3:
                        c = hpx[hits[0]]
                        hpx[x, y] = (c[0], c[1], c[2], 255)
                        m += 1
        hair.save(hp)
        print(sheet, "补了", n, "个旧头发边，", m, "个洞")


if __name__ == "__main__":
    main()
