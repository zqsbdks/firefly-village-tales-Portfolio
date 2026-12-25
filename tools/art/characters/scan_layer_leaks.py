"""主角动作表残留扫描（2026-11-19）：
  洞：默认五层叠起来后，被人物围住的透明像素（头发下沿往下 14 像素以内，即脸上的眼白、嘴等丢了）；
  漏：新造型（parts 里 02 号衣裤）下，身体层露出来、低饱和偏亮（白衬衫色，饱和度 < 0.15、亮度 > 0.6）、
      离新上衣 3 像素以内、至少 6 像素连成一块、四周不是一圈皮肤（排除眼白、牙）的地方（换绿卫衣后看得见的白袖子）。
格子大小按表自动认：224（动作表）、128（坐卧）、96×128（走路类）。

用法：uv run --offline --with pillow python tools/art/characters/scan_layer_leaks.py <角色目录> [表名…]
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

LAYERS = ("body", "bottom", "top", "shoes", "hair")


def cell_size(sheet, W, H):
    if sheet.startswith(("walk", "run", "carry", "stash")) and W % 96 == 0 and H % 128 == 0 and (W // 96) * 96 == W and H // 128 <= 4:
        return 96, 128
    for c in (224, 128):
        if W % c == 0 and H % c == 0:
            return c, c
    return 96, 128


def load(p):
    return Image.open(p).convert("RGBA") if p.exists() else None


def floors(hair, W, H, cw, ch):
    hp = hair.load()
    out = {}
    for r in range(H // ch):
        for f in range(W // cw):
            rows = [y for y in range(r * ch, (r + 1) * ch) if any(hp[x, y][3] > 100 for x in range(f * cw, (f + 1) * cw))]
            out[(f, r)] = max(rows) if rows else None
    return out


def holes(d, sheet):
    ims = [load(d / f"{sheet}_{l}.png") for l in LAYERS]
    if any(i is None for i in ims):
        return {}
    W, H = ims[0].size
    cw, ch = cell_size(sheet, W, H)
    comp = Image.new("RGBA", (W, H))
    for i in ims:
        comp.alpha_composite(i)
    cp = comp.load()
    fl = floors(ims[4], W, H, cw, ch)
    res = {}
    for r in range(H // ch):
        for f in range(W // cw):
            x0, y0 = f * cw, r * ch
            if fl[(f, r)] is None:
                continue
            todo = [(x, y) for x in range(x0, x0 + cw) for y in (y0, y0 + ch - 1)] + [(x, y) for x in (x0, x0 + cw - 1) for y in range(y0, y0 + ch)]
            out = {q for q in todo if cp[q][3] <= 100}
            todo = list(out)
            while todo:
                x, y = todo.pop()
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if x0 <= q[0] < x0 + cw and y0 <= q[1] < y0 + ch and q not in out and cp[q][3] <= 100:
                        out.add(q)
                        todo.append(q)
            n = sum(1 for y in range(y0, min(fl[(f, r)] + 14, y0 + ch)) for x in range(x0, x0 + cw) if cp[x, y][3] <= 100 and (x, y) not in out)
            if n:
                res[(r, f)] = n
    return res


def leaks(d, sheet, top_id="02", bottom_id="02", hair_id="02", cells=None, loose=()):
    top = load(d / "parts" / f"top_{top_id}" / f"{sheet}_top.png")
    if top is None:
        return None
    body = load(d / f"{sheet}_body.png")
    W, H = body.size
    cw, ch = cell_size(sheet, W, H)
    cover = [top, load(d / "parts" / f"bottom_{bottom_id}" / f"{sheet}_bottom.png") or load(d / f"{sheet}_bottom.png"),
             load(d / f"{sheet}_shoes.png"), load(d / "parts" / f"hair_{hair_id}" / f"{sheet}_hairskin.png"),
             load(d / "parts" / f"hair_{hair_id}" / f"{sheet}_hair.png") or load(d / f"{sheet}_hair.png")]
    cover = [c.getchannel("A").load() for c in cover if c is not None]
    hair = load(d / "parts" / f"hair_{hair_id}" / f"{sheet}_hair.png") or load(d / f"{sheet}_hair.png")
    fl = floors(hair, W, H, cw, ch)
    bp, tp = body.load(), top.getchannel("A").load()

    def light(x, y):
        q = bp[x, y]
        if q[3] <= 120 or any(c[x, y] > 100 for c in cover):
            return False
        if fl[(x // cw, y // ch)] is None:
            return False
        _, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in q[:3]))
        return s < 0.15 and v > 0.6

    def near_top(x, y):
        return any(0 <= x + dx < W and 0 <= y + dy < H and tp[x + dx, y + dy] > 100 for dx in range(-3, 4) for dy in range(-3, 4))

    # 每格上衣最上一行：袖子、肩挨着衣服在它以下，嘴、牙在它上面
    top_min = {}
    for y in range(H):
        for x in range(W):
            if tp[x, y] > 100:
                k = (x // cw, y // ch)
                top_min[k] = min(top_min.get(k, y), y)
    seen, res, picks = set(), {}, []
    for y0 in range(H):
        for x0 in range(W):
            if (x0, y0) in seen or not light(x0, y0):
                continue
            comp, todo = [(x0, y0)], [(x0, y0)]
            seen.add((x0, y0))
            while todo:
                x, y = todo.pop()
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= q[0] < W and 0 <= q[1] < H and q not in seen and light(*q):
                        seen.add(q)
                        comp.append(q)
                        todo.append(q)
            # 脸上的眼白、牙：四周一圈大多是皮肤（饱和度 ≥ 0.15 的暖色），不算
            ring = [bp[q] for (x, y) in comp for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
                    if 0 <= q[0] < W and 0 <= q[1] < H and q not in seen and bp[q][3] > 120]
            skin = sum(1 for q in ring if 0.02 <= colorsys.rgb_to_hsv(*(c / 255 for c in q[:3]))[0] <= 0.12
                       and colorsys.rgb_to_hsv(*(c / 255 for c in q[:3]))[1] >= 0.15)
            k = (y0 // ch, x0 // cw)
            if cells is not None and k not in cells:
                continue
            # loose：人工确认过的格子，袖子挨着手（四周多是皮肤）、离上衣远（正面肩上那截袖子）也算
            if len(comp) >= 6 and (k in loose or (any(near_top(*q) for q in comp) and skin < 0.6 * max(1, len(ring)))) \
                    and min(q[1] for q in comp) >= top_min.get((x0 // cw, y0 // ch), 0) - 8:
                res[k] = res.get(k, 0) + len(comp)
                picks += comp
    return res, picks


def pockets(d, sheet, top_id="02", cells=None, max_size=80):
    """新上衣里的缝：身体层露出来、一圈邻居至少 70% 是新上衣的小块（≤ max_size 像素，任何颜色），
    换绿卫衣后是衣服上的米色斑。返回 ({(行, 列): 像素数}, 像素表)。"""
    top = load(d / "parts" / f"top_{top_id}" / f"{sheet}_top.png")
    if top is None:
        return None
    body = load(d / f"{sheet}_body.png")
    W, H = body.size
    cw, ch = cell_size(sheet, W, H)
    cover = [c.getchannel("A").load() for c in (top, load(d / "parts" / "bottom_02" / f"{sheet}_bottom.png") or load(d / f"{sheet}_bottom.png"),
             load(d / f"{sheet}_shoes.png"), load(d / "parts" / "hair_02" / f"{sheet}_hairskin.png"),
             load(d / "parts" / "hair_02" / f"{sheet}_hair.png") or load(d / f"{sheet}_hair.png")) if c is not None]
    bp, tp = body.getchannel("A").load(), cover[0]
    vis = lambda x, y: 0 <= x < W and 0 <= y < H and bp[x, y] > 120 and not any(c[x, y] > 100 for c in cover)
    seen, res, picks = set(), {}, []
    for y0 in range(H):
        for x0 in range(W):
            if (x0, y0) in seen or not vis(x0, y0):
                continue
            k = (y0 // ch, x0 // cw)
            comp, todo = [(x0, y0)], [(x0, y0)]
            seen.add((x0, y0))
            while todo:
                x, y = todo.pop()
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if q not in seen and vis(*q):
                        seen.add(q)
                        comp.append(q)
                        todo.append(q)
            if (cells is not None and k not in cells) or len(comp) > max_size:
                continue
            cs = set(comp)
            ring = [q for (x, y) in comp for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)) if q not in cs]
            on_top = sum(1 for (x, y) in ring if 0 <= x < W and 0 <= y < H and tp[x, y] > 100)
            if ring and on_top >= 0.7 * len(ring):
                res[k] = res.get(k, 0) + len(comp)
                picks += comp
    return res, picks


def main():
    d = Path(sys.argv[1])
    sheets = sys.argv[2:] or sorted(p.name[:-9] for p in d.glob("*_body.png"))
    for s in sheets:
        h = holes(d, s)
        lk = leaks(d, s)
        line = f"{s}: 洞 {sum(h.values())} {dict(sorted(h.items())) if h else ''}"
        if lk is not None:
            line += f"｜漏 {sum(lk[0].values())} {dict(sorted(lk[0].items())) if lk[0] else ''}"
        print(line)


if __name__ == "__main__":
    main()
