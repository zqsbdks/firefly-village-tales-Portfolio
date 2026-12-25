"""把 ChatGPT 画的主角一整套工具动作（默认形象、品红底，4 行×N 帧）拆成 work_<工具>_<层>.png（2026-11-16 镰刀重做）。

每行用最后一帧（站好）和原图同一行第 0 帧对位，一行用同一个位移和缩放（动作连贯，不逐帧跳）。
层：body（皮肤、脸、手、木柄，衣服下补米白打底）、hair（原色，按原图头发平均色校色）、top、bottom、shoes（灰度模板，
按原图这一层的中位灰度校准）、metal（刀刃：冷灰低饱和，灰度模板，按原图金属层校准，程序按工具等级染色）。

用法：uv run --offline --with pillow python tools/art/characters/split_work.py <生成图> <角色目录> <工具> <帧数> [--hit 打中第几帧] [--debug 目录]
顺手重算 anchors.json 里这把工具的每帧头顶位置和每个方向的打中点。
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compose_hero import compose  # noqa: E402
from fit_outfit import best_fit, unmagenta  # noqa: E402
from split_seated import split_cell  # noqa: E402

CELL = 224


def hsv(p):
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return h * 360, s, v


def median(vals):
    vals = sorted(vals)
    return vals[len(vals) // 2] if vals else 0


def main():
    args = sys.argv[1:]
    debug = None
    if "--debug" in args:
        i = args.index("--debug")
        debug = Path(args[i + 1])
        del args[i:i + 2]
    hit = 2
    force_scale = 0.0
    cols = 0
    if "--cols" in args:  # 生成图一行实际排了几格（3 帧占 4 格宽时给 4）
        i = args.index("--cols")
        cols = int(args[i + 1])
        del args[i:i + 2]
    if "--rows" in args:  # 下面按 sys.argv 读，这里只从位置参数里去掉
        i = args.index("--rows")
        del args[i:i + 2]
    if "--scale" in args:  # 量出来不准时手动指定（和走路图并排看）
        i = args.index("--scale")
        force_scale = float(args[i + 1])
        del args[i:i + 2]
    if "--hit" in args:
        i = args.index("--hit")
        hit = int(args[i + 1])
        del args[i:i + 2]
    gen_path, hero_dir, tool, nframes = args
    nframes = int(nframes)
    hero = Path(hero_dir)
    gender = "female" if "female" in hero.name else "male"
    sheet = f"work_{tool}"
    old = {k: Image.open(hero / f"{sheet}_{k}.png").convert("RGBA") for k in ("body", "hair", "top", "bottom", "shoes", "metal") if (hero / f"{sheet}_{k}.png").exists()}
    old_full = compose(hero, sheet, layers=["body", "hair", "bottom", "top", "shoes", "metal"])
    raw = Image.open(gen_path).convert("RGB")
    W, H = raw.size
    # 找 4 行人物的上下范围
    m = unmagenta(raw)
    a = m.getchannel("A")
    occ = [any(a.getpixel((x, y)) > 100 for x in range(0, W, 3)) for y in range(H)]
    bands, y = [], 0
    while y < H:
        if occ[y]:
            s0 = y
            while y < H and occ[y]:
                y += 1
            if y - s0 > 30:
                bands.append((s0, y))
        y += 1
    # --rows 0,3：生成图只画了其中几个方向（按顺序对到这几行），其余方向的行留空
    want = list(range(4))
    if "--rows" in sys.argv:
        want = [int(v) for v in sys.argv[sys.argv.index("--rows") + 1].split(",")]
    if len(bands) < len(want):
        raise SystemExit(f"只找到 {len(bands)} 行人物")
    bands = [bands[want.index(r)] if r in want else None for r in range(4)]
    cw = W // (cols or nframes)
    out = {k: Image.new("RGBA", (nframes * CELL, 4 * CELL)) for k in ("body", "hair", "top", "bottom", "shoes", "metal")}
    report = []
    cells = {}
    body_only = compose(hero, sheet, layers=["body", "hair", "bottom", "top", "shoes"])  # 不叠刀刃，量人的左右位置
    walk_only = compose(hero, "walk", layers=["body", "hair", "bottom", "top", "shoes"])

    def person_box(im, drop_metal):
        a = im.load()
        pts = []
        for y in range(im.height):
            for x in range(im.width):
                p = a[x, y]
                if p[3] <= 128:
                    continue
                if drop_metal:
                    hh, ss, vv = hsv(p)
                    if vv > 0.42 and (ss < 0.06 or (170 <= hh <= 260 and ss < 0.22)):
                        continue
                pts.append((x, y))
        top = min(y for _, y in pts)
        bot = max(y for _, y in pts)
        head = [x for x, y in pts if y < top + (bot - top) / 4]
        return top, bot, sum(head) / len(head)

    rows = []
    for r, band in enumerate(bands[:4]):
        if band is None:
            rows.append(None)
            continue
        y0, y1 = band
        cy = (y0 + y1) // 2
        crops = [m.crop((i * cw, cy - cw // 2, (i + 1) * cw, cy + cw // 2)).resize((CELL, CELL), Image.LANCZOS) for i in range(nframes)]
        _, _, rcx = person_box(body_only.crop((0, r * CELL, CELL, (r + 1) * CELL)), False)
        # 身高按走路图的站姿（朝下、朝上第 0 帧，侧面第 2 帧两腿并拢）；脚底对到工具图的脚底线（格底往上 WORK_FOOT=28）
        wf = 0 if r < 2 else 2
        wt, wbt, _ = person_box(walk_only.crop((wf * 96, r * 128, wf * 96 + 96, (r + 1) * 128)), False)
        gt, gbt, _ = person_box(crops[-1], True)
        rows.append((crops, CELL - 28 - (wbt - wt), CELL - 28, rcx, (wbt - wt) / max(1, gbt - gt)))
    live = [x for x in rows if x is not None]
    sc = sorted(x[4] for x in live)[len(live) // 2]  # 四行同一个缩放（生成图里人一样大）
    if force_scale:
        sc = force_scale
    sw = round(CELL * sc)
    for r, row in enumerate(rows):
        if row is None:
            continue
        crops, rt, rbt, rcx, row_sc = row
        if not force_scale:  # 每行按走路图同朝向的站姿各自对齐（生成图里各行人的大小不一定一样）
            sc = row_sc
            sw = round(CELL * sc)
        scaled = [c.resize((sw, sw), Image.LANCZOS) for c in crops]
        _, sbt, scx = person_box(scaled[-1], True)
        ox, oy = round(rcx - scx), rbt - sbt
        for i, g2 in enumerate(scaled):
            canvas = Image.new("RGBA", (CELL, CELL))
            canvas.paste(g2, (ox, oy), g2)
            cells[(i, r)] = canvas
        _, _, _, iou, _ = best_fit(old_full.crop((0, r * CELL, CELL, (r + 1) * CELL)), cells[(nframes - 1, r)])
        report.append({"row": r, "scale": round(sc, 3), "row_scale": round(rows[r][4], 3), "dx": ox, "dy": oy, "iou_stand": round(iou, 3)})
    # 刀刃：冷灰低饱和的亮色块（和米白衣服按色相分开）先拿出来
    metal_px = {}
    for (i, r), c in cells.items():
        px = list(c.getdata())
        mask = []
        for p in px:
            if p[3] < 100:
                mask.append(False)
                continue
            hh, ss, vv = hsv(p)
            mask.append(vv > 0.42 and (ss < 0.06 or (170 <= hh <= 260 and ss < 0.22)))
        metal_px[(i, r)] = mask
        stripped = [(0, 0, 0, 0) if mk else p for p, mk in zip(px, mask)]
        c2 = Image.new("RGBA", c.size)
        c2.putdata(stripped)
        layers = split_cell(c2, gender)
        ml = Image.new("RGBA", c.size)
        ml.putdata([p if mk else (0, 0, 0, 0) for p, mk in zip(px, mask)])
        layers["metal"] = ml
        for k, im in layers.items():
            out[k].alpha_composite(im, (i * CELL, r * CELL))
    # 校色：头发按原图头发平均色；衣服、鞋、金属模板按原图这一层的中位灰度
    def opaque(im):
        return [p for p in im.getdata() if p[3] > 200]
    if "hair" in old:
        tgt = [sum(p[k] for p in opaque(old["hair"])) / max(1, len(opaque(old["hair"]))) for k in range(3)]
        cur = [sum(p[k] for p in opaque(out["hair"])) / max(1, len(opaque(out["hair"]))) for k in range(3)]
        ratio = [tgt[k] / max(1, cur[k]) for k in range(3)]
        out["hair"].putdata([tuple(min(255, int(p[k] * ratio[k])) for k in range(3)) + (p[3],) if p[3] else p for p in out["hair"].getdata()])
    for k in ("top", "bottom", "shoes", "metal"):
        if k not in old:
            continue
        tgt = median([p[0] for p in opaque(old[k])])
        cur = median([p[0] for p in opaque(out[k])]) if k != "metal" else median([sum(p[:3]) // 3 for p in opaque(out[k])])
        f = tgt / max(1, cur)
        out[k].putdata([(min(255, int((sum(p[:3]) // 3 if k == "metal" else p[0]) * f)),) * 3 + (p[3],) if p[3] else p for p in out[k].getdata()])
    for k, im in out.items():
        im.save(hero / f"{sheet}_{k}.png")
    # 锚点：每帧头顶（头发和身体最上一行的中点）、每个方向的打中点（--hit 那帧刀刃的中心）
    anchors_path = hero / "anchors.json"
    anchors = json.loads(anchors_path.read_text(encoding="utf-8")) if anchors_path.exists() else {}
    heads, hits = [], []
    person = Image.alpha_composite(out["body"], out["hair"])
    for r in range(4):
        for i in range(nframes):
            c = person.crop((i * CELL, r * CELL, (i + 1) * CELL, (r + 1) * CELL)).getchannel("A")
            bb = c.point(lambda v: 255 if v > 128 else 0).getbbox()
            xs = [x for x in range(CELL) if c.getpixel((x, bb[1] + 1)) > 128] if bb else []
            heads.append([float(sum(xs) / len(xs)) if xs else 112.0, float(bb[1]) if bb else 96.0])
        mc = out["metal"].crop((hit * CELL, r * CELL, (hit + 1) * CELL, (r + 1) * CELL)).getchannel("A")
        pts = [(x, y) for y in range(CELL) for x in range(CELL) if mc.getpixel((x, y)) > 128]
        hits.append([round(sum(x for x, _ in pts) / len(pts), 1), round(sum(y for _, y in pts) / len(pts), 1)] if pts else [112.0, 196.0])
    anchors[sheet] = heads
    anchors[sheet + "_hit"] = hits
    anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1), encoding="utf-8")
    if debug:
        debug.mkdir(parents=True, exist_ok=True)
        (debug / f"{hero.name}_{sheet}.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    print(hero.name, report)


if __name__ == "__main__":
    main()
