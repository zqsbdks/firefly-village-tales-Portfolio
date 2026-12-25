# 北阶试做第三关返工：天然岸线烘焙（2026-11-22，主管：河岸要有宽度、有材质，拐弯圆滑，斜河画成弯河，不要阶梯状的直线；
# 北池要不规则、一边宽一边窄带个小湾，石岸只围一部分，另一部分草坡或石头入水）。
# 不再逐格拼直线岸：按整片水面的平滑岸线（水格放大后高斯模糊取 0.5 等高线，和原来地面过渡层一样圆滑），把网页画的材质
# 沿岸线铺开（横向 = 沿岸线走的长度，纵向 = 离岸线的距离），烘成每格 64 像素的岸图和水面遮罩。只做重采样和合成，不画新东西。
#  - 河：河湾外侧（水包着岸）冲出土崖：草皮边＋泥土崖面（水在南边露得最多，朝东西一窄条，水在北边不露）＋湿边＋浅水带（t6 泥岸母版）；
#        河湾内侧（岸包着水）淤成沙滩：干沙到湿沙（现成沙地纹理，越近水越深）＋浪线＋透出沙底的浅水带；中间按比例过渡。
#  - 池塘：一段石岸（t4 北池母版的盖石、岸面、浅水带，起止都落在石缝上），其余草坡入水（草皮边直接进水、湿泥一线），
#          草坡那段贴几处现成的池边石（石头入水）。
#  - 离岸远的水略压暗（深水）。
# 输出到 assets/map_shop_street/<季节>/：bank_<区域>.png（岸图）；春天目录另有 water_<区域>.png（水面遮罩）和 bank_regions.json
# （区域格框、每个区域负责的水格、北池新形状），试做脚本 north_stairs_stage2.gd 读它。
# 用法：uv run --offline --with pillow --with numpy --with scipy --with scikit-image python tools/art/map_grid/samples/bank_bake.py [季节...]
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import measure

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(Path(__file__).parent))
sys.argv = sys.argv[:1] + [a for a in sys.argv[1:]]
import stone_bank_tiles as SB  # noqa: E402

RAW = ROOT / "art_work/shop_street_outdoor_20261122/raw"
OUT = ROOT / "assets/map_shop_street"
PX = 64
SEASONS = [a for a in sys.argv[1:] if a in ("spring", "summer", "autumn", "winter")] or ["spring", "summer", "autumn", "winter"]
# 北池新形状（每行水格 [起, 止]）：西边宽、东边窄，东北角伸出一个小湾；离长椅（56～58, 17）一格
POND = {12: (53, 56), 13: (52, 59), 14: (51, 59), 15: (51, 56), 16: (52, 54)}
POND_BOX = (50, 11, 61, 18)               # x0, y0, x1, y1（不含）：框里原来的水格按新形状重排，别的地面不动
POND_STONE = (15.0, 150.0)                # 北池石岸那一段：从池心看的方向角（度，0 朝东、90 朝南），落在长椅那一侧，起止对到盖石的石缝
# 分区：碰到地图边的水是河（一个区），其余每个池子一个区（框 = 水的范围外扩 4 格）；北池铺一段石岸，别的池子全是草坡入水
SMOOTH = 0.7                              # 岸线平滑（格）
BAND = 90                                 # 只算离岸线 90 像素以内
BEACH_MAX = 150.0                         # 沙滩最宽（像素，约 2.3 格）


def layout_water():
    d = json.loads((ROOT / "tools/art/map_grid/layouts/shop_street.json").read_text(encoding="utf-8"))
    W, H = d["size"]
    water = np.zeros((H, W), bool)
    sandc = np.zeros((H, W), bool)                      # 布局里标“沙滩”的格（桥头、北段西岸）：照着铺沙
    for y, row in enumerate(d["rows"]):
        for x, c in enumerate(row):
            water[y, x] = d["codes"][c]["ground"] in ("river", "pond", "sea")
            sandc[y, x] = d["codes"][c]["name"] == "沙滩"
    x0, y0, x1, y1 = POND_BOX
    for y in range(y0, y1):
        for x in range(x0, x1):
            want = y in POND and POND[y][0] <= x <= POND[y][1]
            if want or water[y, x]:
                water[y, x] = want
    return water, sandc


def strip_keep(src, x0, x1, y0, y1, h, flip=False):
    """按高度等比缩放的横带（土崖、草皮这类天然材质，宽高同比例，不拉长）。"""
    a = src[y0:y1, x0:x1]
    if flip:
        a = a[::-1]
    k = h / (y1 - y0)
    return np.array(Image.fromarray(a).resize((max(80, int(round((x1 - x0) * k))), int(round(h))), Image.LANCZOS))


def materials(season):
    m = {}
    mud = dict(SB.SETS["mud"], **SB.SEASON_ROWS.get(("mud", season), {}))
    src = SB.unmagenta(np.array(Image.open(RAW / mud["src"].replace("_spring", "_" + (season if (RAW / mud["src"].replace("_spring", "_" + season)).exists() else "spring"))).convert("RGB")))
    x0, x1 = mud["x"]
    m["cliff_cop"] = SB.loop64(strip_keep(src, x0, x1, *mud["cop"], 12, flip=True))
    ramp = np.clip(np.linspace(1.6, 0.0, m["cliff_cop"].shape[0]), 0, 1)[:, None]
    m["cliff_cop"][..., 3] *= ramp
    m["cliff_face"] = SB.loop64(strip_keep(src, x0, x1, *mud["face"], 30))
    m["cliff_band"] = SB.loop64(strip_keep(src, x0, x1, *mud["band"], 18))
    m["cliff_band"][..., 3] *= 0.85
    m["grass_cop"] = SB.loop64(strip_keep(src, x0, x1, *mud["cop"], 9, flip=True))
    m["grass_cop"][..., 3] *= np.clip(np.linspace(1.6, 0.0, m["grass_cop"].shape[0]), 0, 1)[:, None]
    m["grass_band"] = SB.loop64(strip_keep(src, x0, x1, *mud["band"], 12))
    m["grass_band"][..., 3] *= 0.8
    st_season = season if ("stone", season) in SB.SEASON_ROWS else "spring"
    stone = dict(SB.SETS["stone"], **SB.SEASON_ROWS.get(("stone", st_season), {}))
    ssrc = SB.unmagenta(np.array(Image.open(RAW / stone["src"].replace("_spring", "_" + st_season)).convert("RGB")))
    sx0, sx1 = stone["x"]
    m["stone_cop"] = SB.loop64(SB.strip(ssrc, sx0, sx1, *stone["cop"], stone["WC"], flip=True))
    m["stone_face"] = SB.loop64(SB.strip(ssrc, sx0, sx1, *stone["face"], stone["HMAX"]))
    m["stone_band"] = SB.loop64(SB.strip(ssrc, sx0, sx1, *stone["band"], stone["WB"]))
    m["stone_band"][..., 3] *= 0.85
    m["stone_par"] = (stone["WC"], stone["HMAX"], stone["HSIDE"], stone["WB"])
    sand = ROOT / f"assets/map_world/{season}/ground_sand.png"
    m["sand"] = np.array(Image.open(sand if sand.exists() else ROOT / "assets/map_world/spring/ground_sand.png").convert("RGB")).astype(np.float32)
    m["snow"] = np.array(Image.open(ROOT / "assets/map_village_c/winter/ground_lawn.png").convert("RGB")).astype(np.float32) if season == "winter" else None
    m["rocks"] = [np.array(Image.open(ROOT / f"assets/map_shop_street/spring/{n}.png").convert("RGBA")).astype(np.float32) for n in ("pond_stones_a", "sand_pebble_edge")]
    return m


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def region_geometry(water, box, comps, lab, sandc):
    """区域里只算属于 comps 的水；返回平滑场、带符号距离、岸线点（带弧长）等。"""
    bx0, by0, bx1, by1 = box
    pad = 4
    H, W = water.shape
    ex0, ey0, ex1, ey1 = max(0, bx0 - pad), max(0, by0 - pad), min(W, bx1 + pad), min(H, by1 + pad)
    mine = np.isin(lab[ey0:ey1, ex0:ex1], comps)
    s16 = ndimage.gaussian_filter(np.kron(mine.astype(np.float32), np.ones((16, 16), np.float32)), SMOOTH * 16, mode="nearest")
    wf16 = ndimage.gaussian_filter(np.kron(mine.astype(np.float32), np.ones((16, 16), np.float32)), 2.5 * 16, mode="nearest")
    sa16 = ndimage.gaussian_filter(np.kron(sandc[ey0:ey1, ex0:ex1].astype(np.float32), np.ones((16, 16), np.float32)), 0.8 * 16, mode="nearest")
    s = ndimage.zoom(s16, 4, order=1)
    wf = ndimage.zoom(wf16, 4, order=1)
    sa = ndimage.zoom(sa16, 4, order=1)
    # 裁回区域（像素）
    ox, oy = (bx0 - ex0) * PX, (by0 - ey0) * PX
    hh, ww = (by1 - by0) * PX, (bx1 - bx0) * PX
    s = s[oy:oy + hh, ox:ox + ww]
    wf = wf[oy:oy + hh, ox:ox + ww]
    sa = sa[oy:oy + hh, ox:ox + ww]
    wat = s > 0.5
    d = (ndimage.distance_transform_edt(~wat) - ndimage.distance_transform_edt(wat)).astype(np.float32)
    gy, gx = np.gradient(ndimage.gaussian_filter(s, 6))
    gn = np.maximum(np.hypot(gx, gy), 1e-6)
    nyw = (gy / gn).astype(np.float32)                      # 水所在方向的 y 分量（>0：水在南边）
    pts, arc, cid, total = [], [], [], []
    for k, c in enumerate(measure.find_contours(s, 0.5)):
        if len(c) < 8:
            continue
        seg = np.hypot(*np.diff(c, axis=0).T)
        acc = np.concatenate([[0.0], np.cumsum(seg)])
        # 走向统一成“陆地在左手边”（屏幕坐标，左手边是 (ty, -tx)）
        mid = len(c) // 2
        ty, tx = c[min(mid + 1, len(c) - 1)] - c[mid]
        py, px = c[mid] + np.array([-tx, ty]) * 3.0
        py, px = int(np.clip(py, 0, hh - 1)), int(np.clip(px, 0, ww - 1))
        if s[py, px] > 0.5:                                # 左手边是水：反过来
            c = c[::-1]
            acc = acc[-1] - acc[::-1]
        pts.append(c)
        arc.append(acc)
        cid.append(np.full(len(c), k))
        total.append(acc[-1])
    return dict(s=s, wf=wf, sa=sa, d=d, nyw=nyw, pts=pts, arc=arc, cid=cid, total=total)


def bake(water, lab, region, comps, kinds, season, m, sandc):
    g = region_geometry(water, region["box"], comps, lab, sandc)
    d, hh, ww = g["d"], *g["d"].shape
    out = np.zeros((hh, ww, 4), np.float32)
    river = kinds == "river"
    sel = np.abs(d) < BAND
    if river:
        sel |= (d >= 0) & (d < BEACH_MAX + 4)                # 沙滩往陆地铺得宽，多算一圈
    ys, xs = np.nonzero(sel)
    dv = d[ys, xs]
    nyw = g["nyw"][ys, xs]
    wf = g["wf"][ys, xs]
    allp = np.concatenate(g["pts"])
    alla = np.concatenate(g["arc"])
    allc = np.concatenate(g["cid"])
    tree = cKDTree(allp)
    _, nn = tree.query(np.stack([ys, xs], 1).astype(np.float32))
    u = alla[nn]
    cidx = allc[nn]
    # 沙滩宽度：每个岸线点按水占比（河湾内侧高）和沙滩格浓度定，沿岸线平滑（约 1.5 格），像素查最近岸线点
    bw = []
    for c in g["pts"]:
        pi = np.clip(c.astype(int), 0, [hh - 1, ww - 1])
        w = BEACH_MAX * np.maximum(smoothstep(0.497, 0.515, g["wf"][pi[:, 0], pi[:, 1]]), smoothstep(0.2, 0.55, g["sa"][pi[:, 0], pi[:, 1]]))
        closed = np.hypot(*(c[0] - c[-1])) < 3
        bw.append(ndimage.gaussian_filter1d(w, 96, mode="wrap" if closed else "nearest"))
    beach = np.concatenate(bw)[nn] if river else np.zeros(len(ys))
    frac = u / np.maximum(np.array(g["total"])[np.searchsorted(np.unique(np.concatenate(g["cid"])), cidx)], 1)
    bx0, by0 = region["box"][0], region["box"][1]
    wx = xs + bx0 * PX                                       # 世界坐标（像素，一格 64）
    wy = ys + by0 * PX
    land = dv >= 0
    t = -dv

    def over_px(dst, src):
        a = src[:, 3:4] / 255.0
        b = dst[:, 3:4] / 255.0
        oa = a + b * (1 - a)
        rgb = (src[:, :3] * a + dst[:, :3] * b * (1 - a)) / np.maximum(oa, 1e-4)
        return np.concatenate([rgb, oa * 255.0], axis=1)

    def strip_layers(cop, face, band, WC, HMAX, HSIDE, WB):
        c = np.zeros((len(ys), 4), np.float32)
        Hf = HMAX * np.clip(nyw, 0, 1) + HSIDE * (1 - np.abs(nyw))
        b = SB.sample(band, u, (t - Hf) / WB * (band.shape[0] - 1))
        b[land | (t < Hf) | (t >= Hf + WB)] = 0
        f = SB.sample(face, u, t / np.maximum(Hf, 1e-3) * (face.shape[0] - 1))
        f[land | (t >= Hf) | (Hf < 0.8)] = 0
        k = SB.sample(cop, u, dv / WC * (cop.shape[0] - 1))
        k[~land | (dv > WC)] = 0
        for layer in (b, f, k):
            c = over_px(c, layer)
        return c

    def tex_world(tex, scale=1.0):
        th, tw = tex.shape[:2]
        return tex[(wy * scale).astype(int) % th, (wx * scale).astype(int) % tw]

    def sand_layer():
        # 沙滩：宽度 beach 跟着岸线走（河湾内侧、布局标的沙滩最宽，往两头收窄），干沙到湿沙越近水越深，入水一道浪线，水里透出沙底
        c = np.zeros((len(ys), 4), np.float32)
        base = tex_world(m["sand"])
        Wb = np.maximum(beach, 1.0)
        wet = smoothstep(np.minimum(36.0, Wb * 0.6), 0.0, dv)
        col = base * (1 - 0.30 * wet[:, None])
        if m["snow"] is not None:                            # 冬天干沙那半边盖雪，湿沙一线露出来
            col = col * wet[:, None] + tex_world(m["snow"]) * (1 - wet[:, None])
        on = smoothstep(6.0, 20.0, beach)
        a = smoothstep(Wb, Wb * 0.55, dv) * land * on
        c[:, :3] = col
        c[:, 3] = a * 255
        foam = (np.abs(dv) < 3.0) & (on > 0.05)              # 浪线
        c[foam, :3] = c[foam, :3] * 0.4 + 235 * 0.6
        c[foam, 3] = 220 * on[foam]
        sh = (~land) & (t < 26)                              # 水里：透出沙底的浅水
        k = smoothstep(26, 0, t[sh]) * on[sh]
        c[sh, :3] = base[sh] * 0.75 + np.array([70, 160, 190], np.float32) * 0.25
        c[sh, 3] = k * 150
        return c

    def grass_slope_layer():
        c = strip_layers(m["grass_cop"], m["cliff_face"][:1] * 0, m["grass_band"], 9.0, 0.0, 0.0, 12.0)
        wetl = (~land) & (t < 3.5)                           # 入水处湿泥一线
        c[wetl, :3] = np.array([92, 78, 58], np.float32)
        c[wetl, 3] = 200
        return c

    def river_bank():
        # 水在南边：岸是一道土崖，崖面挂在岸线下面（越朝南越高）；水在北边、东西边：看不到崖面，陆地这边露一条泥坡再接草皮边
        c = np.zeros((len(ys), 4), np.float32)
        sw = smoothstep(0.25, -0.25, nyw)
        Ws = 20.0 * sw
        Hf = 36.0 * np.clip(nyw, 0, 1) + 10.0 * (1 - np.abs(nyw))
        WB, WC = 20.0, 12.0
        face, band, cop = m["cliff_face"], m["cliff_band"], m["cliff_cop"]
        b = SB.sample(band, u, (t - Hf) / WB * (band.shape[0] - 1))
        b[land | (t < Hf) | (t >= Hf + WB)] = 0
        f = SB.sample(face, u, t / np.maximum(Hf, 1e-3) * (face.shape[0] - 1))
        f[land | (t >= Hf) | (Hf < 0.8)] = 0
        sl = SB.sample(face, u + 17, (1 - dv / np.maximum(Ws, 1e-3)) * (face.shape[0] - 1))   # 泥坡：崖面那张横带从上看，顶在草皮边、底在水边
        sl[:, :3] = sl[:, :3] * 1.08 + 6
        sl[~land | (dv >= Ws) | (Ws < 1.0)] = 0
        k = SB.sample(cop, u, (dv - Ws) / WC * (cop.shape[0] - 1))
        k[~land | (dv < Ws) | (dv > Ws + WC)] = 0
        for layer in (b, f, sl, k):
            c = over_px(c, layer)
        return c

    def pond_stone_part():
        if region.get("stone") is None:
            return np.zeros(len(ys), bool)
        # 方向角落在 POND_STONE 里的那段岸铺石岸；两头沿岸线挪到最近的盖石石缝（盖石横带里最暗的那几列）
        c0, a0 = g["pts"][0], g["arc"][0]
        wat = g["s"] > 0.5
        cy, cx = [v.mean() for v in np.nonzero(wat)]
        ang = np.degrees(np.arctan2(c0[:, 0] - cy, c0[:, 1] - cx)) % 360
        lo, hi = region["stone"]
        inside = (ang >= lo) & (ang <= hi)
        col = m["stone_cop"][..., :3].mean(axis=(0, 2))
        joints = np.argsort(col)[:3]
        def snap(sv):
            cand = [sv - ((sv - j) % 64) for j in joints] + [sv - ((sv - j) % 64) + 64 for j in joints]
            return min(cand, key=lambda x: abs(x - sv))
        idx = np.nonzero(np.diff(inside.astype(int)))[0]
        if len(idx) < 2:
            return np.zeros(len(ys), bool)
        sa, sb = snap(a0[idx[0]]), snap(a0[idx[1]])
        mid_in = inside[(idx[0] + idx[1]) // 2]
        on0 = cidx == np.unique(np.concatenate(g["cid"]))[0]
        if mid_in:
            return on0 & (u >= sa) & (u <= sb)
        return on0 & ((u <= sa) | (u >= sb))

    if river:
        cliff = river_bank()
        sand = sand_layer()
        ws = smoothstep(8.0, 36.0, beach)[:, None]           # 有沙滩的岸段：土崖、泥坡换成沙滩
        pa = cliff[:, 3:4] * (1 - ws) + sand[:, 3:4] * ws
        prgb = (cliff[:, :3] * cliff[:, 3:4] * (1 - ws) + sand[:, :3] * sand[:, 3:4] * ws) / np.maximum(pa, 1e-4)
        col = np.concatenate([prgb, pa], axis=1)
    else:
        stone_part = pond_stone_part()
        WC, HMAX, HSIDE, WB = m["stone_par"]
        st = strip_layers(m["stone_cop"], m["stone_face"], m["stone_band"], WC, HMAX, HSIDE, WB)
        gr = grass_slope_layer()
        col = np.where(stone_part[:, None], st, gr)
    # 深水：离岸远的水略压暗
    deep = (~land) & (t > 40)
    k = smoothstep(40, 150, t[deep]) * 0.22
    dk = np.zeros((deep.sum(), 4), np.float32)
    dk[:, :3] = np.array([20, 55, 85], np.float32)
    dk[:, 3] = k * 255
    col[deep] = over_px(col[deep], dk)
    out[ys, xs] = col
    # 北池草坡那段贴几处池边石（石头入水），石头中心放在岸线往水里一点
    if not river:
        lo, hi = POND_STONE
        c0 = g["pts"][0]
        a0 = g["arc"][0] / g["total"][0]
        wat = g["s"] > 0.5
        cy, cx = [v.mean() for v in np.nonzero(wat)]
        ang = np.degrees(np.arctan2(c0[:, 0] - cy, c0[:, 1] - cx)) % 360
        for i, want in enumerate((200.0, 255.0, 330.0)):          # 草坡那段（西、西北、东北）各一处石头入水
            j = int(np.argmin(np.abs((ang - want + 180) % 360 - 180)))
            py, px = c0[j]
            r = m["rocks"][i % len(m["rocks"])]
            rh, rw = r.shape[:2]
            yy0, xx0 = int(py - rh * 0.55), int(px - rw / 2)
            reg = out[max(0, yy0):yy0 + rh, max(0, xx0):xx0 + rw]
            src = r[max(0, -yy0):max(0, -yy0) + reg.shape[0], max(0, -xx0):max(0, -xx0) + reg.shape[1]]
            reg[:] = SB.over(reg, src)
    water_a = np.clip(2.5 - d, 0, 1)
    return out, water_a


def main():
    water, sandc = layout_water()
    lab, n = ndimage.label(water)
    H, W = water.shape
    meta = {"pond": {str(k): list(v) for k, v in POND.items()}, "pond_box": list(POND_BOX), "regions": []}
    river, todo = [], []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lab == k)
        if ys.min() == 0 or xs.min() == 0 or ys.max() == H - 1 or xs.max() == W - 1:
            river.append(k)
            continue
        north = POND_BOX[0] <= xs.mean() < POND_BOX[2] and POND_BOX[1] <= ys.mean() < POND_BOX[3]
        box = (max(0, xs.min() - 4), max(0, ys.min() - 4), min(W, xs.max() + 5), min(H, ys.max() + 5))
        todo.append((dict(name="north_pond" if north else f"pond_{k}", box=box, stone=POND_STONE if north else None), [k], "pond"))
    if river:
        ys, xs = np.nonzero(np.isin(lab, river))
        box = (max(0, xs.min() - 6), max(0, ys.min() - 6), min(W, xs.max() + 7), min(H, ys.max() + 7))
        todo.append((dict(name="river", box=box, stone=None), river, "river"))
    for region, comps, kinds in todo:
        cells = [[int(x), int(y)] for y, x in zip(*np.nonzero(np.isin(lab, comps)))]
        meta["regions"].append({"name": region["name"], "box": [int(v) for v in region["box"]], "cells": cells})
        for season in SEASONS:
            m = materials(season)
            img, wa = bake(water, lab, region, comps, kinds, season, m, sandc)
            (OUT / season).mkdir(parents=True, exist_ok=True)
            Image.fromarray(img.clip(0, 255).astype(np.uint8)).save(OUT / season / f"bank_{region['name']}.png")
            if season == "spring":
                wimg = np.zeros(wa.shape + (4,), np.uint8)
                wimg[..., :3] = 255
                wimg[..., 3] = (wa * 255).astype(np.uint8)
                Image.fromarray(wimg).save(OUT / "spring" / f"water_{region['name']}.png")
            print(region["name"], season, img.shape[1::-1], "水格", len(cells))
    (OUT / "spring" / "bank_regions.json").write_text(json.dumps(meta, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
