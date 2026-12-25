"""把主角身体层（*_body.png）里的头发拆成单独的 hair 层（2026-11-16 主角部件分层）。

做法：按颜色（棕色、中低亮度）找头发像素，每格只留大块的连通区域（去掉眼珠等小块），
再把贴着头发的深色轮廓线、半透明描边一起划进头发。拆出的头发存成灰度 hair 层（乘上头发颜色还原），
身体层把这些像素挖掉。hair×颜色 叠回身体层和原图逐像素比对，误差写进报告。

用法：uv run --offline --with pillow python tools/art/characters/split_hair.py [--debug 目录] [--write] [--only 表名,表名]
不加 --write 只出检查图和误差，不改素材。
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
HEROES = {"protagonist": None, "protagonist_female": None}
# 每张表的格子大小（宽、高），和 ui/clear_farm/prop.gd 一致
CELLS = {"walk": (96, 128), "run": (96, 128), "carry": (96, 128), "pose": (96, 128), "walk_towel": (96, 128), "chair": (96, 128),
         "fishcast": (224, 224), "fishwait": (224, 224), "stash": (224, 224)}
WORK = (224, 224)


def cell_of(sheet):
    return CELLS.get(sheet, WORK)


def is_hair_color(p, gender):
    r, g, b, a = p
    if a < 128:
        return False
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    hdeg = h * 360
    if not (hdeg <= 32 or hdeg >= 350):
        return False
    return s >= 0.42 and 0.18 <= v <= 0.78


def is_dark(p):
    r, g, b, a = p
    return a > 0 and max(r, g, b) < 80


def components(mask, w, h, x0, y0, cw, ch):
    seen = set()
    comps = []
    for y in range(y0, y0 + ch):
        for x in range(x0, x0 + cw):
            if (x, y) in seen or not mask[y * w + x]:
                continue
            stack = [(x, y)]
            seen.add((x, y))
            comp = []
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if x0 <= nx < x0 + cw and y0 <= ny < y0 + ch and (nx, ny) not in seen and mask[ny * w + nx]:
                            seen.add((nx, ny))
                            stack.append((nx, ny))
            comps.append(comp)
    return comps


def split(body, gender, cell):
    w, h = body.size
    px = list(body.getdata())
    cand = [is_hair_color(p, gender) for p in px]
    hair = [False] * (w * h)
    cw, ch = cell
    for y0 in range(0, h, ch):
        for x0 in range(0, w, cw):
            comps = components(cand, w, h, x0, y0, cw, ch)
            if not comps:
                continue
            big = max(len(c) for c in comps)
            for c in comps:
                if len(c) >= max(40, big * 0.12):
                    for x, y in c:
                        hair[y * w + x] = True
    # 贴着头发的高光（棕橙、饱和度高、更亮）并入头发，四圈；再把深色轮廓线和半透明描边划进头发，两圈
    for rnd in range(6):
        add = []
        for i, p in enumerate(px):
            if hair[i] or p[3] == 0:
                continue
            if rnd < 4:
                if p[3] < 128:
                    continue
                hh, ss, vv = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
                if not (((hh * 360 <= 32 or hh * 360 >= 350) and ss >= 0.45 and vv <= 0.92) or ((hh * 360 <= 22 or hh * 360 >= 350) and ss >= 0.45)):  # 亮橙高光到 1.0（皮肤色相约 30、饱和度约 0.3）
                    continue
            elif not (is_dark(p) or p[3] < 200):
                continue
            x, y = i % w, i // w
            near = 0
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and hair[ny * w + nx]:
                        near += 1
            if near >= (3 if rnd < 4 else 2):
                add.append(i)
        for i in add:
            hair[i] = True
    # 最后一轮：被头发围住、四周几乎没有别的像素的零星点（高光碎点、发梢）并入头发
    add = []
    for i, p in enumerate(px):
        if hair[i] or p[3] == 0:
            continue
        x, y = i % w, i // w
        nh = no = 0
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if (dx or dy) and 0 <= nx < w and 0 <= ny < h:
                    j = ny * w + nx
                    if hair[j]:
                        nh += 1
                    elif px[j][3] > 0:
                        no += 1
        if nh >= 3 and no <= 1:
            add.append(i)
    for i in add:
        hair[i] = True
    return px, hair


def to_gray(px, hair, tint):
    """头发像素转灰度：每个通道除以颜色后取平均，乘回颜色近似原色。"""
    out = []
    for p, m in zip(px, hair):
        if not m:
            out.append((0, 0, 0, 0))
            continue
        r, g, b, a = p
        v = (r / tint[0] + g / tint[1] + b / tint[2]) / 3.0
        v = max(0, min(255, round(v * 255)))
        out.append((v, v, v, a))
    return out


def main():
    debug = None
    if "--debug" in sys.argv:
        debug = Path(sys.argv[sys.argv.index("--debug") + 1])
        debug.mkdir(parents=True, exist_ok=True)
    write = "--write" in sys.argv
    report = {}
    for hero in HEROES:
        d = ROOT / "assets" / "characters" / hero
        bodies = sorted(d.glob("*_body.png"))
        if "--only" in sys.argv:  # 只拆指定的表（逗号分隔）；已拆过的表别再拆，会把头发层覆盖成剩下的碎点
            only = sys.argv[sys.argv.index("--only") + 1].split(",")
            bodies = [f for f in bodies if f.name[: -len("_body.png")] in only]
        if not bodies:
            continue
        # 头发颜色：所有头发像素里最亮的一档（取 95 分位）当颜色，灰度不超过 255
        tint = None
        results = []
        for f in bodies:
            sheet = f.name[: -len("_body.png")]
            body = Image.open(f).convert("RGBA")
            px, hair = split(body, hero, cell_of(sheet.replace("work_", "work/")))
            results.append((f, sheet, body, px, hair))
        allp = sorted((p for _, _, _, px, hair in results for p, m in zip(px, hair) if m and is_hair_color(p, hero)), key=lambda p: sum(p[:3]))
        top = allp[int(len(allp) * 0.97)]
        tint = top[:3]
        report[hero] = {"tint": "%02x%02x%02x" % tint, "sheets": {}}
        for f, sheet, body, px, hair in results:
            w, h = body.size
            # 头发层保留原色（灰度乘颜色还原不了描边和高光，差到 170）；玩家换发色时程序按明暗重新染（prop.gd）
            hair_img = Image.new("RGBA", (w, h))
            hair_img.putdata([p if m else (0, 0, 0, 0) for p, m in zip(px, hair)])
            rest = [(0, 0, 0, 0) if m else p for p, m in zip(px, hair)]
            body_img = Image.new("RGBA", (w, h))
            body_img.putdata(rest)
            # 叠回去逐像素比对（两层像素不重叠，叠完应和原图完全一样）
            back = Image.alpha_composite(body_img, hair_img)
            diff = sum(1 for a, b in zip(back.getdata(), px) if a != b and not (a[3] == 0 and b[3] == 0))
            report[hero]["sheets"][sheet] = {"hair_px": sum(hair), "diff_px": diff}
            if debug and sheet in ("walk", "work_axe", "fishcast", "pose", "carry", "work_eat"):
                vis = body.copy()
                vp = vis.load()
                for i, m in enumerate(hair):
                    if m:
                        vp[i % w, i // w] = (255, 0, 255, 255)
                vis.save(debug / f"{hero}_{sheet}_mask.png")
            if write:
                hair_img.save(d / f"{sheet}_hair.png")
                body_img.save(f)
    print(json.dumps(report, ensure_ascii=False, indent=1))
    if debug:
        (debug / "split_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
