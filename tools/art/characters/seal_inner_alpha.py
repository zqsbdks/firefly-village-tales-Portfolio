"""人物里面的半透明像素（2026-11-19，走路表）：五层（身体、裤子、上衣、鞋、头发）叠起来后，
每格从边上沿“合成不透明度 < limit”的像素泛洪，到不了的、合成不透明度 < limit 的像素就是被人物围住的半透明点，游戏里会透出地面。
  默认：在这一点最不透明的那层改成完全不透明，颜色不变（男主角头发里那道半透明发缝）；
  --clear：这一点各层都清成透明（女主角两腿之间几乎透明的残渣暗点，那里本来就该透出地面）。
--cells 行.列,… 只处理这些格子。格子按表认（走路类 96×128，动作表 224，坐卧 128）。

用法：uv run --offline --with pillow python tools/art/characters/seal_inner_alpha.py <角色目录> <表名> [--limit 200] [--clear] [--cells 0.4]
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from scan_layer_leaks import LAYERS, cell_size  # noqa: E402


def inner_points(ims, sheet, limit):
    comp = Image.new("RGBA", ims[0].size)
    for i in ims:
        comp.alpha_composite(i)
    cp = comp.load()
    W, H = comp.size
    cw, ch = cell_size(sheet, W, H)
    pts = []
    for r in range(H // ch):
        for f in range(W // cw):
            x0, y0 = f * cw, r * ch
            low = lambda q: cp[q][3] < limit
            todo = [(x, y) for x in range(x0, x0 + cw) for y in (y0, y0 + ch - 1)] + [(x, y) for x in (x0, x0 + cw - 1) for y in range(y0, y0 + ch)]
            out = {q for q in todo if low(q)}
            todo = list(out)
            while todo:
                x, y = todo.pop()
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if x0 <= q[0] < x0 + cw and y0 <= q[1] < y0 + ch and q not in out and low(q):
                        out.add(q)
                        todo.append(q)
            pts += [((r, f), (x, y)) for y in range(y0, y0 + ch) for x in range(x0, x0 + cw) if low((x, y)) and (x, y) not in out]
    return pts


def look(d, sheet, limit, top="02", bottom="02", hair="02"):
    """--look：按新造型的层（parts 里的上衣、裤子、头发）合成找洞。新衣裤比默认宽一点，会把默认里手臂和身体之间
    连到外面的缝封成 1 像素小洞；洞的上下左右哪个邻居是新上衣（其次新裤子）就抄那个邻居的像素补进那一层。"""
    part = lambda slot, pid, layer: d / "parts" / f"{slot}_{pid}" / f"{sheet}_{layer}.png"
    paths = [d / f"{sheet}_body.png", part("bottom", bottom, "bottom"), part("top", top, "top"), d / f"{sheet}_shoes.png", part("hair", hair, "hair")]
    ims = [Image.open(p).convert("RGBA") for p in paths]
    W, H = ims[0].size
    n, per = 0, {}
    for cell, (x, y) in inner_points(ims, sheet, limit):
        for k in (2, 1):  # 先上衣后裤子
            p = ims[k].load()
            nb = [p[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + dx < W and 0 <= y + dy < H and p[x + dx, y + dy][3] > 200]
            if nb:
                p[x, y] = nb[0]
                n += 1
                per[cell] = per.get(cell, 0) + 1
                break
        else:  # 没有新衣裤邻居（身体层描边上的半透明暗点）：最不透明的那层封实
            best = max(ims, key=lambda i: i.getpixel((x, y))[3])
            q = best.getpixel((x, y))
            if q[3]:
                best.putpixel((x, y), q[:3] + (255,))
                n += 1
                per[cell] = per.get(cell, 0) + 1
    for i, p in zip(ims, paths):
        i.save(p)
    print(sheet, "新造型补洞", n, dict(sorted(per.items())))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {}
    for k in ("--limit", "--cells"):
        if k in sys.argv:
            opt[k] = sys.argv[sys.argv.index(k) + 1]
            args.remove(opt[k])
    limit = int(opt.get("--limit", 200))
    cells = {tuple(int(c) for c in t.split(".")) for t in opt["--cells"].split(",")} if "--cells" in opt else None
    d, sheet = Path(args[0]), args[1]
    if "--look" in sys.argv:
        return look(d, sheet, limit)
    paths = [d / f"{sheet}_{l}.png" for l in LAYERS]
    ims = [Image.open(p).convert("RGBA") for p in paths]
    pxs = [i.load() for i in ims]
    n, per = 0, {}
    for cell, q in inner_points(ims, sheet, limit):
        if cells is not None and cell not in cells:
            continue
        if "--clear" in sys.argv:
            for p in pxs:
                p[q] = (0, 0, 0, 0)
        else:
            best = max(pxs, key=lambda p: p[q][3])
            if best[q][3] == 0:
                continue
            best[q] = best[q][:3] + (255,)
        n += 1
        per[cell] = per.get(cell, 0) + 1
    for i, p in zip(ims, paths):
        i.save(p)
    print(sheet, "清掉" if "--clear" in sys.argv else "封实", n, dict(sorted(per.items())))


if __name__ == "__main__":
    main()
