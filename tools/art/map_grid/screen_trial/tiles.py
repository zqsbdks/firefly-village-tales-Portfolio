# 一屏试做（2026-11-23）· 从格子试验图 tiles.py 拷来改：只出上层透明块（草—石板边、草—水石砌护岸），整块地面用大张贴图。
# 原说明：把网页画的样板图切成图块集。
# 1) 每张样板图（1536×1024）一次缩成 768×512（每块 64 像素 = 游戏一格），按显示格切成 12×8 块；块的地形、块号、拐角种类读 guide_<名>.json。
# 2) 按颜色算出网页实际画的范围，和参考图的形状比（交并比），画走样的块不要。各张图同一种地形调成同一个颜色（草、沙以 bank1 为准）。
# 3) 对边：每种边（竖边按上下两角的地形，横边按左右两角）只用一条“标准接缝带”——从样板图里两块相邻处原样取下的一条（接缝两侧各 16 像素，
#    是网页一笔画下来的，不镜像）；所有块的这条边都在 16 像素里渐变换成这条带。四个角按角上的地形换成同一块角块（半径 8 像素内整块换，8～16 渐变）。
#    这样任意两块只要边的地形对得上，放在一起接缝两侧像素就是连续的。
# 4) 水的部分透明：离岸 10 像素内留网页画的浅水，再 6 像素淡出，露出游戏里会动的水（水面着色器垫底）。
# 5) 出一张图集 tiles_spring.png（每行 16 块）和 tiles.json（地形对 → 块号 → 拐角种类 → 图集里第几块；整块按地形）。
# 只做缩放（一次）、切框、调色、渐变拼接、遮罩，不画新东西。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/grid_trial/tiles.py
import json, sys, hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).parent))
import tilelogic as TL  # noqa: E402

ROOT = Path(__file__).resolve().parents[4]
RAW = ROOT / "art_work/screen_trial_20261123/raw"
OUT = Path(__file__).parent / "assets"
T, D, BW = 64, 16, 8
COL = {"W": (70, 150, 200), "G": (111, 176, 74), "P": (206, 190, 158), "R": (205, 146, 82)}
SHEETS = [n for n in ["gp1", "gp2", "gw3", "gw4", "gw1", "gw2", "gr1", "gr2", "rp1", "rp2"] if (RAW / f"sheet_{n}.png").exists()]
PRIMARY = "gp1"                       # 草、沙、水的颜色和整块边带都以这张为准
IOU_MIN, FILL_MIN = 0.70, 0.90
SHALLOW, FADE = 10.0, 6.0
# 第二版（照星露谷分层）：命令后加 overlay 出“上层透明块”——只留分界附近一条（岸坡带、草边、路边），其余透明，露出底层整块地面。
# 河岸只用第二版带岸坡厚度的 band1～3；草沙边另外也收 bank1～3、band1～3 的；颜色仍以 bank1 为准（和底层整块一致）。
OVERLAY = True
if OVERLAY:
    COL["B"] = (128, 128, 128)


def load(name):
    d = json.load(open(RAW / f"guide_{name}.json", encoding="utf-8"))
    nx, ny = d["nx"], d["ny"]
    img = np.asarray(Image.open(RAW / f"sheet_{name}.png").convert("RGB").resize((nx * T, ny * T), Image.LANCZOS), np.float32)
    g = np.asarray(Image.open(RAW / f"guide_{name}.png").convert("RGB").resize((nx * T, ny * T), Image.NEAREST)).astype(int)
    lab = np.full(g.shape[:2], "?", "<U1")
    for k, v in COL.items():
        lab[(g == v).all(-1)] = k
    npy = RAW / f"guide_{name}_lab.npy"
    if npy.exists():                                   # 护岸样板：岸带 B、浪花线算水（同 guides.py）
        big = np.load(npy)
        lab = big[::big.shape[0] // lab.shape[0], ::big.shape[1] // lab.shape[1]][:lab.shape[0], :lab.shape[1]]
    return d, img, lab


def centroids(img, lab):
    return {k: img[ndimage.binary_erosion(lab == k, iterations=8)].mean(0) for k in set(lab.ravel()) if k != "?"}


def classify(img, cent):
    ks = list(cent)
    dd = np.stack([((img - cent[k]) ** 2).sum(-1) for k in ks], -1)
    return np.array(ks)[dd.argmin(-1)]


def color_match(img, cent_src, cent_dst, temp=900.0):
    """按每个像素属于各地形的软权重，把本张的地形平均色挪到基准张的（只挪两张都有的地形），整张连续、不出接缝。"""
    ks = list(cent_src)
    dd = np.stack([((img - cent_src[k]) ** 2).sum(-1) for k in ks], -1)
    w = np.exp(-(dd - dd.min(-1, keepdims=True)) / temp)
    w /= w.sum(-1, keepdims=True)
    shift = np.stack([(cent_dst[k] - cent_src[k]) if k in cent_dst else np.zeros(3) for k in ks], 0)
    return np.clip(img + w @ shift, 0, 255)


def water_alpha(lab_tile):
    w = lab_tile == "W"
    if not w.any(): return np.ones(w.shape, np.float32)
    if w.all(): return np.zeros(w.shape, np.float32)
    dist = ndimage.distance_transform_edt(w)
    return np.clip((SHALLOW + FADE - dist) / FADE, 0, 1).astype(np.float32)


def overlay_alpha(lab):
    """上层透明块的不透明度（整张样板一起算）：岸坡带全留；水里离岸 10 像素内留浅水再淡出；
    挨着岸坡带的沙只留坡顶外 3 像素再 5 像素淡出；其余分界两侧各 10 像素全留、再 6 像素淡出。"""
    a = np.zeros(lab.shape, np.float32)
    hasb = (lab == "B").any()
    dB = ndimage.distance_transform_edt(lab != "B") if hasb else None
    for c in set(lab.ravel()):
        if c == "?": continue
        m = lab == c
        if c == "B":
            a[m] = 1.0
            continue
        d = ndimage.distance_transform_edt(m)
        if c == "W":
            v = np.clip(1 - (d - 1) / 10, 0, 1)
        else:
            v = np.clip((10 + 6 - d) / 6, 0, 1)
            if hasb:
                vb = np.clip((3 + 5 - dB) / 5, 0, 1)
                v = np.where(dB <= d + 0.5, vb, v)
        a[m] = v[m]
    return a


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def main():
    sheets = {n: load(n) for n in SHEETS}
    cent0 = centroids(sheets[PRIMARY][1], sheets[PRIMARY][2])
    import compose as CP                      # 草地、石板的颜色对齐样张（和底层大贴图同一个目标色）
    smp = np.asarray(Image.open(CP.SAMPLE).convert("RGB"), np.float32)
    for k, boxes in CP.SAMPLE_BOX.items():
        tgt = np.median(np.concatenate([smp[y0:y1, x0:x1].reshape(-1, 3) for x0, y0, x1, y1 in boxes], 0), 0)
        cent0[k] = tgt                        # 底层大贴图挪到的也是这个颜色（compose.match_tex）
    if (RAW / "tex_dirt.png").exists():       # 土路：对齐土路大贴图（不挪色）
        cent0["R"] = np.median(np.asarray(Image.open(RAW / "tex_dirt.png").convert("RGB"), np.float32).reshape(-1, 3), 0)
    report = {}
    rgba, cls_tiles = {}, {}
    for n, (d, img, lab) in sheets.items():
        c = centroids(img, lab)
        if True:
            img = color_match(img, c, cent0)
            c = centroids(img, lab)
        painted = classify(ndimage.gaussian_filter(img, (2.5, 2.5, 0)), c)     # 先模糊再分类（只用来验收，不动图），草叶纹理不误判
        a = overlay_alpha(lab) if OVERLAY else water_alpha(lab)   # 离岸距离按整张样板一起算（逐块算的话块边附近距离偏大，浅水带在接缝处被切出缺口）
        rgba[n] = np.concatenate([img, a[..., None] * 255.0], -1)
        cls_tiles[n] = (d, lab, painted)
    # 每块是否合格
    good = {}
    for n, (d, lab, painted) in cls_tiles.items():
        ok = bad = 0
        for t in d["tiles"]:
            i, j = t["i"], t["j"]
            sl = (slice(j * T, (j + 1) * T), slice(i * T, (i + 1) * T))
            if "fill" in t:
                v = (painted[sl] == t["fill"]).mean()
                g = v >= FILL_MIN
            else:
                b = t["pair"][1]
                m1, m2 = lab[sl] == b, painted[sl] == b
                v = (m1 & m2).sum() / max((m1 | m2).sum(), 1)
                g = v >= IOU_MIN
            good[(n, i, j)] = (g, float(v))
            ok += g
            bad += not g
        report[n] = f"合格 {ok} 块、走样不要 {bad} 块"
    # 第二档：某种块（地形对、块号、拐角种类）合格的不到 2 块时，从被卡的里按交并比从高到低补到 2 块（不低于 0.45）；
    # 接缝带仍只从第一档合格的块之间取，交接处由对边保证
    strict = dict(good)
    kinds, rejected = {}, {}
    for n, (d, lab, painted) in cls_tiles.items():
        for t in d["tiles"]:
            if "fill" in t: continue
            key = (t["pair"], t["state"], t["family"])
            g, v = good[(n, t["i"], t["j"])]
            if g: kinds[key] = kinds.get(key, 0) + 1
            elif v >= 0.45: rejected.setdefault(key, []).append((v, n, t["i"], t["j"]))
    relaxed = []
    for key, lst in rejected.items():
        for v, n, i, j in sorted(lst, reverse=True)[:max(0, 2 - kinds.get(key, 0))]:
            good[(n, i, j)] = (True, v)
            relaxed.append(f"{key[0]}{key[1]}{key[2]}@{n}({i},{j})={v:.2f}")
    report["第二档补收"] = relaxed
    # 标准接缝带和角块
    def corner_cls(d, x, y):
        return d["cls"][y][x]

    strips, patches = {}, {}
    order = [PRIMARY] + [n for n in SHEETS if n != PRIMARY]
    if OVERLAY:                                  # 上层：带岸坡的第二版样板优先，河岸（含水）的接缝带只从它们取
        order = [n for n in SHEETS if n.startswith("gw")] + [n for n in order if not n.startswith("gw")]
    for n in order:
        d, lab, painted = cls_tiles[n]
        img = rgba[n]
        nx, ny = d["nx"], d["ny"]
        cands = {}
        kind_at = {(t["i"], t["j"]): t.get("kind") for t in d["tiles"]}

        def link(a, b, c1, c2):
            if c1 == c2: return ""
            ka, kb = kind_at.get(a), kind_at.get(b)
            if ka in ("outer", "inner") and kb in ("outer", "inner") and ka != kb:
                return "d" + ka[0]                  # 斜穿还分方向：按上边（左边）那块是凸角 o 还是凹角 i
            return "p"

        for j in range(ny):
            for i in range(nx):
                if i + 1 < nx and strict[(n, i, j)][0] and strict[(n, i + 1, j)][0]:
                    c1, c2 = corner_cls(d, i + 1, j), corner_cls(d, i + 1, j + 1)
                    key = ("v", c1, c2, link((i, j), (i + 1, j), c1, c2))
                    x = (i + 1) * T
                    sl = (slice(j * T, (j + 1) * T), slice(x - D, x + D))
                    err = (lab[sl] != painted[sl]).mean()
                    cands.setdefault(key, []).append((err, img[sl].copy()))
                if j + 1 < ny and strict[(n, i, j)][0] and strict[(n, i, j + 1)][0]:
                    c1, c2 = corner_cls(d, i, j + 1), corner_cls(d, i + 1, j + 1)
                    key = ("h", c1, c2, link((i, j), (i, j + 1), c1, c2))
                    y = (j + 1) * T
                    sl = (slice(y - D, y + D), slice(i * T, (i + 1) * T))
                    err = (lab[sl] != painted[sl]).mean()
                    cands.setdefault(key, []).append((err, img[sl].copy()))
        for key, lst in cands.items():
            if key in strips: continue
            if OVERLAY and "W" in key[1:3] and not n.startswith("gw"): continue
            if key[1] == key[2] and key[1] in "GPW" and n != PRIMARY: continue     # 草沙水的整块边带只用基准张的
            strips[key] = min(lst, key=lambda e: e[0])[1]
        for y in range(1, ny):
            for x in range(1, nx):
                k = corner_cls(d, x, y)
                if k in patches or (k in "GPW" and n != PRIMARY): continue
                quad = [(x - 1, y - 1), (x, y - 1), (x - 1, y), (x, y)]
                if all(strict[(n, a, b)][0] for a, b in quad):
                    sl = (slice(y * T - D, y * T + D), slice(x * T - D, x * T + D))
                    if (painted[sl] == k).mean() > 0.97:
                        patches[k] = img[sl].copy()
    # 对边
    xs = np.arange(T) + 0.5
    wR = smooth(1 - (T - xs) / D)          # 离右边（接缝）越近越接近 1
    wL = smooth(1 - xs / D)
    YY, XX = np.mgrid[0:T, 0:T] + 0.5
    lib = []
    missing = set()
    for n in SHEETS:
        d, lab, painted = cls_tiles[n]
        img = rgba[n]
        for t in d["tiles"]:
            i, j = t["i"], t["j"]
            if not good[(n, i, j)][0]: continue
            if "fill" in t and t["fill"] == "W": continue
            if OVERLAY and ("fill" in t or (t["pair"] == "WG" and not n.startswith("gw"))): continue
            tl, tr = corner_cls(d, i, j), corner_cls(d, i + 1, j)
            bl, br = corner_cls(d, i, j + 1), corner_cls(d, i + 1, j + 1)
            base = img[j * T:(j + 1) * T, i * T:(i + 1) * T]
            crossed = {"r": tr != br, "l": tl != bl, "b": bl != br, "t": tl != tr}
            NAME = {"r": "right", "l": "left", "b": "bottom", "t": "top"}
            if "fill" in t or t["kind"] == "straight":
                versions = [("straight" if "fill" not in t else "fill", set())]
            else:
                cs = [k for k in "rlbt" if crossed[k]]
                versions = [("dd", set(cs)) if t["family"] == "chord" else ("pp", set())]
                versions += [("d_" + NAME[k], {k}) for k in cs]
            for vname, diag in versions:
                tile = base.copy()
                for side in "rlbt":
                    if side in "rl":
                        c1, c2 = (tr, br) if side == "r" else (tl, bl)
                        o = "v"
                    else:
                        c1, c2 = (bl, br) if side == "b" else (tl, tr)
                        o = "h"
                    if c1 == c2: lk = ""
                    elif side in diag:                       # 右边、下边：本块就是上（左）那块；左边、上边：上（左）那块是相反的拐角
                        mine = t["kind"][0]
                        lk = "d" + (mine if side in "rb" else {"o": "i", "i": "o"}[mine])
                    else: lk = "p"
                    key = (o, c1, c2, lk)
                    st = strips.get(key)
                    if st is None and lk.startswith("d"):
                        st = strips.get((o, c1, c2, "p"))
                        missing.add(key)
                    if st is None:
                        missing.add(key)
                        continue
                    if side == "r": tile[:, T - D:] = tile[:, T - D:] * (1 - wR[T - D:][None, :, None]) + st[:, :D] * wR[T - D:][None, :, None]
                    elif side == "l": tile[:, :D] = tile[:, :D] * (1 - wL[:D][None, :, None]) + st[:, D:] * wL[:D][None, :, None]
                    elif side == "b": tile[T - D:] = tile[T - D:] * (1 - wR[T - D:][:, None, None]) + st[:D] * wR[T - D:][:, None, None]
                    else: tile[:D] = tile[:D] * (1 - wL[:D][:, None, None]) + st[D:] * wL[:D][:, None, None]
                for (cx, cy, k) in ((0, 0, tl), (T, 0, tr), (0, T, bl), (T, T, br)):
                    p = patches.get(k)
                    if p is None:
                        missing.add(("角", k))
                        continue
                    r = np.hypot(XX - cx, YY - cy)
                    wc = smooth((2 * BW - r) / BW)[..., None]
                    ys, xs_ = (slice(D, 2 * D) if cy == 0 else slice(0, D)), (slice(D, 2 * D) if cx == 0 else slice(0, D))
                    rows, cols = (slice(0, D) if cy == 0 else slice(T - D, T)), (slice(0, D) if cx == 0 else slice(T - D, T))
                    tile[rows, cols] = tile[rows, cols] * (1 - wc[rows, cols]) + p[ys, xs_] * wc[rows, cols]
                e = dict(sheet=n, i=i, j=j, iou=round(good[(n, i, j)][1], 3), img=tile, version=vname)
                if "fill" in t: e["fill"] = t["fill"]
                else: e.update(pair=t["pair"], state=t["state"], family=vname, base=t["family"], kind=t["kind"])
                lib.append(e)
    # 图集和目录
    cols_n = 16
    rows_n = (len(lib) + cols_n - 1) // cols_n
    atlas = np.zeros((rows_n * T, cols_n * T, 4), np.float32)
    stem = "overlay" if OVERLAY else "tiles"
    cat = {"tile": T, "atlas": f"{stem}.png", "columns": cols_n, "pairs": {}, "fills": {}}
    for k, e in enumerate(lib):
        r, c = divmod(k, cols_n)
        atlas[r * T:(r + 1) * T, c * T:(c + 1) * T] = e["img"]
        if "fill" in e:
            cat["fills"].setdefault(e["fill"], []).append(k)
        else:
            cat["pairs"].setdefault(e["pair"], {}).setdefault(str(e["state"]), {}).setdefault(e["family"], []).append(k)
        e["index"] = k
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").write_text("", encoding="utf-8")             # 只让编辑器跳过产物目录
    Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8), "RGBA").save(OUT / cat["atlas"])
    json.dump(cat, open(OUT / f"{stem}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    meta = [{k: v for k, v in e.items() if k != "img"} for e in lib]
    json.dump(meta, open(OUT / f"{stem}_meta.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(report, "\n图块", len(lib), "张；缺接缝带", sorted(missing) or "无")
    for p, st in cat["pairs"].items():
        print(p, {s: {f: len(v) for f, v in fam.items()} for s, fam in sorted(st.items(), key=lambda x: int(x[0]))})
    print("整块", {k: len(v) for k, v in cat["fills"].items()})


if __name__ == "__main__":
    main()
