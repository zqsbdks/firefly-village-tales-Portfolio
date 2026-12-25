# 北阶试做第二关：切米色石台地套件（2026-11-22，方法分析第四节第 4 步）。所有材质来自 ChatGPT 网页同一对话的两张母版：
#   so_t1_terrace_spring.png：南面石壁＋三格石阶（两侧挡墙）；so_t2_terrace_ends_spring.png：西头、东头（转角＋往北的侧边，露一窄条石壁侧面）。
# 只做切框、缩放、拼接（seam_tools.py 的最小差切口），不画新东西。
# 接口约定（所有件共用）：
#   南面石壁的横向接口是同一块“接口补丁”E（取自 t1 墙面，64 像素宽）：每段直墙左头是 E 的右半、右头是 E 的左半；西南角右头是 E 的左半、东南角左头是 E 的右半。
#   所以任何段、任何顺序首尾相接都是 E 左半接右半（原图连续）。石阶两侧是凸出的挡墙，和直墙之间本来就是一道轮廓，不做补丁。
#   侧边竖向接口是补丁 V（取自 t2 侧边）：侧边每格上头是 V 的下半、下头是 V 的上半；转角上头是 V 的下半。
# 竖向对齐：所有件草唇顶在第 7 源像素、墙脚在第 188 源像素（3 格高的件：草唇一行＋石壁两行）。
# 输出 assets/map_shop_street/spring/terrace_kit.png（图集，每格 64）和 terrace_kit.json（件名 → [列, 行, 宽, 高]）。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/samples/terrace_kit_cut.py
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "art_work/shop_street_outdoor_20261122"))
sys.path.insert(0, str(Path(__file__).parent))
from cut import unmagenta  # noqa: E402
from seam_tools import min_cut_join, joint_join, check_loop  # noqa: E402

RAW = ROOT / "art_work/shop_street_outdoor_20261122/raw"
# 季节（第三关四季版）：命令后面加 summer / autumn / winter，读 raw/so_t1_terrace_<季节>.png、so_t3_terrace_long_<季节>.png
# （season_masters.py 把网页画的三季版对齐回春天母版的坐标），切法和春天完全一样，循环长度照春天那份 terrace_kit.json（四季共用一份接口）。
SEASON = next((a for a in sys.argv[1:] if a in ("spring", "summer", "autumn", "winter")), "spring")
OUT = ROOT / f"assets/map_shop_street/{SEASON}"
OUT.mkdir(parents=True, exist_ok=True)
TPX = 64
H3 = 3 * TPX
LIP_TOP, FOOT = 7, 188


def load(name):
    return unmagenta(np.array(Image.open(RAW / name).convert("RGB")))


def norm(img, lip_top, foot, x0, x1, width=None):
    """把母版里 [x0,x1) 这一段按“草唇顶→第 7 像素、墙脚→第 188 像素”缩到 192 高；width 给了就横向缩到这个宽（否则等比）。"""
    k = (FOOT - LIP_TOP) / (foot - lip_top)
    y0 = lip_top - LIP_TOP / k
    y1 = y0 + H3 / k
    crop = Image.fromarray(img).crop((x0, int(round(y0)), x1, int(round(y1))))
    w = width if width else int(round((x1 - x0) * k))
    return np.array(crop.resize((w, H3), Image.LANCZOS))


def wang(body, patch, band=30):
    """body 两头换成补丁：左头 patch 右半、右头 patch 左半（切口走石缝，seam_tools.joint_join）。长度不变。"""
    h = patch.shape[1] // 2
    L = body.shape[1]
    left = joint_join(patch[:, h:], body[:, h - band:], band)            # 长 L
    out = joint_join(left[:, :L - h + band], patch[:, :h], band)           # 长 L
    assert out.shape[1] == L, out.shape
    return out


def vwang(body, patch, band=10):
    """竖向：上头接 patch 下半、下头接 patch 上半。"""
    t = lambda a: np.transpose(a, (1, 0, 2))
    return t(wang(t(body), t(patch), band))


t1 = load(f"so_t1_terrace_{SEASON}.png")
t3 = load(f"so_t3_terrace_long_{SEASON}.png")
# 母版里量出来的：t1 草唇顶 452、墙脚 762（只用它的石阶）；t3 草唇顶 452、墙脚 760，每格约 109 像素：
#   西侧边一列 x 40～149，直墙 149～1384（约 11.3 格），东侧边一列 1384～1493；侧边直的那段 y 300～452。
# 直墙、转角、侧边全取 t3（同一张图石块层次一致，接口补丁的切口能走石缝）；石阶取 t1（两侧立柱是凸出的，和墙之间本来就是轮廓）。
stair = norm(t1, 452, 762, 773, 1224, width=5 * TPX)  # 挡墙＋三格石阶＋挡墙，横向拉到正好 5 格
full = norm(t3, 452, 760, 40, 1493)                   # t3 从西侧边到东侧边（约 13.3 格）
W3 = full.shape[1]
LOOP = 9 * TPX
# 两个 9 格循环，都取自 t3 同一道墙（石块层次一致），每圈只有一道接缝（最小差切口，带宽 48、避开描边）：
#   loopW：从西南角右边接着往右排（第 0 列紧接西南角），最后 48 列换成“西南角最后 48 列”的接续 → 自己首尾相接、也接西南角；
#   loopE：往左排到东南角（最后一列紧挨东南角），最前 48 列换成“东南角最前 48 列”的接续。
b0 = 2 * TPX
e1 = W3 - 2 * TPX


def best_loop(make):
    """切口带宽、描边惩罚各试几种，挑切口平均代价最小的（代价越小越是沿石缝切）。"""
    best = None
    for band in (32, 40, 48, 56, 64, 72):
        for lam in (1.0, 2.0, 4.0):
            img = make(band, lam)
            c = min_cut_join.last_cost
            if best is None or c < best[0]:
                best = (c, band, lam, img)
    print(f"  挑中：带宽 {best[1]}、描边惩罚 {best[2]}、切口代价 {best[0]:.1f}")
    min_cut_join.best = best[0]
    return best[3]


loopW = best_loop(lambda B, lam: min_cut_join(full[:, b0:b0 + LOOP], full[:, b0 - B:b0], B, lam=lam)[:, :LOOP])
# loopE：东头那段的石块层次和 9 格外不太对得上，长度也一起挑（7～10 格），切口代价最小的那个
bestE = None
SPRING_LOOP_E = json.loads((ROOT / "assets/map_shop_street/spring/terrace_kit.json").read_text(encoding="utf-8"))["loop"]["loopE"] if SEASON != "spring" else None
for n in ((7, 8, 9, 10) if SEASON == "spring" else (SPRING_LOOP_E,)):
    L = n * TPX
    img = best_loop(lambda B, lam: min_cut_join(full[:, e1:e1 + B], full[:, e1 - L:e1], B, lam=lam))
    if bestE is None or min_cut_join.best < bestE[0]:
        bestE = (min_cut_join.best, n, img[:, img.shape[1] - L:])
LOOP_E = bestE[1]
loopE = bestE[2]
print(f"  loopE 挑 {LOOP_E} 格")
sw = full[:, :2 * TPX]
se = full[:, e1:e1 + 2 * TPX]
assert loopW.shape[1] == LOOP and loopE.shape[1] == LOOP_E * TPX and se.shape[1] == 2 * TPX, (loopW.shape, loopE.shape, se.shape)
segs = {"loopW": loopW, "loopE": loopE}


def side_loop(x0, x1):
    """侧边一格竖向循环（取 t3 侧边直的那段 y 300～452）：本体是紧挨转角上头的 64 行，最下几行换成接到本体最上头之前的那几行
    （一圈只有一道接缝）；返回循环和“本体最上头起的几行”（转角上头要从这几行接着往下画）。"""
    k = (FOOT - LIP_TOP) / (760 - 452)
    strip = np.array(Image.fromarray(t3).crop((x0, 300, x1, 452)).resize((TPX, int(round((452 - 300) * k))), Image.LANCZOS))
    # 母版里侧边外沿是斜的（越往下越往外），循环时上下两头外沿错开：每行左右平移，把外沿拉直（只平移，不画东西）
    west = x0 < 700
    edge = []
    for row in strip:
        xs = np.where(row[:, 3] > 128)[0]
        edge.append((xs.min() if west else xs.max()) if len(xs) else -1)
    edge = np.array(edge)
    target = int(np.median(edge[edge >= 0]))
    for i, e in enumerate(edge):
        if e >= 0:
            strip[i] = np.roll(strip[i], int(np.clip(target - e, -6, 6)), axis=0)
    s0 = strip.shape[0]
    t = lambda a: np.transpose(a, (1, 0, 2))
    body = strip[s0 - TPX:s0]
    best = None
    for band in (12, 16, 20, 24):
        pre = strip[s0 - TPX - band:s0 - TPX]
        img = t(min_cut_join(t(body), t(pre), band))[:TPX]
        if best is None or min_cut_join.last_cost < best[0]:
            best = (min_cut_join.last_cost, img)
    return best[1], strip[s0 - TPX:s0 - TPX + 24]


w_side, Vw = side_loop(40, 149)
e_side, Ve = side_loop(1384, 1493)


def corner_top(c, V, col0):
    """转角侧边那一列的上头：从侧边循环最下一格的“下一行”（V 的第一行）接着往下，再切进原转角。"""
    t = lambda a: np.transpose(a, (1, 0, 2))
    col = c[:, col0:col0 + TPX]
    joined = t(min_cut_join(t(V), t(col[24 - 16:]), 16))        # V（24 行）＋原转角（去掉最上 8 行），交叠 16 行
    c = c.copy()
    c[:, col0:col0 + TPX] = joined[:H3]
    return c


sw = corner_top(sw, Vw, 0)
se = corner_top(se, Ve, TPX)

pieces = {"loopW": loopW, "loopE": loopE, "stair5": stair, "sw2": sw, "se2": se, "w1": w_side, "e1": e_side}
# 图集：每件按格排，宽 16 格
atlas = np.zeros((6 * TPX, 19 * TPX, 4), np.uint8)
slots = {}
layout = {"loopW": (0, 0), "loopE": (9, 0), "stair5": (0, 3), "sw2": (5, 3), "se2": (7, 3), "w1": (9, 3), "e1": (10, 3)}
for n, img in pieces.items():
    cx, cy = layout[n]
    h, w = img.shape[:2]
    gw, gh = (w + TPX - 1) // TPX, (h + TPX - 1) // TPX
    atlas[cy * TPX:cy * TPX + h, cx * TPX:cx * TPX + w] = img
    slots[n] = [cx, cy, gw, gh]
Image.fromarray(atlas).save(OUT / "terrace_kit.png")
SEASON == "spring" and (OUT / "terrace_kit.json").write_text(json.dumps({"tile": TPX, "slots": slots, "loop": {"loopW": 9, "loopE": LOOP_E},
    "rules": {"loopW": "一段直墙西头接西南角时：从西南角右边起往右排，第 x 格用第 (x-起点) mod 9 列",
              "loopE": "一段直墙东头接东南角时：从东南角左边起往左排，最后一列紧挨东南角（循环长度见 loop）",
              "stair5": "挡墙＋三格石阶＋挡墙，两侧立柱和直墙之间是轮廓，直墙在立柱处随便截断",
              "w1/e1": "侧边一格竖向循环；转角（sw2/se2）侧边那一列上头接 w1/e1"},
    "note": "北阶试做第二关的米色石台地套件；切图见 tools/art/map_grid/samples/terrace_kit_cut.py"}, ensure_ascii=False, indent=1), encoding="utf-8")
# 自查：各种接法的接缝色差
pairs = [("loopW", "loopW"), ("sw2", "loopW"), ("loopE", "loopE"), ("loopE", "se2")]
for a, b in pairs:
    print(f"接缝 {a}→{b}：平均色差 {check_loop(pieces[a], pieces[b]):.1f}")
t = lambda a: np.transpose(a, (1, 0, 2))
print(f"侧边 w1→w1：{check_loop(t(w_side), t(w_side)):.1f}，e1→e1：{check_loop(t(e_side), t(e_side)):.1f}")
print("图集", atlas.shape, slots)
