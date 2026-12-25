"""主角睡衣（2026-11-19，docs/gameplay/主角换睡衣.md）：照主角部件分层 §4.1 模板做法——
形状用躺床三张表（lie_edge、lie_in、lie）默认上衣、下装的灰度模板（和身体帧天生对齐），
按 ChatGPT 睡衣设计图（art_work/hero_pajama_20261119/raw/pajama_design_01.png）取的颜色上色，再程序贴特征：
  滚边：上衣袖口、领口、下摆，裤脚——贴着露出来的皮肤那两圈像素换成深色滚边；
  圆点：大而少的浅米色圆点（直径约 4 源像素、间距 9），不贴在描边、滚边、轮廓边上；
  扣子：只在正面（第 0 格，朝下）上衣中线上三颗。
出整色图（游戏里不再染色），放 parts/top_pajama/<表>_top.png、parts/bottom_pajama/<表>_bottom.png。

用法：uv run --offline --with pillow python tools/art/characters/pajama_template.py
"""
import colorsys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SHEETS = ["lie_edge", "lie_in", "lie"]
CELL = 128
# 设计图取色：底色（暗、中、亮）、描边、滚边、圆点、扣子
PALETTE = {
    "protagonist": {"dark": (0x86, 0x98, 0xb4), "mid": (0xae, 0xbb, 0xd0), "light": (0xc4, 0xcf, 0xdc),
                    "line": (0x46, 0x55, 0x72), "pipe": (0x3e, 0x4c, 0x6c), "dot": (0xf6, 0xec, 0xd6), "button": (0x8a, 0x64, 0x44)},
    "protagonist_female": {"dark": (0xde, 0x98, 0xa4), "mid": (0xf6, 0xbc, 0xbe), "light": (0xfc, 0xd2, 0xd0),
                           "line": (0x8c, 0x4e, 0x60), "pipe": (0x7a, 0x40, 0x56), "dot": (0xfc, 0xf2, 0xdc), "button": (0x8a, 0x64, 0x44)},
}
OUTLINE = 100  # 灰度模板里低于这个是描边


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def ramp(pal, t):
    return lerp(pal["dark"], pal["mid"], t * 2) if t < 0.5 else lerp(pal["mid"], pal["light"], (t - 0.5) * 2)


def dot_at(x, y):
    cx, cy = x % CELL, y % CELL
    row = round(cy / 9)
    off = 4.5 if row % 2 else 0.0
    gx = round((cx - off) / 9) * 9 + off
    return (cx - gx) ** 2 + (cy - row * 9) ** 2 <= 2.6


def build(hero: Path, sheet: str, slot: str, pal: dict) -> Image.Image:
    src = Image.open(hero / f"{sheet}_{slot}.png").convert("RGBA")
    body = Image.open(hero / f"{sheet}_body.png").convert("RGBA").load()
    other = Image.open(hero / f"{sheet}_{'bottom' if slot == 'top' else 'top'}.png").convert("RGBA").load()
    W, H = src.size
    # 默认拆层有的衣服留在身体层里（女主角躺床图的上衣大半在身体层，米灰色）：身体层里没被衣裤盖住、
    # 不饱和、中等亮度的像素并进睡衣上衣（米白打底太亮、描边太暗都不算），灰度按身体层亮度换算
    if slot == "top":
        sp0 = src.load()
        for y in range(H):
            for x in range(W):
                if sp0[x, y][3] > 128 or other[x, y][3] > 128 or body[x, y][3] <= 128: continue
                h, sat, v = colorsys.rgb_to_hsv(*(c / 255 for c in body[x, y][:3]))
                if sat < 0.26 and 0.42 <= v <= 0.9:
                    g = round(OUTLINE + (v - 0.42) / 0.48 * (215 - OUTLINE))
                    sp0[x, y] = (g, g, g, 255)
    sp = src.load()
    vals = sorted(sp[x, y][0] for y in range(H) for x in range(W) if sp[x, y][3] > 128 and sp[x, y][0] >= OUTLINE)
    hi = vals[int(len(vals) * 0.95)] if vals else 255
    inside = lambda x, y: 0 <= x < W and 0 <= y < H and sp[x, y][3] > 128

    def skin(x, y):  # 露出来的皮肤（手臂、脚、脖子）
        if not (0 <= x < W and 0 <= y < H) or sp[x, y][3] > 128 or other[x, y][3] > 128 or body[x, y][3] <= 128: return False
        h, sat, v = colorsys.rgb_to_hsv(*(c / 255 for c in body[x, y][:3]))
        return 0.02 <= h <= 0.12 and 0.15 <= sat <= 0.6 and v > 0.6
    out = Image.new("RGBA", src.size)
    op = out.load()
    for y in range(H):
        for x in range(W):
            a = sp[x, y][3]
            if a == 0: continue
            v = sp[x, y][0]
            if v < OUTLINE:
                op[x, y] = pal["line"] + (a,)
                continue
            t = max(0.0, min(1.0, (v - OUTLINE) / max(1, hi - OUTLINE)))
            near_skin = any(skin(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if near_skin:
                op[x, y] = lerp(pal["pipe"], pal["line"], 0.3 * t) + (a,)
                continue
            col = ramp(pal, t)
            edge = not all(inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if not edge and dot_at(x, y):
                col = lerp(pal["dot"], col, 0.25 * (1 - t))
            op[x, y] = col + (a,)
    if slot == "top":  # 正面三颗扣子：第 0 格上衣的中线
        top_rows = [y for y in range(H) if any(sp[x, y][3] > 128 for x in range(CELL))]
        if top_rows:
            y0, y1 = top_rows[0], top_rows[-1]
            for k in (0.3, 0.52, 0.74):
                y = round(y0 + (y1 - y0) * k)
                xs = [x for x in range(CELL) if sp[x, y][3] > 128]
                if not xs: continue
                cx = (xs[0] + xs[-1]) // 2
                for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                    if inside(cx + dx, y + dy): op[cx + dx, y + dy] = pal["button"] + (255,)
    return out


def main():
    for name, pal in PALETTE.items():
        hero = ROOT / "assets" / "characters" / name
        for sheet in SHEETS:
            for slot in ("top", "bottom"):
                im = build(hero, sheet, slot, pal)
                dest = hero / "parts" / f"{slot}_pajama" / f"{sheet}_{slot}.png"
                dest.parent.mkdir(parents=True, exist_ok=True)
                im.save(dest)
                print(dest.relative_to(ROOT))


if __name__ == "__main__":
    main()
