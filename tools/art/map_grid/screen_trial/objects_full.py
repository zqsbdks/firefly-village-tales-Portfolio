# 商店街全图（候选 A）· 摆东西：读 full_layout 的清单，出 assets/full/map.json 和影子图。
# "new:名字" 的件从一屏试做的网页原图切（objects.py 的去底和比例尺型号框），其余是游戏现有素材，按原尺寸摆。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/objects_full.py
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import objects as O  # noqa: E402
import full_layout as FL  # noqa: E402

OUT = HERE / "assets/full"
T = 64
WIDE = "obj_stalls_wide.png"
NEW = {  # 名字: (原图, 取框, 型号)
    "神木": ("obj_shinboku.png", None, "神木"), "告示板": (O.PROPS, (1076, 90, 1440, 460), "告示板"),
    "长椅": (O.ST, O.BENCH, "长椅"), "路灯": (O.PROPS, (710, 530, 824, 940), "路灯"), "花盆": (O.PROPS, (1130, 630, 1370, 880), "花盆"),
    "码头": (O.BD, (1040, 290, 1444, 780), "码头"), "石桥": (O.BD, (94, 210, 904, 810), "石桥"),
    "树A": (O.PL, O.TREE_A, "树"), "树B": (O.PL, O.TREE_B, "树"), "大灌木": (O.PL, O.BUSH_L, "大灌木"), "小灌木": (O.PL, O.BUSH_S, "小灌木"),
    "白花": (O.PL, O.FLOWER, "白花"), "菜摊": (WIDE, (40, 70, 1080, 660), "早市摊"), "果摊": (WIDE, (1100, 70, 2140, 660), "早市摊"),
}
O.MODELS["早市摊"] = (4, 2.4)          # 11-23 用户说摊子太窄：改 4 格宽、柜台摆五篮（比例尺同步改）
O.MODELS["石桥"] = (7.0, None)        # 中桥横跨泉川 5 格宽的水面，两头各搭一格岸


def make_new(name, cache):
    src, box, model = NEW[name]
    if src not in cache: cache[src] = O.cut_magenta(O.RAW / src)
    rgba = cache[src]
    if box is None:
        bxs = O.pieces(rgba)
        piece = O.trim(rgba[max(bxs, key=lambda s: (s[0].stop - s[0].start) * (s[1].stop - s[1].start))])
    else:
        x0, y0, x1, y1 = box
        piece = O.trim(rgba[y0:y1, x0:x1])
    w, h = O.fit(piece, model, src)
    fn = f"new_{name}.png"
    Image.fromarray(piece, "RGBA").resize((w, h), Image.LANCZOS).save(OUT / fn)
    return fn


LEDGE = HERE.parents[3] / "assets/map_shop_street/spring"


def make_wall(name, x0, x1):
    """一段台地石垣：左端件 + 直段件接长（最后一段按需要的长度截）+ 右端件，拼成一张图。"""
    L = Image.open(LEDGE / "ledge_end_l.png").convert("RGBA")
    S = Image.open(LEDGE / "ledge_straight.png").convert("RGBA")
    R = Image.open(LEDGE / "ledge_end_r.png").convert("RGBA")
    w = round((x1 - x0) * T)
    h = max(L.height, S.height, R.height)
    img = Image.new("RGBA", (w, h))
    mid0, mid1 = L.width, w - R.width
    x = mid0
    while x < mid1:
        seg = S.crop((0, 0, min(S.width, mid1 - x), S.height))
        img.alpha_composite(seg, (x, h - S.height))
        x += seg.width
    img.alpha_composite(L, (0, h - L.height))
    img.alpha_composite(R, (w - R.width, h - R.height))
    fn = f"wall_{name}.png"
    img.save(OUT / fn)
    return fn


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    a = FL.raw()
    items = FL.houses(a) + FL.walls() + FL.yard_fences() + FL.fields() + FL.forests(a) + FL.props()
    for it in items:
        if "wall" in it: it["file"] = "wall:" + make_wall(it["name"], *it["wall"])
    market = "market" in sys.argv[1:]                             # 加参数 market：出周六早市那一层（摊子）一起摆的 map_market.json
    if market: items += FL.market()
    cache, made = {}, {}
    stall_k = 0
    standing, flat, shadows = [], [], []
    for it in items:
        f = it["file"]
        if f.startswith("new:"):
            nm = f[4:]
            if nm == "早市摊":
                nm = "菜摊" if stall_k % 2 == 0 else "果摊"
                stall_k += 1
            if nm not in made: made[nm] = make_new(nm, cache)
            f = made[nm]
        elif f.startswith("wall:"):
            f = f[5:]
        else:
            f = "../" + f                                         # 相对 assets/full
        p = (OUT / f).resolve()
        if not p.exists():
            print("缺图", it["name"], p)
            continue
        wpx, hpx = Image.open(p).size
        x, y = it["x"] * T, it["y"] * T
        if it.get("kind") == "flat":
            flat.append(dict(name=it["name"], file=f, x=round(x - wpx / 2), y=round(y - hpx)))
            continue
        standing.append(dict(name=it["name"], file=f, x=round(x), y=round(y)))
        k = it.get("kind")
        if k in ("house",): shadows.append((x, y - 6, wpx * 0.5, 30, 0.40))
        elif k in ("tree", "forest"): shadows.append((x, y - 6, wpx * 0.36, 22, 0.32))
        elif k in ("fence", "crop", "wall"): pass
        else: shadows.append((x, y - 4, wpx * 0.42, 14, 0.28))
    # 台地土崖（第十版：星露谷那样的格子图块套件，cliff_tiles.py 按列摆 cliffkit 件）；贴地摆在最下面
    #（台上的东西本来就在崖后面，台下的东西画在崖面前面）。崖面两行是挡路格。
    import cliff_tiles as CT
    Hc, Wc = FL.raw().shape
    layer, feet, tops, block, ends = CT.render(Wc, Hc)
    Image.fromarray(layer, "RGBA").save(OUT / "cliff_layer.png")
    del layer
    flat.insert(0, dict(name="土崖", file="cliff_layer.png", x=0, y=0))
    # 崖边检查：站着的东西脚在崖脚下 1.2 格内且图压到崖面（挡崖脚），或脚在崖沿上 1 格内（站在崖边上）
    foot_x = {}
    for (n, cx), yb in feet.items():
        for x in range(cx * T, cx * T + T, 8): foot_x.setdefault(x, []).append((yb, tops[(n, cx)]))
    near = []
    for st in standing:
        try:
            w, h = Image.open((OUT / st["file"]).resolve()).size
        except Exception:
            continue
        for x in range(st["x"] - w // 3, st["x"] + w // 3, 8):
            for yb, yt in foot_x.get(x - x % 8, []):
                if yb <= st["y"] <= yb + 77 and st["y"] - h * 0.6 < yb:
                    near.append((st["name"], "挡崖脚", round(st["x"] / T, 1), round(st["y"] / T, 1))); break
                if yt - 64 <= st["y"] <= yt + 8:
                    near.append((st["name"], "站崖沿", round(st["x"] / T, 1), round(st["y"] / T, 1))); break
            else:
                continue
            break
    print("崖边检查", near or "无")
    hero = OUT / "hero_front.png"
    Image.open(O.ASSETS / "hero_front.png").save(hero)
    for k, (fx, fy) in enumerate(FL.PEOPLE):
        standing.append(dict(name=f"人{k}", file="hero_front.png", x=round(fx * T), y=round(fy * T)))
        shadows.append((fx * T, fy * T - 2, 26, 9, 0.30))
    H, W = FL.raw().shape
    sh = Image.new("L", (W * T, H * T), 0)
    dr = ImageDraw.Draw(sh)
    for x, y, rx, ry, al in shadows:
        dr.ellipse([x - rx, y - ry, x + rx, y + ry], fill=int(255 * al))
    for (_n, cx), yb in feet.items():                             # 崖脚一道淡影子（崖图块自己画了贴地暗影，这里只压一点）
        for d in range(0, 20, 2):
            dr.line([(cx * T, yb + d), (cx * T + T, yb + d)], fill=int(255 * 0.30 * (1 - d / 20)))
    sh = sh.filter(ImageFilter.GaussianBlur(6))
    shadow = Image.new("RGBA", (W * T, H * T), (20, 30, 20, 0))
    shadow.putalpha(sh)
    shf = "shadow_market.png" if market else "shadow.png"
    shadow.save(OUT / shf)
    m = dict(w=W, h=H, base="base.png", overlay="overlay_map.png", water_mask="water_mask.png", shadow=shf,
             flat=flat, standing=standing, collision=[], cliff_block=sorted(set(block)))
    json.dump(m, open(OUT / ("map_market.json" if market else "map.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    from collections import Counter
    print("摆了", len(standing) + len(flat), "件：", dict(Counter(s["name"] for s in standing + flat).most_common(12)))
    for nm, fn in made.items():
        im = Image.open(OUT / fn)
        print(f"  {nm}：{round(im.width / T, 2)}×{round(im.height / T, 2)} 格")


if __name__ == "__main__":
    main()
