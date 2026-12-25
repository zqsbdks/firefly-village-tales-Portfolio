"""修拆层时被当成米白衣服的浅色皮肤（2026-11-17 等鱼正面交叉在胸前的手进了上衣层，默认米白衣服看不出，换绿卫衣就成了绿手）。
拆层脚本（split_seated.split_cell）把“饱和度 < 0.2、偏亮”都算成米白衣服，很浅的手也满足。
做法：原始生成图逐格和游戏格子对位（整个人的轮廓搜缩放和位移，取重合最多的），
在原图里认皮肤：色相 < 34°、和原图脸部肤色（中位）距离 < 42，且至少 10 像素连成片（衣服暗部零散，不算），
默认上衣层里落在原图皮肤上的像素：从上衣层去掉，在身体层同一位置画上原图颜色。默认形象因此也变对（手是肤色）。

用法：uv run --offline --with pillow python tools/art/characters/fix_skin_split.py <角色目录> <表名> <原始生成图> <列数> [--only 行列,行列…]
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

CELL = 224


def mask_of(im, thr=100):
    return im.getchannel("A").point(lambda v: 255 if v > thr else 0)


def unmagenta(im):
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if r > 180 and b > 180 and g < 90:
                px[x, y] = (0, 0, 0, 0)
    return im


def overlap(a, b):
    pa, pb = a.load(), b.load()
    inter = uni = 0
    for y in range(0, a.height, 2):
        for x in range(0, a.width, 2):
            u, v = pa[x, y] > 0, pb[x, y] > 0
            inter += u and v
            uni += u or v
    return inter / max(1, uni)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    only = None
    band = -1
    if "--head-band" in sys.argv:  # 只在头部下沿往下 N 像素内找（脸下半、下巴），用宽一点的肤色判定
        v = sys.argv[sys.argv.index("--head-band") + 1]
        args.remove(v)
        band = int(v)
    if "--only" in sys.argv:
        v = sys.argv[sys.argv.index("--only") + 1]
        args.remove(v)
        only = {tuple(int(c) for c in t) for t in v.split(",")}
    hero, sheet, raw_path, cols = Path(args[0]), args[1], Path(args[2]), int(args[3])
    raw = unmagenta(Image.open(raw_path))
    rc = raw.width // cols
    # 原图肤色基准：脸上那种饱和、明亮的肤色取中位
    tones = sorted((p[:3] for p in raw.getdata() if p[3] > 200 and 18 <= colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)[0] * 360 <= 32
                    and 0.2 <= colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)[1] <= 0.42 and max(p[:3]) > 225), key=sum)
    ref = tones[len(tones) // 2] if tones else (253, 219, 184)
    print("原图肤色基准", ref)

    def skin_like(q):
        h = colorsys.rgb_to_hsv(q[0] / 255, q[1] / 255, q[2] / 255)[0] * 360
        d = sum((q[i] - ref[i]) ** 2 for i in range(3)) ** 0.5
        return h < 34 and d < 42
    body = Image.open(hero / f"{sheet}_body.png").convert("RGBA")
    top = Image.open(hero / f"{sheet}_top.png").convert("RGBA")
    full = body.copy()
    for k in ("bottom", "top", "shoes", "hair"):
        p = hero / f"{sheet}_{k}.png"
        if p.exists():
            full.alpha_composite(Image.open(p).convert("RGBA"))
    bp, tp = body.load(), top.load()
    in_head = None
    if band >= 0:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        from cloth_template import head_floor
        in_head = head_floor(hero, sheet, body.size)
    mask = Image.new("L", body.size)
    mp = mask.load()
    moved = 0
    for r in range(body.height // CELL):
        for f in range(body.width // CELL):
            if only and (r, f) not in only:
                continue
            gcell = mask_of(full.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)))
            rcell = raw.crop((f * rc, r * rc, (f + 1) * rc, (r + 1) * rc))
            gb, rb = gcell.getbbox(), mask_of(rcell).getbbox()
            if not gb or not rb:
                continue
            k0 = (gb[3] - gb[1]) / max(1, rb[3] - rb[1])
            best = None
            for kk in [k0 * (0.94 + 0.01 * i) for i in range(13)]:
                sm = mask_of(rcell.resize((round(rc * kk), round(rc * kk)), Image.NEAREST))
                sb = sm.getbbox()
                if not sb:
                    continue
                bx, by = gb[0] - sb[0], gb[3] - sb[3]
                for dy in range(-4, 5, 2):
                    for dx in range(-6, 7, 2):
                        cand = Image.new("L", (CELL, CELL))
                        cand.paste(sm, (bx + dx, by + dy))
                        o = overlap(cand, gcell)
                        if best is None or o > best[0]:
                            best = (o, kk, bx + dx, by + dy)
            o, kk, ox, oy = best
            # 细调 ±1
            sm_full = rcell.resize((round(rc * kk), round(rc * kk)), Image.NEAREST)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    cand = Image.new("L", (CELL, CELL))
                    cand.paste(mask_of(sm_full), (ox + dx, oy + dy))
                    o2 = overlap(cand, gcell)
                    if o2 > o:
                        o, best = o2, (o2, kk, ox + dx, oy + dy)
            _, kk, ox, oy = best
            placed = Image.new("RGBA", (CELL, CELL))
            placed.paste(sm_full, (ox, oy))
            pp = placed.load()
            cand = set()
            for y in range(CELL):
                for x in range(CELL):
                    gx, gy = f * CELL + x, r * CELL + y
                    q = pp[x, y]
                    if tp[gx, gy][3] < 60 or q[3] < 200:
                        continue
                    if in_head is not None:
                        if not in_head(x, y - band): continue
                        if in_head(x, y - 5):  # 紧挨头部下沿 5 像素内（脸颊边、下巴的描边）：不管颜色，照原图
                            cand.add((x, y))
                            continue
                        h2, s2, v2 = colorsys.rgb_to_hsv(q[0] / 255, q[1] / 255, q[2] / 255)
                        if h2 * 360 < 40 and s2 >= 0.12 and v2 > 0.5: cand.add((x, y))
                    elif skin_like(q):
                        cand.add((x, y))
            # 成片的才算（至少 10 像素连在一起），零散的衣服暗部不动
            n = 0
            seen = set()
            for q0 in list(cand):
                if q0 in seen:
                    continue
                comp, todo = [q0], [q0]
                seen.add(q0)
                while todo:
                    x, y = todo.pop()
                    for a in (-1, 0, 1):
                        for b in (-1, 0, 1):
                            q = (x + a, y + b)
                            if q in cand and q not in seen:
                                seen.add(q)
                                comp.append(q)
                                todo.append(q)
                if len(comp) < (3 if in_head is not None else 10):
                    continue
                for (x, y) in comp:
                    gx, gy = f * CELL + x, r * CELL + y
                    tp[gx, gy] = (0, 0, 0, 0)
                    bp[gx, gy] = pp[x, y][:3] + (255,)
                    mp[gx, gy] = 255
                    n += 1
            moved += n
            print(f"行{r}帧{f} 重合 {o:.2f} 缩放 {kk:.3f} 挪回皮肤 {n}")
    body.save(hero / f"{sheet}_body.png")
    # 挪回皮肤的位置记成遮罩：换装衣服模板封口补洞时不许补回这些像素（cloth_template.py 读）
    mdir = Path(__file__).resolve().parents[3] / "art_work" / "hero_parts_20261117" / "skinfix"
    mdir.mkdir(parents=True, exist_ok=True)
    old = mdir / f"{hero.name}_{sheet}_mask.png"
    if old.exists():
        prev = Image.open(old).convert("L")
        mask.paste(255, mask=prev)
    mask.save(old)
    top.save(hero / f"{sheet}_top.png")
    print("合计", moved)


if __name__ == "__main__":
    main()
