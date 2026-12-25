"""把 ChatGPT 画的主角坐卧整张图（默认形象，人画在纯绿占位凳/床垫上）拆成分层的 sit_*/lie_* 图和 cat_anchors.json（2026-11-16）。

输入：生成图（品红底、绿色占位）、底稿目录（seat_guides.py 的 guides.json）、类型 sit 或 lie、角色目录、性别。
每格：去品红、量绿色占位（凳面顶边中点 → seat；床垫 → 头的位置按底稿）、去绿色，按颜色分层：
  hair  —— split_hair.py 的头发判断（棕色大块＋高光＋描边），原色
  bottom —— 藏青（色相 195～255），灰度模板 ÷ 3e4f78
  top    —— 米白 T 恤（低饱和、亮），灰度模板 ÷ eee5cf
  shoes  —— 头发以外的棕色块（靴子），灰度模板 ÷ 6a4a2f
  body   —— 其余（皮肤、脸、手）；衣服、鞋下面补米白打底（换衣服时露不出洞）
写：<角色目录>/<sit_low|sit_low_in|…|lie|lie_edge|lie_in>_<层>.png（4 格横排，128×128）和 cat_anchors.json。

用法：uv run --offline --with pillow python tools/art/characters/split_seated.py <生成图> <底稿目录> sit|lie <角色目录> [--debug 目录]
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_outfit import unmagenta  # noqa: E402
from split_hair import split as split_hair  # noqa: E402

TINT = {"top": (0xee, 0xe5, 0xcf), "bottom": (0x3e, 0x4f, 0x78), "shoes": (0x6a, 0x4a, 0x2f)}
BASE = (247, 242, 230)
FACES = ["down", "up", "left", "right"]
ROWS = {"sit": ["sit_low", "sit_low_in", "sit_mid", "sit_mid_in", "sit_high", "sit_high_in"], "lie": ["lie", "lie_edge", "lie_in"]}
CAT_OF = {"sit_low": "low", "sit_mid": "mid", "sit_high": "high", "lie": "bed"}


def hsv(p):
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return h * 360, s, v


def comps(mask, w, h):
    seen = [False] * (w * h)
    out = []
    for i in range(w * h):
        if not mask[i] or seen[i]:
            continue
        st, c = [i], []
        seen[i] = True
        while st:
            j = st.pop()
            c.append(j)
            x, y = j % w, j // w
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    k = (y + dy) * w + x + dx
                    if 0 <= x + dx < w and 0 <= y + dy < h and mask[k] and not seen[k]:
                        seen[k] = True
                        st.append(k)
        out.append(c)
    return out


def split_cell(cell, gender):
    w, h = cell.size
    px = list(cell.getdata())
    _, hair = split_hair(cell, gender, (w, h))
    cls = ["hair" if m else "" for m in hair]
    navy = [p[3] > 100 and not cls[i] and 195 <= hsv(p)[0] <= 255 and hsv(p)[1] >= 0.2 and 0.12 <= hsv(p)[2] <= 0.8 for i, p in enumerate(px)]
    for c in comps(navy, w, h):
        if len(c) >= 15:
            for j in c:
                cls[j] = "bottom"
    # 头部范围（2026-11-17 主管定，所有动作表通用）：从头顶到头发下沿的每一行，取这一行头发和皮肤像素的最左到最右。
    # 范围里的浅色像素（牙齿、眼白、脸颊高光）一律不分进衣服层、留在身体层——换深色衣服时脸上才不会变色。
    # 按行取而不是取外框：肩膀比头宽，落在范围外，衣服不会被挖掉。
    hp = [i for i, c in enumerate(cls) if c == "hair"]
    spans = {}
    if hp:
        top, bot = min(i // w for i in hp), max(i // w for i in hp)
        for y in range(top, bot + 1):
            xs = [x for x in range(w) if cls[y * w + x] == "hair" or (px[y * w + x][3] > 100 and (lambda h, s_, v: h < 35 and 0.15 <= s_ <= 0.65 and v > 0.55)(*hsv(px[y * w + x])))]
            if xs: spans[y] = (min(xs), max(xs))
    def in_head(i):
        sp = spans.get(i // w)
        return sp is not None and sp[0] <= i % w <= sp[1]
    cream = [p[3] > 100 and not cls[i] and hsv(p)[1] < 0.2 and hsv(p)[2] > 0.62 and not in_head(i) for i, p in enumerate(px)]
    for c in comps(cream, w, h):
        if len(c) >= 30:
            for j in c:
                cls[j] = "top"
    brown = [p[3] > 100 and not cls[i] and (hsv(p)[0] <= 40 or hsv(p)[0] >= 350) and hsv(p)[1] >= 0.35 and 0.12 <= hsv(p)[2] <= 0.62 for i, p in enumerate(px)]
    for c in comps(brown, w, h):
        if len(c) >= 12:
            for j in c:
                cls[j] = "shoes"
    # 深色描边、半透明边：跟着相邻最多的那一类（衣服、鞋、头发），没有就归身体
    for _ in range(2):
        add = []
        for i, p in enumerate(px):
            if cls[i] or p[3] == 0:
                continue
            if not (max(p[:3]) < 90 or p[3] < 200):
                continue
            x, y = i % w, i // w
            cnt = {}
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if 0 <= x + dx < w and 0 <= y + dy < h:
                        c = cls[(y + dy) * w + x + dx]
                        if c:
                            cnt[c] = cnt.get(c, 0) + 1
            if cnt:
                best = max(cnt, key=cnt.get)
                if cnt[best] >= 2:
                    add.append((i, best))
        for i, c in add:
            cls[i] = c
    layers = {k: Image.new("RGBA", (w, h)) for k in ("body", "hair", "top", "bottom", "shoes")}
    L = {k: v.load() for k, v in layers.items()}
    for i, (p, c) in enumerate(zip(px, cls)):
        if p[3] == 0:
            continue
        x, y = i % w, i // w
        if c == "hair":
            L["hair"][x, y] = p
        elif c in TINT:
            t = TINT[c]
            v = max(0, min(255, round((p[0] / t[0] + p[1] / t[1] + p[2] / t[2]) / 3 * 255)))
            L[c][x, y] = (v, v, v, p[3])
            L["body"][x, y] = BASE + (p[3],)
        else:
            L["body"][x, y] = p
    return layers


def main():
    args = sys.argv[1:]
    debug = None
    if "--debug" in args:
        i = args.index("--debug")
        debug = Path(args[i + 1])
        del args[i:i + 2]
    gen_path, guide_dir, kind, hero_dir = args
    hero = Path(hero_dir)
    gender = "female" if "female" in hero.name else "male"
    guides = json.loads((Path(guide_dir) / "guides.json").read_text(encoding="utf-8"))
    C = guides["cell"][0]
    rows = ROWS[kind]
    W, H = 4 * C, len(rows) * C
    gen = Image.open(gen_path).convert("RGB")
    if kind == "lie":  # 出图是 576×384 补边后的放大版
        gen = gen.resize((576 * 2, 384 * 2), Image.LANCZOS).crop((0, 0, W * 2, H * 2))
    else:
        gen = gen.resize((W * 2, H * 2), Image.LANCZOS)
    # 量绿色占位（品红之前，绿色是实心的）
    gp = gen.load()
    green = Image.new("L", gen.size)
    gl = green.load()
    for y in range(gen.height):
        for x in range(gen.width):
            r, g, b = gp[x, y]
            if g > 170 and r < 120 and b < 120:
                gl[x, y] = 255
    rgba = unmagenta(gen)
    ra = rgba.load()
    for y in range(gen.height):
        for x in range(gen.width):
            if gl[x, y]:
                ra[x, y] = (0, 0, 0, 0)
            else:
                r, g, b, a = ra[x, y]
                if a and g > r + 40 and g > b + 40:  # 绿边
                    ra[x, y] = (0, 0, 0, 0)
    # 占位周围 3 像素内的混色边（绿＋品红混成的灰、紫、绿）和全图的紫红色残块去掉（人身上没有这个色相）
    from PIL import ImageFilter
    band = green.filter(ImageFilter.MaxFilter(7))
    bl = band.load()
    for y in range(gen.height):
        for x in range(gen.width):
            r, g, b, a = ra[x, y]
            if a == 0:
                continue
            hh, ss, vv = hsv((r, g, b))
            if 280 <= hh <= 330 and ss > 0.3:
                ra[x, y] = (0, 0, 0, 0)
            elif bl[x, y] and (ss < 0.08 or 270 <= hh <= 335 or 85 <= hh <= 155):
                ra[x, y] = (0, 0, 0, 0)
    small = rgba.resize((W, H), Image.BOX)
    green_small = green.resize((W, H), Image.BOX)
    anchors_path = hero / "cat_anchors.json"
    anchors = json.loads(anchors_path.read_text(encoding="utf-8")) if anchors_path.exists() else {}
    anchors["layers"] = ["body", "bottom", "top", "shoes", "hairskin", "hair", "face"]
    anchors["optional"] = ["hairskin", "face"]
    anchors["cell"] = [C, C]
    report = {}
    final_box = {}  # 最终帧量到的占位（过渡帧对齐到它）
    order = sorted(range(len(rows)), key=lambda i: 0 if rows[i] in CAT_OF else 1)
    for r in order:
        name = rows[r]
        base = name if name in CAT_OF else ("lie" if kind == "lie" else name[: -len("_in")])
        sheets = {k: Image.new("RGBA", (W, C)) for k in ("body", "hair", "top", "bottom", "shoes")}
        for c, face in enumerate(FACES):
            box = (c * C, r * C, c * C + C, r * C + C)
            cell = small.crop(box)
            gbox = green_small.crop(box).point(lambda v: 255 if v > 128 else 0).getbbox()
            shift = (0, 0)
            if base != name and gbox and (base, face) in final_box:
                fb = final_box[(base, face)]
                if kind == "sit":  # 凳面中点对齐
                    shift = (round((fb[0] + fb[2]) / 2 - (gbox[0] + gbox[2]) / 2), fb[1] - gbox[1])
                else:  # 床垫左上角对齐
                    shift = (fb[0] - gbox[0], fb[1] - gbox[1])
            if shift != (0, 0):
                moved = Image.new("RGBA", cell.size)
                moved.alpha_composite(cell, (max(0, shift[0]), max(0, shift[1])), (max(0, -shift[0]), max(0, -shift[1])))
                cell = moved
            layers = split_cell(cell, gender)
            for k, im in layers.items():
                sheets[k].alpha_composite(im, (c * C, 0))
            if base == name:
                final_box[(base, face)] = gbox
            g = guides[kind][name.replace("sit_", "")][face] if kind == "sit" else guides["lie"][name][face]
            fb = final_box.get((base, face)) or gbox
            if kind == "sit":
                seat = [round((fb[0] + fb[2]) / 2), fb[1]] if fb else g["seat"]
                entry = {"seat": seat, "feet": g.get("feet", 124)}
            elif fb:  # 头的位置按量到的床垫：竖床离上/下端 22，横床离头那一端 20
                cx, cy = round((fb[0] + fb[2]) / 2), round((fb[1] + fb[3]) / 2)
                entry = {"head": {"down": [cx, fb[1] + 22], "up": [cx, fb[3] - 22], "left": [fb[2] - 20, cy], "right": [fb[0] + 20, cy]}[face]}
            else:
                entry = {"head": g["head"]}
            report.setdefault(name, {})[face] = {"measured": list(gbox) if gbox else None, "shift": list(shift), **entry}
            if name in CAT_OF:
                anchors.setdefault(CAT_OF[name], {})[face] = entry
        for k, im in sheets.items():
            im.save(hero / f"{name}_{k}.png")
    anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1), encoding="utf-8")
    if debug:
        debug.mkdir(parents=True, exist_ok=True)
        (debug / f"{kind}_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
        small.save(debug / f"{kind}_cut.png")
    print(json.dumps(report, ensure_ascii=False)[:1500])


if __name__ == "__main__":
    main()
