# 一屏试做（2026-11-23）· 整张图的东西：去品红底、按样张里的宽度一次缩到最终像素、摆位置、画地面影子，出 assets/map.json。
# 去底：从画布四边往里连通的品红算背景（暖帘、遮阳篷的紫色不会被当成背景），贴背景的一圈像素再去品红残色。
# 位置照样张：样张像素 (sx, sy) = 地图像素 (sx+256, sy+128)；“脚”是物件底边中点，前后排序按脚的高度。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/objects.py
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = Path(__file__).parent
ROOT = HERE.parents[3]
RAW = ROOT / "art_work/screen_trial_20261123/raw"
ASSETS = HERE / "assets"
HERO = Path("F:/gg_api/验收证据/20261123_主角大小_现状/四向大小_男.png")
OX, OY = 256, 128
T = 64

# 大小一律按比例尺（docs/art/比例尺.md、config/outdoor_scale.json）的型号框：(宽格, 高格)，等比装进框里，同型号同一张图大小一样。
# 一边写 None 是只按另一边定（比例尺里“按地图设计”的房子、神木、桥、码头按宽；树按高）。
MODELS = {
    "早市摊": (3, 3),        # 比例尺没有：2026-11-23 主管定，同节日道具大件 3×3
    "告示板": (3, 3), "长椅": (2.5, 1.3), "路灯": (1, 3.5), "花盆": (0.8, 1),
    "树": (None, 5),         # 能砍树成熟约 5 格高；装饰小树同高
    "大灌木": (1.8, None), "小灌木": (1.2, None), "大叶草": (1.2, None), "白花": (1.2, None),   # 灌木和现有商店街灌木（1.4～2 格宽）相近
    "集会所": (11, None), "餐馆": (7.8, None), "神木": (8, None), "石桥": (5.5, None), "码头": (1.7, None),   # 按地图设计
}
ADULT_PX = 114                                        # 成人站姿高（config/character_heights.json adult_src）
# 名字, 原图, 原图里的取框（None = 整张最大的一块）, 型号, 脚在样张的位置（底边中点）, 摆法
PROPS, BD, ST, BE = "obj_props.png", "obj_bridge_dock.png", "obj_stalls_bench.png", "obj_bench.png"
STALL_VEG, STALL_FRUIT = (30, 80, 720, 650), (720, 80, 1420, 650)    # 按型号重画的两个摊子（原图 2172×724）：同一个架子，只换货物
BENCH = (1430, 260, 2160, 640)                                        # 同一张里按 2.5×1.3 重画的长椅
ITEMS = [
    ("集会所", "obj_jikaisho.png", None, "集会所", (383, 306), "stand"),
    ("餐馆", "obj_restaurant.png", None, "餐馆", (1093, 262), "stand"),
    ("神木", "obj_shinboku.png", None, "神木", (491, 734), "stand"),
    ("菜摊", ST, "STALL_VEG", "早市摊", (718, 905), "stand"),
    ("果摊", ST, "STALL_FRUIT", "早市摊", (922, 905), "stand"),
    ("告示板", PROPS, (1076, 90, 1440, 460), "告示板", (1013, 505), "stand"),
    ("长椅北", ST, "BENCH", "长椅", (194, 428), "stand"),
    ("长椅南", ST, "BENCH", "长椅", (194, 933), "stand"),
    ("路灯1", PROPS, (710, 530, 824, 940), "路灯", (100, 435), "stand"),
    ("路灯2", PROPS, (710, 530, 824, 940), "路灯", (828, 402), "stand"),
    ("路灯3", PROPS, (710, 530, 824, 940), "路灯", (86, 921), "stand"),
    ("路灯4", PROPS, (710, 530, 824, 940), "路灯", (1045, 925), "stand"),
    ("花盆", PROPS, (1130, 630, 1370, 880), "花盆", (1158, 272), "stand"),
    ("石桥", BD, (94, 210, 904, 810), "石桥", (1472, 486), "flat"),
    ("码头", BD, (1040, 290, 1444, 780), "码头", (1306, 915), "flat"),
]
PL = "obj_plants.png"
TREE_A, TREE_B, BUSH_L, BUSH_S, LEAFY, FLOWER = (76, 70, 450, 490), (560, 60, 940, 490), (1030, 170, 1460, 470), (110, 640, 410, 880), (540, 630, 940, 890), (1070, 650, 1430, 840)
ITEMS += [
    ("树A1", PL, TREE_A, "树", (790, 262), "stand"), ("树B1", PL, TREE_B, "树", (775, 130), "stand"),
    ("树A2", PL, TREE_A, "树", (52, 300), "stand"), ("树B2", PL, TREE_B, "树", (1388, 175), "stand"),
    ("树A3", PL, TREE_A, "树", (1700, 740), "stand"), ("树B3", PL, TREE_B, "树", (1640, 990), "stand"),
    ("树A4", PL, TREE_A, "树", (-150, 600), "stand"), ("树B4", PL, TREE_B, "树", (-170, 300), "stand"),
    ("大灌木1", PL, BUSH_L, "大灌木", (680, 262), "stand"), ("大灌木2", PL, BUSH_L, "大灌木", (240, 292), "stand"),
    ("大灌木3", PL, BUSH_L, "大灌木", (30, 560), "stand"), ("大灌木4", PL, BUSH_L, "大灌木", (1230, 300), "stand"),
    ("小灌木1", PL, BUSH_S, "小灌木", (505, 292), "stand"), ("小灌木2", PL, BUSH_S, "小灌木", (36, 425), "stand"),
    ("小灌木3", PL, BUSH_S, "小灌木", (1110, 990), "stand"), ("小灌木4", PL, BUSH_S, "小灌木", (1720, 470), "stand"),
    ("大叶草1", PL, LEAFY, "大叶草", (140, 296), "stand"), ("大叶草2", PL, LEAFY, "大叶草", (612, 302), "stand"),
    ("白花1", PL, FLOWER, "白花", (48, 1000), "stand"), ("白花2", PL, FLOWER, "白花", (1010, 990), "stand"),
    ("白花3", PL, FLOWER, "白花", (46, 330), "stand"),
]
PEOPLE = [(862, 548), (766, 682), (305, 795)]          # 样张里三个人的脚


SCALE = {}


def fit(piece, model, src):
    """等比装进型号框，返回 (宽, 高) 像素。同一张原图里同型号的几件（如两个摊子）用第一件算出的同一个缩放比例，画出来一样大。"""
    bw, bh = MODELS[model]
    h, w = piece.shape[:2]
    s = SCALE.setdefault((src, model), min(bw * T / w if bw else 1e9, bh * T / h if bh else 1e9))
    return max(1, round(w * s)), max(1, round(h * s))


def cut_magenta(path):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mag = (r > 170) & (b > 170) & (g < 110) & (np.abs(r - b) < 70)
    lab, n = ndimage.label(mag)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    pure = (r > 225) & (b > 225) & (g < 50)                         # 被围住的纯品红（树冠和树干之间的空隙）也算背景
    sizes = ndimage.sum(pure, lab, range(1, n + 1))
    edge |= {k + 1 for k, s in enumerate(sizes) if s > 40}
    bg = np.isin(lab, list(edge))
    a = (~bg).astype(np.float32)
    rim = ndimage.binary_dilation(bg, iterations=2) & ~bg          # 贴背景的一圈：按品红含量给半透明并去残色
    m = np.clip(np.minimum(r - g, b - g) / 255.0, 0, 1)
    a[rim] = np.clip(1.0 - m[rim] * 1.4, 0, 1)
    safe = np.maximum(a, 1e-3)[..., None]
    fg = (rgb - (1 - a[..., None]) * np.array([255, 0, 255], np.float32)) / safe
    fg = np.where(rim[..., None], np.clip(fg, 0, 255), rgb)
    out = np.dstack([fg, a * 255]).astype(np.uint8)
    out[a <= 0.02] = 0
    return out


def pieces(rgba):
    """不透明的连通块（小于 2000 像素的碎渣不要），按行再按列排序。"""
    lab, n = ndimage.label(rgba[..., 3] > 20)
    boxes = []
    for k, sl in enumerate(ndimage.find_objects(lab), 1):
        if (lab[sl] == k).sum() < 2000: continue
        boxes.append(sl)
    boxes.sort(key=lambda s: (s[0].start // 200, s[1].start))
    return boxes


def trim(rgba):
    ys, xs = np.nonzero(rgba[..., 3] > 8)
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def hero():
    im = np.asarray(Image.open(HERO).convert("RGB")).astype(np.int32)[30:200, 55:150].copy()
    bgc = np.median(im[:, :6].reshape(-1, 3), 0)
    side = np.abs(im[:, list(range(6)) + list(range(-6, 0))] - bgc).sum(-1) > 30
    for y in np.nonzero(side.mean(1) > 0.5)[0]:                        # 截图上横贯的辅助线：用相邻没有线的一行补
        yy = y + 1
        while yy < im.shape[0] - 1 and (np.abs(im[yy, :6] - bgc).sum(-1) > 30).mean() > 0.5: yy += 1
        im[y] = im[yy]
    d = np.abs(im - bgc).sum(-1)
    shadow = (d < 90) & (im.sum(-1) < bgc.sum() - 20)                   # 脚下的椭圆影子（游戏里另画影子，这里去掉）
    a = np.where((d < 22) | shadow, 0, 255).astype(np.uint8)
    lab, _ = ndimage.label(a > 0)
    keep = np.argmax(np.bincount(lab.ravel())[1:]) + 1
    a[lab != keep] = 0
    out = np.dstack([im.astype(np.uint8), a])
    return trim(out)


def cell(cx, cy):
    """第二块用格坐标写脚的位置，换成样张坐标（和第一块同一套换算）。"""
    return (round(cx * T) - OX, round(cy * T) - OY)


# 第二块：同一套件、不画新图，按 layout.build_cls2 的弯河和两块广场摆
ITEMS2 = [
    ("餐馆", "obj_restaurant.png", None, "餐馆", cell(6.8, 4.0), "stand"),
    ("神木", "obj_shinboku.png", None, "神木", cell(7.0, 9.6), "stand"),
    ("石桥", BD, (94, 210, 904, 810), "石桥", cell(22.9, 8.6), "flat"),
    ("码头", BD, (1040, 290, 1444, 780), "码头", cell(16.3, 15.9), "flat"),
    ("菜摊", ST, "STALL_VEG", "早市摊", cell(26.9, 15.0), "stand"),
    ("果摊", ST, "STALL_FRUIT", "早市摊", cell(29.9, 15.0), "stand"),
    ("告示板", PROPS, (1076, 90, 1440, 460), "告示板", cell(28.6, 12.4), "stand"),
    ("长椅1", ST, "BENCH", "长椅", cell(3.2, 10.0), "stand"),
    ("长椅2", ST, "BENCH", "长椅", cell(11.0, 9.2), "stand"),
    ("路灯1", PROPS, (710, 530, 824, 940), "路灯", cell(2.3, 5.2), "stand"),
    ("路灯2", PROPS, (710, 530, 824, 940), "路灯", cell(11.6, 5.6), "stand"),
    ("路灯3", PROPS, (710, 530, 824, 940), "路灯", cell(26.0, 12.3), "stand"),
    ("花盆", PROPS, (1130, 630, 1370, 880), "花盆", cell(10.0, 4.2), "stand"),
]
PL2 = [("树A", TREE_A, "树", (14.5, 3.0)), ("树B", TREE_B, "树", (13.8, 14.8)), ("树A", TREE_A, "树", (3.0, 15.2)),
       ("树B", TREE_B, "树", (8.0, 17.6)), ("树A", TREE_A, "树", (29.5, 4.2)), ("树B", TREE_B, "树", (28.0, 9.4)),
       ("树A", TREE_A, "树", (31.2, 10.2)), ("树B", TREE_B, "树", (23.0, 17.8)), ("大灌木", BUSH_L, "大灌木", (1.5, 3.6)),
       ("大灌木", BUSH_L, "大灌木", (13.6, 7.4)), ("小灌木", BUSH_S, "小灌木", (0.8, 11.2)), ("小灌木", BUSH_S, "小灌木", (26.4, 10.8)),
       ("大叶草", LEAFY, "大叶草", (12.8, 4.4)), ("白花", FLOWER, "白花", (0.9, 16.6)), ("白花", FLOWER, "白花", (31.0, 2.2)),
       ("白花", FLOWER, "白花", (14.2, 10.6))]
ITEMS2 += [(f"{n}{k}", PL, box, m, cell(*xy), "stand") for k, (n, box, m, xy) in enumerate(PL2)]
PEOPLE2 = [cell(9.0, 7.6), cell(27.8, 16.6)]


def main():
    ASSETS.mkdir(parents=True, exist_ok=True)
    standing, flat, shadows = [], [], []
    cache = {}
    v2 = "v2" in sys.argv[1:]
    sfx = "2" if v2 else ""
    sizes = {}
    for name, src, idx, model, foot, how in (ITEMS2 if v2 else ITEMS):
        p = RAW / src
        if isinstance(idx, str): idx = globals()[idx]
        if not p.exists():
            print("还没有", src)
            continue
        if src not in cache: cache[src] = cut_magenta(p)
        rgba = cache[src]
        if idx is None:
            bxs = pieces(rgba)
            piece = trim(rgba[max(bxs, key=lambda s: (s[0].stop - s[0].start) * (s[1].stop - s[1].start))])
        else:
            x0, y0, x1, y1 = idx
            piece = trim(rgba[y0:y1, x0:x1])
        width, h = fit(piece, model, src)
        im = Image.fromarray(piece, "RGBA").resize((width, h), Image.LANCZOS)
        fn = f"obj_{name.rstrip('0123456789北南')}.png"
        im.save(ASSETS / fn)
        sizes[name.rstrip("0123456789北南")] = (model, MODELS[model], round(width / T, 2), round(h / T, 2))
        x, y = foot[0] + OX, foot[1] + OY
        (standing if how == "stand" else flat).append(dict(name=name, file=fn, x=x, y=y) if how == "stand" else dict(name=name, file=fn, x=x - width // 2, y=y - h))
        if how == "stand": shadows.append((x, y - 4, width * 0.42, 22, 0.30))
    hp = Image.fromarray(hero(), "RGBA")
    hp = hp.resize((round(hp.width * ADULT_PX / hp.height), ADULT_PX), Image.LANCZOS)   # 截图里的人比游戏源像素大，按成人身高缩回
    hp.save(ASSETS / "hero_front.png")
    for k, v in sizes.items(): print(f"  {k}：型号 {v[0]} {v[1]}，实际 {v[2]}×{v[3]} 格")
    print("  人：成人", ADULT_PX, "像素 =", round(ADULT_PX / T, 2), "格高")
    for k, (fx, fy) in enumerate(PEOPLE2 if v2 else PEOPLE):
        standing.append(dict(name=f"人{k}", file="hero_front.png", x=fx + OX, y=fy + OY))
        shadows.append((fx + OX, fy + OY - 2, 26, 9, 0.30))
    import layout as LY
    W, H = LY.W_ * T, LY.H_ * T
    sh = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(sh)
    for x, y, rx, ry, al in shadows:
        dr.ellipse([x - rx, y - ry, x + rx, y + ry], fill=int(255 * al))
    sh = sh.filter(ImageFilter.GaussianBlur(6))
    shadow = Image.new("RGBA", (W, H), (20, 30, 20, 0))
    shadow.putalpha(sh)
    shadow.save(ASSETS / f"shadow{sfx}.png")
    m = dict(w=LY.W_, h=LY.H_, base=f"base{sfx}.png", overlay=f"overlay_map{sfx}.png", water_mask=f"water_mask{sfx}.png", shadow=f"shadow{sfx}.png",
             flat=flat, standing=standing, collision=[])
    json.dump(m, open(ASSETS / f"map{sfx}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("摆了", [s["name"] for s in standing + flat])


if __name__ == "__main__":
    import sys
    sys.path.insert(0, str(HERE))
    main()
