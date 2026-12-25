"""把 ChatGPT 画的新形象动作图逐格对位到主角现有动作图上，拆出新的 hair、top、bottom 层（2026-11-16 主角部件分层）。

身体层、鞋子层不动，只出新发型、新衣服这三层：
1. 去品红底（按品红程度算透明度并去掉混进来的品红），按倍数缩到正式格子（每格 96×128 等）。
2. 每格在 ±10 像素内平移、0.92～1.08 缩放，找和原帧（现有各层叠起来）轮廓重合最多的位置。
3. 按颜色分：头发（深色、低饱和，在上衣上沿以上）、上衣（指定色相）、下装（深灰，上衣以下），贴着它们的深色描边跟着走。
4. 头发保留原色；上衣、下装转成灰度模板，乘上默认颜色还原。
5. 原帧里身体层的白色打底（衣服下面那层）如果没被新衣服盖住，从最近的新衣服像素补上；旧头发挖掉的洞
   新发型没盖住、生成图里那里是皮肤的，存进 hairskin 层（不染色）。

用法：uv run --offline --with pillow python tools/art/characters/fit_outfit.py <生成图> <角色目录> <表名> <输出目录> [--scale 2] [--top-hue 60,130] [--cell 宽,高] [--tints top=色,bottom=色] [--only hair,face]
输出：<输出目录>/<表名>_hair.png、_hairskin.png、_top.png、_bottom.png、fit.json（每格位移、缩放、重合度、补洞像素数）、preview.png
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compose_hero import compose  # noqa: E402

CELLS = {"walk": (96, 128), "run": (96, 128), "carry": (96, 128), "pose": (96, 128), "walk_towel": (96, 128)}


def unmagenta(img):
    px = img.load()
    w, h = img.size
    out = Image.new("RGBA", (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            k = (min(r, b) - g) / 255.0
            if k >= 0.72:
                op[x, y] = (0, 0, 0, 0)
                continue
            a = 1.0 if k <= 0.3 else (0.72 - k) / 0.42
            # 去掉混进来的品红
            rr = (r - (1 - a) * 255) / a
            bb = (b - (1 - a) * 255) / a
            gg = g / a
            op[x, y] = (max(0, min(255, round(rr))), max(0, min(255, round(gg))), max(0, min(255, round(bb))), round(a * 255))
    return out


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def best_fit(orig, gen):
    """orig、gen 同大小的 RGBA 格子；返回 (dx, dy, s, iou, 变换后的 gen)。"""
    w, h = orig.size
    oa = orig.getchannel("A").point(lambda a: 255 if a > 128 else 0).convert("1")

    def iou_of(canvas):
        ga = canvas.getchannel("A").point(lambda a: 255 if a > 128 else 0).convert("1")
        inter = ImageChops.logical_and(oa, ga).histogram()[-1]
        union = ImageChops.logical_or(oa, ga).histogram()[-1]
        return inter / union if union else 0

    best = None
    rng = max(10, w // 9)  # 96 格 ±10、224 格 ±24
    scales = (0.92, 0.96, 1.0, 1.04, 1.08) if w < 200 else (0.86, 0.9, 0.94, 0.97, 1.0, 1.03, 1.06, 1.1, 1.14)
    for s in scales:
        sw, sh = round(w * s), round(h * s)
        g2 = gen.resize((sw, sh), Image.LANCZOS) if s != 1.0 else gen
        # 缩放以脚底中点为准：底边对齐、水平居中
        for dy in range(-rng, rng + 1, 2):
            for dx in range(-rng, rng + 1, 2):
                canvas = Image.new("RGBA", (w, h))
                canvas.paste(g2, ((w - sw) // 2 + dx, h - sh + dy), g2)
                iou = iou_of(canvas)
                if best is None or iou > best[3]:
                    best = (dx, dy, s, iou)
    dx, dy, s, iou = best
    # 粗找后在附近逐像素细找
    sw, sh = round(w * s), round(h * s)
    g2 = gen.resize((sw, sh), Image.LANCZOS) if s != 1.0 else gen
    fine = best
    for ddy in (-1, 0, 1):
        for ddx in (-1, 0, 1):
            canvas = Image.new("RGBA", (w, h))
            canvas.paste(g2, ((w - sw) // 2 + dx + ddx, h - sh + dy + ddy), g2)
            iou = iou_of(canvas)
            if iou > fine[3]:
                fine = (dx + ddx, dy + ddy, s, iou)
    dx, dy, s, iou = fine
    canvas = Image.new("RGBA", (w, h))
    canvas.paste(g2, ((w - sw) // 2 + dx, h - sh + dy), g2)
    return dx, dy, s, iou, canvas


def classify(cell, top_hue, fallback_top=None):
    """返回每个像素的类别：'' / hair / top / bottom / skin。"""
    w, h = cell.size
    px = list(cell.getdata())
    cls = [""] * (w * h)
    green_rows = []
    for i, p in enumerate(px):
        if p[3] < 100:
            continue
        hh, s, v = hsv(p)
        hd = hh * 360
        if top_hue[0] <= hd <= top_hue[1] and s >= 0.22 and v >= 0.2:
            cls[i] = "top"
            green_rows.append(i // w)
    # 去掉上衣的零星碎点（生成图头发、皮肤边上偏绿的杂像素）
    seen = set()
    for i in range(w * h):
        if cls[i] != "top" or i in seen:
            continue
        comp, stack = [], [i]
        seen.add(i)
        while stack:
            j = stack.pop()
            comp.append(j)
            jx, jy = j % w, j // w
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    k = (jy + dy) * w + jx + dx
                    if 0 <= jx + dx < w and 0 <= jy + dy < h and k not in seen and cls[k] == "top":
                        seen.add(k)
                        stack.append(k)
        if len(comp) < 8:
            for j in comp:
                cls[j] = ""
    green_rows = [i // w for i in range(w * h) if cls[i] == "top"]
    if not green_rows:
        # 没穿上衣（裹浴巾、泡汤、躺着只露头）：用旧头发的下沿当分界
        if fallback_top is None:
            return cls, px, h
        gtop = fallback_top
        gbot = gtop
    else:
        gbot = max(green_rows)
        rows = {}
        for r in green_rows:
            rows[r] = rows.get(r, 0) + 1
        gtop = min(r for r, c in rows.items() if c >= max(3, 0.5 * max(rows.values())))  # 躯干上沿（举起的袖子比头高，不算）
    for i, p in enumerate(px):
        if p[3] < 100 or cls[i]:
            continue
        y = i // w
        hh, s, v = hsv(p)
        hd = hh * 360
        if y < gtop and (hd <= 16 or hd >= 345) and s >= 0.5 and 0.3 <= v <= 0.85:
            cls[i] = "face"  # 脸部配饰（红棕镜框）
        elif (hd <= 45 or hd >= 340) and s >= 0.12 and v >= 0.7:
            cls[i] = "skin"
        elif y < gtop + 2 and v < 0.8 and (s < 0.35 or 190 <= hd <= 260):
            cls[i] = "hair"
        elif y > gtop + 6 and v < 0.62 and s < 0.28:
            cls[i] = "bottom"
        elif (hd <= 45 or hd >= 340) and s >= 0.12 and v >= 0.7:
            cls[i] = "skin"
    # 头发只留大块（去掉眼睛、眉毛这种小块），再把被头发围住的零星像素并进来
    seen = set()
    for i in range(w * h):
        if cls[i] != "hair" or i in seen:
            continue
        comp, stack = [], [i]
        seen.add(i)
        while stack:
            j = stack.pop()
            comp.append(j)
            jx, jy = j % w, j // w
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    k = (jy + dy) * w + jx + dx
                    if 0 <= jx + dx < w and 0 <= jy + dy < h and k not in seen and cls[k] == "hair":
                        seen.add(k)
                        stack.append(k)
        if len(comp) < 30:
            for j in comp:
                cls[j] = ""
    for _ in range(2):
        add = []
        for i, p in enumerate(px):
            if p[3] < 60 or cls[i] in ("hair", "top"):
                continue
            x, y = i % w, i // w
            n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if 0 <= x + dx < w and 0 <= y + dy < h and cls[(y + dy) * w + x + dx] == "hair")
            if n >= 6:
                add.append(i)
        for i in add:
            cls[i] = "hair"
    # 贴着上衣的深色描边（上衣区间里）划给上衣
    for _ in range(2):
        add = []
        for i, p in enumerate(px):
            if p[3] < 60 or cls[i] in ("top", "hair", "skin"):
                continue
            y, x = i // w, i % w
            if not (gtop - 1 <= y <= gbot + 1):
                continue
            if max(p[:3]) > 90 and cls[i] != "bottom":
                continue
            n = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if 0 <= x + dx < w and 0 <= y + dy < h and cls[(y + dy) * w + x + dx] == "top")
            nb = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if 0 <= x + dx < w and 0 <= y + dy < h and cls[(y + dy) * w + x + dx] == "bottom")
            if n >= 3 and n > nb:
                add.append(i)
        for i in add:
            cls[i] = "top"
    # 半透明的外描边：跟着相邻最多的那一类
    for i, p in enumerate(px):
        if p[3] == 0 or cls[i] or p[3] >= 100:
            continue
        y, x = i // w, i % w
        cnt = {}
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if 0 <= x + dx < w and 0 <= y + dy < h:
                    c = cls[(y + dy) * w + x + dx]
                    if c in ("hair", "top", "bottom"):
                        cnt[c] = cnt.get(c, 0) + 1
        if cnt:
            cls[i] = max(cnt, key=cnt.get)
    return cls, px, gtop


def gray_of(p, ref):
    v = (p[0] / ref[0] + p[1] / ref[1] + p[2] / ref[2]) / 3.0
    v = max(0, min(255, round(v * 255)))
    return (v, v, v, p[3])


def main():
    args = [a for a in sys.argv[1:]]
    scale = 2
    top_hue = (60, 130)
    if "--scale" in args:
        i = args.index("--scale")
        scale = int(args[i + 1])
        del args[i:i + 2]
    if "--top-hue" in args:
        i = args.index("--top-hue")
        top_hue = tuple(float(x) for x in args[i + 1].split(","))
        del args[i:i + 2]
    cell_arg = None
    fixed = {}
    only = None
    if "--cell" in args:
        i = args.index("--cell")
        cell_arg = tuple(int(v) for v in args[i + 1].split(","))
        del args[i:i + 2]
    if "--tints" in args:  # 固定上衣、下装的默认颜色（同一套衣服各张表灰度要一致）：top=93a34d,bottom=57585e
        i = args.index("--tints")
        for kv in args[i + 1].split(","):
            k, v = kv.split("=")
            fixed[k] = tuple(int(v[j:j + 2], 16) for j in (0, 2, 4))
        del args[i:i + 2]
    if "--only" in args:  # 只出这几层（浴巾图只换头发、眼镜：--only hair,face）
        i = args.index("--only")
        only = set(args[i + 1].split(","))
        del args[i:i + 2]
    gen_path, hero_dir, sheet, out_dir = args
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    hero = Path(hero_dir)
    cw, ch = cell_arg or CELLS.get(sheet, (224, 224))
    orig = compose(hero, sheet)
    body = Image.open(hero / f"{sheet}_body.png").convert("RGBA")
    W, H = orig.size
    gen = Image.open(gen_path).convert("RGB")
    gen = gen.resize((W * scale, H * scale), Image.LANCZOS) if gen.size != (W * scale, H * scale) else gen
    gen = unmagenta(gen)
    # 预乘透明度后缩小，免得品红边渗进来
    gen = gen.resize((W, H), Image.BOX)
    layers = {k: Image.new("RGBA", (W, H)) for k in ("hair", "hairskin", "top", "bottom", "face")}
    old_hair = Image.open(hero / f"{sheet}_hair.png").convert("RGBA")
    ohp = old_hair.load()
    fit = []
    cls_cells = []
    for y0 in range(0, H, ch):
        for x0 in range(0, W, cw):
            o = orig.crop((x0, y0, x0 + cw, y0 + ch))
            g = gen.crop((x0, y0, x0 + cw, y0 + ch))
            if o.getbbox() is None:
                continue
            dx, dy, s, iou, gc = best_fit(o, g)
            ob = old_hair.crop((x0, y0, x0 + cw, y0 + ch)).getbbox()
            cls, px, gtop = classify(gc, top_hue, (ob[3] + 2) if ob else None)
            cls_cells.append((x0, y0, gc, cls, px, gtop))
            fit.append({"cell": [x0 // cw, y0 // ch], "dx": dx, "dy": dy, "scale": s, "iou": round(iou, 3)})
    # 上衣、下装默认颜色：各自像素里亮度中位数附近的颜色
    refs = {}
    for k in ("top", "bottom"):
        allp = sorted((p for _, _, _, cls, px, _ in cls_cells for p, c in zip(px, cls) if c == k and p[3] > 200), key=lambda p: sum(p[:3]))
        q = allp[int(len(allp) * 0.8)] if allp else (128, 128, 128, 255)
        refs[k] = fixed.get(k) or tuple(max(1, c) for c in q[:3])
    bp = body.load()
    otp = Image.open(hero / f"{sheet}_top.png").convert("RGBA").load()
    obp = Image.open(hero / f"{sheet}_bottom.png").convert("RGBA").load()
    # 工具金属、钓竿、木柄：新层一律不盖（举工具、抛竿时它们在人前面）
    guard = [Image.open(hero / f"{sheet}_{g}.png").convert("RGBA").load() for g in ("metal", "rod") if (hero / f"{sheet}_{g}.png").exists()]

    def guarded(x, y):
        if any(g[x, y][3] > 0 for g in guard):
            return True
        b = bp[x, y]
        if b[3] < 128 or otp[x, y][3] > 20 or obp[x, y][3] > 20:
            return False
        hh, ss, vv = hsv(b)
        return 12 <= hh * 360 <= 45 and ss > 0.42 and 0.22 < vv < 0.88  # 木柄（皮肤饱和度低于 0.42）
    report = []
    for (x0, y0, gc, cls, px, gtop), f in zip(cls_cells, fit):
        w = cw
        L = {k: layers[k].load() for k in layers}
        for i, (p, c) in enumerate(zip(px, cls)):
            x, y = x0 + i % w, y0 + i // w
            if only is not None and c not in only:
                continue
            if c in ("hair", "face", "top", "bottom") and guarded(x, y):
                continue
            if c == "hair":
                # 脸、耳朵、脖子是身体层的：上衣上沿以上，新头发不盖身体层已有的像素（生成图的眼睛常连着刘海，盖上去成双眼）
                if i // w < gtop and bp[x, y][3] > 128:
                    continue
                L["hair"][x, y] = p
            elif c == "face":
                L["face"][x, y] = p
            elif c in ("top", "bottom"):
                L[c][x, y] = gray_of(p, refs[c])
        # 身体层的白色打底没被新衣服盖住：从最近的上衣、下装像素补
        holes = 0
        for yy in (range(ch) if only is None or "top" in only else ()):
            for xx in range(cw):
                x, y = x0 + xx, y0 + yy
                b = bp[x, y]
                maxr = 8
                if b[3] < 20:
                    # 原衣服伸出身体层的那圈（裤缝、裤脚）：两像素内有新衣服就补上，免得透出缝
                    if max(otp[x, y][3], obp[x, y][3]) < 128 or any(L[k][x, y][3] > 128 for k in ("top", "bottom", "hair")):
                        continue
                    b = (255, 255, 255, max(otp[x, y][3], obp[x, y][3]))
                    maxr = 2
                # 打底 = 原来的上衣、下装盖着的身体像素（打底是米白色，和手的肤色按颜色分不开）
                hh, ss, vv = hsv(b)
                creamy = yy >= gtop - 1 and (maxr == 2 or vv > 0.75) and (ss < 0.12 or (ss < 0.24 and hh * 360 >= 36))  # 米白打底（手的肤色色相约 30）
                if otp[x, y][3] < 20 and obp[x, y][3] < 20 and not creamy:
                    continue
                if any(L[k][x, y][3] > 128 for k in ("top", "bottom", "hair")):
                    continue
                best = None
                for r in range(1, maxr + 1):
                    for k in ("top", "bottom"):
                        for ddx in range(-r, r + 1):
                            for ddy in (-r, r) if abs(ddx) != r else range(-r, r + 1):
                                nx, ny = x + ddx, y + ddy
                                if x0 <= nx < x0 + cw and y0 <= ny < y0 + ch and L[k][nx, ny][3] > 200:
                                    best = (k, L[k][nx, ny])
                                    break
                            if best:
                                break
                        if best:
                            break
                    if best:
                        break
                if best:
                    L[best[0]][x, y] = best[1][:3] + (b[3],)
                    holes += 1
        # 旧头发挖掉的洞：新发型没盖住、生成图里那里是皮肤 → hairskin
        skin = 0
        for i, (p, c) in enumerate(zip(px, cls)):
            x, y = x0 + i % w, y0 + i // w
            if bp[x, y][3] == 0 and ohp[x, y][3] > 0 and p[3] > 128 and L["hair"][x, y][3] == 0:
                # 用身体层附近的肤色补（生成图的皮肤和身体层对不齐，直接贴会多出一块脸）
                col = None
                for r in range(1, 7):
                    for ddx in range(-r, r + 1):
                        for ddy in range(-r, r + 1):
                            nx, ny = x + ddx, y + ddy
                            if x0 <= nx < x0 + cw and y0 <= ny < y0 + ch:
                                q = bp[nx, ny]
                                if q[3] > 200:
                                    qh, qs, qv = hsv(q)
                                    if qv > 0.75 and 0.15 < qs < 0.45 and qh * 360 <= 40:
                                        col = q
                                        break
                        if col:
                            break
                    if col:
                        break
                if col:
                    L["hairskin"][x, y] = col
                    skin += 1
        # 旧头发洞里还空着、生成图那里不透明的：按生成图分（绿→上衣，暗→头发，其余→额头皮肤）
        for i, (p, c) in enumerate(zip(px, cls)):
            x, y = x0 + i % w, y0 + i // w
            if ohp[x, y][3] == 0 or bp[x, y][3] > 0 or p[3] <= 128:
                continue
            if any(L[k][x, y][3] > 0 for k in ("hair", "hairskin", "top", "bottom", "face")):
                continue
            hh, ss, vv = hsv(p)
            if c == "top" and (only is None or "top" in only):
                L["top"][x, y] = gray_of(p, refs["top"])
            elif vv < 0.5:
                L["hair"][x, y] = p
            else:
                L["hairskin"][x, y] = p
            skin += 1
        f["base_filled"] = holes
        f["hairskin_px"] = skin
    for k, im in layers.items():
        im.save(out / f"{sheet}_{k}.png")
    tints = {k: "%02x%02x%02x" % refs[k] for k in refs}
    (out / "fit.json").write_text(json.dumps({"sheet": sheet, "tints": tints, "cells": fit}, ensure_ascii=False, indent=1), encoding="utf-8")
    # 预览：新叠法 | 生成图（对位后）
    new = Image.new("RGBA", (W, H))
    new.alpha_composite(body)
    for k in ("bottom", "top"):
        c = refs[k] + (255,)
        new.alpha_composite(ImageChops.multiply(layers[k], Image.new("RGBA", (W, H), c)))
    shoes = Image.open(hero / f"{sheet}_shoes.png").convert("RGBA")
    new.alpha_composite(ImageChops.multiply(shoes, Image.new("RGBA", (W, H), (0x6a, 0x4a, 0x2f, 255))))
    new.alpha_composite(layers["hairskin"])
    new.alpha_composite(layers["hair"])
    new.alpha_composite(layers["face"])
    new.save(out / f"{sheet}_composed.png")
    print(json.dumps({"tints": tints, "min_iou": min(f["iou"] for f in fit), "base_filled": sum(f["base_filled"] for f in fit), "hairskin": sum(f["hairskin_px"] for f in fit)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
