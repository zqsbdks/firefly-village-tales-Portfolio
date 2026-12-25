"""底身＋独立部件出图 → 换装部件（2026-11-17 主管定：不再从整张图里按颜色拆）。
同一个 ChatGPT 对话里依次出三张排法相同的图：底身（光头、白色贴身内衣）、只有头发和眼镜、只有衣服和裤子。
1. 底身图逐格对到游戏里这张表的身体帧（默认形象叠好的轮廓）：在 ±S 像素、缩放范围里找轮廓重合最好的位置和缩放；
2. 头发眼镜图、衣裤图在每格用同一个位置和缩放（同一对话出的三张排法一样），就一定和身体对得上；
3. 分层：头发图里红色系是眼镜 face，其余深色是头发 hair（原色）；衣裤图里绿色系是上衣 top、其余是下装 bottom，
   都转成灰度模板（游戏里乘默认色 93a34d／57585e 还原），描边一起带走；
4. 每层去掉不到 3 像素的碎块、封住被包住的小洞；写进 parts/<部位>_<件号>/<表名>_<层>.png。
另出 4 倍放大检查图（按默认色叠在身体层上）。

用法：uv run --offline --with pillow python tools/art/characters/layer_from_base.py <角色目录> <表名> <底身图> <头发眼镜图> <衣裤图>
      <列数> <检查图输出目录> [--cells 打包的 cells.json] [--ids hair=02,top=02,bottom=02,face=01]
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_outfit import unmagenta  # noqa: E402
from parts_clean import drop_specks, seal  # noqa: E402

CELL = 224
TINT = {"top": (0x93, 0xa3, 0x4d), "bottom": (0x57, 0x58, 0x5e)}


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def mask(im):
    a = im.getchannel("A")
    return a.point(lambda v: 255 if v > 128 else 0)


def iou(a, b):
    from PIL import ImageChops
    inter = ImageChops.multiply(a, b).getbbox()
    if inter is None:
        return 0.0
    ai = sum(1 for v in a.getdata() if v)
    bi = sum(1 for v in b.getdata() if v)
    ii = sum(1 for x, y in zip(a.getdata(), b.getdata()) if x and y)
    return ii / max(1, ai + bi - ii)


def gen_cells(im, cols, rows):
    W, H = im.size
    cw = W // cols
    out = []
    for r in range(rows):
        row = []
        for c in range(cols):
            row.append(im.crop((c * cw, r * cw * H // H * 0 + r * (H // rows), (c + 1) * cw, (r + 1) * (H // rows))))
        out.append(row)
    return out


def fit_cell(gen, target, base_scale):
    """gen：底身这一格（RGBA，去了品红）；target：游戏里这一格叠好的人。返回 (缩放, dx, dy)。"""
    tb = mask(target).getbbox()
    gb = mask(gen).getbbox()
    if not tb or not gb:
        return base_scale, 0, 0
    tm = mask(target)
    k0 = (tb[3] - tb[1]) / max(1, gb[3] - gb[1])  # 按人的身高定缩放
    best = (-1, k0, 0, 0)
    for k in [k0 * f for f in (0.95, 0.975, 1.0, 1.025, 1.05)]:
        g = gen.resize((max(1, round(gen.width * k)), max(1, round(gen.height * k))), Image.LANCZOS)
        gm = mask(g)
        gbb = gm.getbbox()
        # 先按脚底和水平中心对齐，再在 ±6 里找
        dx0 = (tb[0] + tb[2]) // 2 - (gbb[0] + gbb[2]) // 2
        dy0 = tb[3] - gbb[3]
        for dy in range(dy0 - 6, dy0 + 7, 2):
            for dx in range(dx0 - 6, dx0 + 7, 2):
                canvas = Image.new("L", target.size)
                canvas.paste(gm, (dx, dy))
                s = iou(canvas, tm)
                if s > best[0]:
                    best = (s, k, dx, dy)
    return best[1], best[2], best[3]


def place(gen, k, dx, dy, size):
    g = gen.resize((max(1, round(gen.width * k)), max(1, round(gen.height * k))), Image.LANCZOS)
    c = Image.new("RGBA", size)
    c.alpha_composite(g, (max(0, dx), max(0, dy)), (max(0, -dx), max(0, -dy)))
    return c


def gray(im, tint):
    px = list(im.getdata())
    out = []
    for p in px:
        if p[3] < 40:
            out.append((0, 0, 0, 0))
            continue
        # 灰度 = 这一点亮度 / 默认色亮度（乘回默认色就还原），封顶 255
        l = 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]
        lt = 0.299 * tint[0] + 0.587 * tint[1] + 0.114 * tint[2]
        g = min(255, round(l / lt * 255))
        out.append((g, g, g, p[3]))
    o = Image.new("RGBA", im.size)
    o.putdata(out)
    return o


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    hero, sheet, base_p, hair_p, cloth_p, cols, check = args[:7]
    cols = int(cols)
    hero = Path(hero)
    opts = {}
    if "--ids" in sys.argv:
        opts = dict(kv.split("=") for kv in sys.argv[sys.argv.index("--ids") + 1].split(","))
    ids = {"hair": opts.get("hair", "02"), "top": opts.get("top", "02"), "bottom": opts.get("bottom", "02"), "face": opts.get("face", "01")}
    body = Image.open(hero / f"{sheet}_body.png").convert("RGBA")
    W, H = body.size
    n = W // CELL
    target_full = Image.new("RGBA", body.size)
    for l in ("body", "bottom", "top", "shoes", "hair"):
        p = hero / f"{sheet}_{l}.png"
        if p.exists():
            target_full.alpha_composite(Image.open(p).convert("RGBA"))
    default_hair = Image.open(hero / f"{sheet}_hair.png").convert("RGBA")
    default_cloth = Image.open(hero / f"{sheet}_top.png").convert("RGBA")
    default_cloth.alpha_composite(Image.open(hero / f"{sheet}_bottom.png").convert("RGBA"))
    # 底身、衣裤可以给 “-”：只做头发眼镜（衣裤走 cloth_template.py 的模板做法）
    blank = Image.new("RGB", Image.open(hair_p).size, (255, 0, 255))
    gens = [unmagenta(Image.open(p).convert("RGB")) if p != "-" else unmagenta(blank) for p in (base_p, hair_p, cloth_p)]
    only_hair = cloth_p == "-"
    gw, gh = gens[0].size
    gcw = gw // cols
    grows = 4
    gch = gh // grows
    base_scale = CELL / gcw * 0.9
    layers = {k: Image.new("RGBA", body.size) for k in ("hair", "face", "top", "bottom")}
    report = []
    for r in range(4):
        for f in range(n):
            gx, gy = f, r
            crops = [g.crop((gx * gcw, gy * gch, (gx + 1) * gcw, (gy + 1) * gch)) for g in gens]
            sq = max(gcw, gch)
            crops = [Image.new("RGBA", (sq, sq)) for _ in crops] if False else crops
            target = target_full.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL))
            k, dx, dy = fit_cell(crops[0], target, base_scale)
            report.append([r, f, round(k, 3), dx, dy])
            # 头发眼镜单独对：生成图头身比和游戏不同，按游戏里默认头发这一格的宽度和头顶、左右中心对齐
            dh = mask(default_hair.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL))).getbbox()
            gh = mask(crops[1]).getbbox()
            if dh and gh:
                kh = (dh[2] - dh[0]) / max(1, gh[2] - gh[0]) * 1.04
                hdx = round((dh[0] + dh[2]) / 2 - (gh[0] + gh[2]) / 2 * kh)
                hdy = round(dh[1] - gh[1] * kh) - 1
                hair_c = place(crops[1], kh, hdx, hdy, (CELL, CELL))
            else:
                hair_c = place(crops[1], k, dx, dy, (CELL, CELL))
            # 衣裤也单独对：按游戏里默认上衣＋下装这一格的范围，高度定缩放、下沿（裤脚）和左右中心对齐
            dc = mask(default_cloth.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL))).getbbox()
            gc = mask(crops[2]).getbbox()
            if dc and gc:
                kc = (dc[3] - dc[1]) / max(1, gc[3] - gc[1])
                cdx = round((dc[0] + dc[2]) / 2 - (gc[0] + gc[2]) / 2 * kc)
                cdy = round(dc[3] - gc[3] * kc)
                cloth_c = place(crops[2], kc, cdx, cdy, (CELL, CELL))
            else:
                cloth_c = place(crops[2], k, dx, dy, (CELL, CELL))
            hp = hair_c.load()
            cp = cloth_c.load()
            h_im, f_im, t_im, b_im = (Image.new("RGBA", (CELL, CELL)) for _ in range(4))
            hpx, fpx, tpx, bpx = h_im.load(), f_im.load(), t_im.load(), b_im.load()
            for y in range(CELL):
                for x in range(CELL):
                    p = hp[x, y]
                    if p[3] > 60:
                        h, s, v = hsv(p)
                        if (h <= 0.06 or h >= 0.85) and s > 0.45 and v > 0.3:
                            fpx[x, y] = p
                        else:
                            hpx[x, y] = p
                    q = cp[x, y]
                    if q[3] > 60:
                        h, s, v = hsv(q)
                        if 0.12 <= h <= 0.3 and s > 0.25:
                            tpx[x, y] = q
                        else:
                            bpx[x, y] = q
            # 眼镜按眼睛对位：生成图头发比例和游戏不同，眼镜跟头发一起放常会落到嘴边。
            # 身体层头部（上衣以上）里不挨透明的深色像素就是眼睛；镜片中心（侧面只取朝脸那一侧 60%）移到眼睛中心
            if dc and r != 1:
                bc = body.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)).load()
                eyes = []
                for y in range(1, dc[1]):
                    for x in range(1, CELL - 1):
                        p = bc[x, y]
                        if p[3] > 200 and max(p[:3]) < 95 and all(bc[x + a, y + b][3] > 200 for a in (-1, 0, 1) for b in (-1, 0, 1)):
                            eyes.append((x, y))
                lens = [(x, y) for y in range(CELL) for x in range(CELL) if fpx[x, y][3] > 60]
                if len(eyes) >= 3 and lens:
                    lx0, lx1 = min(q[0] for q in lens), max(q[0] for q in lens)
                    if r == 2:
                        lens = [q for q in lens if q[0] <= lx0 + (lx1 - lx0) * 0.6]
                    elif r == 3:
                        lens = [q for q in lens if q[0] >= lx1 - (lx1 - lx0) * 0.6]
                    ex = sum(q[0] for q in eyes) / len(eyes)
                    ey = sum(q[1] for q in eyes) / len(eyes)
                    sx = round(ex - sum(q[0] for q in lens) / len(lens))
                    sy = round(ey - sum(q[1] for q in lens) / len(lens))
                    f_im = f_im.transform((CELL, CELL), Image.AFFINE, (1, 0, -sx, 0, 1, -sy), resample=Image.NEAREST)
                    fpx = f_im.load()
                    report[-1] += [sx, sy]
                    # 新发型刘海比默认长、会盖住眼睛：眼睛那一片（左右各放 6 像素）从眼睛上沿往下、默认头发没盖的脸上，剪掉新头发
                    dcell = default_hair.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)).load()
                    ex0, ex1 = min(q[0] for q in eyes) - 6, max(q[0] for q in eyes) + 6
                    ey0 = min(q[1] for q in eyes) - 1
                    for y in range(ey0, dc[1]):
                        for x in range(max(0, ex0), min(CELL, ex1 + 1)):
                            if hpx[x, y][3] > 0 and bc[x, y][3] > 200 and dcell[x, y][3] < 60:
                                hpx[x, y] = (0, 0, 0, 0)
            # 默认头发层里拆错进去的鞋（侧面帧的鞋在头发层），换发型会把鞋一起换掉：衣服下半截以下的默认头发像素原样留在新头发层
            if dc:
                dhp = default_hair.crop((f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)).load()
                for y in range((dc[1] + dc[3]) // 2, CELL):
                    for x in range(CELL):
                        if dhp[x, y][3] > 0:
                            hpx[x, y] = dhp[x, y]
            for name, im in (("hair", h_im), ("face", f_im), ("top", t_im), ("bottom", b_im)):
                layers[name].alpha_composite(im, (f * CELL, r * CELL))
    # 衣裤描边：深色像素归到相邻多数那一层（上衣、下装交界的线按上下分）
    layers["top"] = gray(layers["top"], TINT["top"])
    layers["bottom"] = gray(layers["bottom"], TINT["bottom"])
    for name, im in layers.items():
        if only_hair and name in ("top", "bottom"):
            continue
        drop_specks(im, 3)
        if name != "face":
            seal(im)
        slot = {"hair": "hair", "face": "face", "top": "top", "bottom": "bottom"}[name]
        out = hero / "parts" / f"{slot}_{ids[slot]}" / f"{sheet}_{name}.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        im.save(out)
    # hairskin：新发型用不到默认头发挖掉的洞（底身是光头），给一张空的，免得旧的残留
    Image.new("RGBA", body.size).save(hero / "parts" / f"hair_{ids['hair']}" / f"{sheet}_hairskin.png")
    # 检查图
    comp = Image.new("RGBA", body.size, (183, 201, 138, 255))
    comp.alpha_composite(body)
    for name in ("bottom", "top"):
        im = Image.open(hero / "parts" / f"{name}_{ids[name]}" / f"{sheet}_{name}.png").convert("RGBA") if only_hair and (hero / "parts" / f"{name}_{ids[name]}" / f"{sheet}_{name}.png").exists() else layers[name]
        t = TINT[name]
        im = Image.merge("RGBA", [b.point(lambda v, k=k: v * k // 255) for b, k in zip(im.split()[:3], t)] + [im.getchannel("A")])
        comp.alpha_composite(im)
    shoes = hero / f"{sheet}_shoes.png"
    if shoes.exists():
        s = Image.open(shoes).convert("RGBA")
        s = Image.merge("RGBA", [b.point(lambda v, k=k: v * k // 255) for b, k in zip(s.split()[:3], (0x6a, 0x4a, 0x2f))] + [s.getchannel("A")])
        comp.alpha_composite(s)
    comp.alpha_composite(layers["hair"])
    comp.alpha_composite(layers["face"])
    rows = []
    sheet_im = Image.new("RGBA", (n * 120, 680))
    for r in range(4):
        for f in range(n):
            sheet_im.alpha_composite(comp.crop((f * CELL + 52, r * CELL + 54, f * CELL + 172, r * CELL + 224)), (f * 120, r * 170))
    Path(check).mkdir(parents=True, exist_ok=True)
    sheet_im.resize((sheet_im.width * 4, sheet_im.height * 4), Image.NEAREST).save(Path(check) / f"{sheet}_x4.png")
    print(json.dumps(report))


if __name__ == "__main__":
    main()
