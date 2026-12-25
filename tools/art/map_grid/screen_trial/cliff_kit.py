# 商店街全图 · 土崖图块套件 · 切块（2026-11-23，用户：“改成星露谷物语那样的”）。
# 网页照 cliff_guides.py 的摆位参考图画的样板（raw/sheet_cliffkit_<名>.png）→ 一次缩成每格 64 像素 → 按格切成件：
#   S 直崖 1 列、JD/JU 错台 2 列、SLM/SMR 石阶左帮＋第一级、最后一级＋右帮（各 2 列）、SM 石阶中间 1 列（可重复）、END 东头河边收头 2 列。
#   每件高 6 行：崖沿行 E 的上两行到下三行（WIN0..WIN1），放的时候左上角对齐 (列, E+WIN0)。
# 1) 颜色：整张按草地均值对到游戏草地贴图（tex_grass_matched.png）；崖面再按第一张的崖面均值对齐（只调崖附近）。
# 2) 透明：按网页实际画的颜色分出崖面、侧面、石阶、护岸（实心），离实心 KEEP 像素内的草原样留（草沿、崖脚草尖），再 FADE 像素淡出，露出底层地面贴图；
#    路面只留 4 像素；河水离护岸 8 像素后淡出，露出会动的水。
# 3) 对边：同一种边（崖面边、石阶中间边）只用一条标准接缝带（样板里两列相邻处原样取下的 32 像素），所有件的这条边都在 16 像素里渐变换成它，
#    任意两件只要边的种类、高度对得上，放在一起像素就连续（同地面交界块 tiles.py 的做法）。错台件右边比左边低/高一行，接缝带跟着挪一行。
# 只做缩放（一次）、调色、切框、遮罩、渐变拼接，不画新东西。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/cliff_kit.py
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import cliff_guides as CG  # noqa: E402

ROOT = HERE.parents[3]
RAW = CG.RAW
OUT = HERE / "assets/cliffkit"
T = 64
WIN0, WIN1 = -2, 4
KEEP, FADE = 12, 14
FOOT_KEEP, FOOT_FADE = 3, 6
SEAM = 16
SOLID = {"FU", "FL", "SD", "ST", "SR", "LT", "LR", "B"}
SHEETS = [n for n in CG.SHEETS if (RAW / f"sheet_cliffkit_{n}.png").exists()]
STRIPS = {"face": ("k1", 5, 2)}     # 标准接缝带：(样板, 接缝在第几列左边, 那里的 E)；石阶件另做（stair_pieces）


def tex_mean():
    g = np.asarray(Image.open(HERE / "assets/tex_grass_matched.png").convert("RGB"), np.float32)
    return g.reshape(-1, 3).mean(0)


def v3_face():
    """第九版（格子试验图第三版土崖件）崖面的平均颜色：新件的崖面对到它，和地面草地放在一起已经看过。"""
    d = ROOT / "art_work/screen_trial_20261123/cliff_v3"
    px = []
    for f in sorted(d.glob("cliff3_s_*.png")):
        a = np.asarray(Image.open(f).convert("RGBA"), np.float32)
        lum = a[..., :3] @ np.array([0.3, 0.59, 0.11])
        m = (a[..., 3] > 200) & (lum < 150) & (a[..., 0] > a[..., 1] + 15)
        px.append(a[m][:, :3])
    return np.concatenate(px).mean(0)


def load(name, face_ref=None):
    meta = json.load(open(RAW / f"cliffkit_{name}.json", encoding="utf-8"))
    img = np.asarray(Image.open(RAW / f"sheet_cliffkit_{name}.png").convert("RGB").resize((12 * T, 8 * T), Image.LANCZOS), np.float32)
    lab = np.load(RAW / f"cliffkit_{name}_lab.npy")
    # 调色分开做：草（按实际画的颜色认出来的草，含崖沿垂下的草尖）对到游戏草地贴图均值；崖面对到第九版用过的崖面均值（face_ref）
    grass = ndimage.binary_erosion(lab == "G", iterations=10)
    face = ndimage.binary_erosion(np.isin(lab, ["FU", "FL"]), iterations=6)
    gc, fc = img[grass].mean(0), img[face].mean(0)
    isg = (((img - gc) ** 2).sum(-1) < ((img - fc) ** 2).sum(-1)) & ~np.isin(lab, ["P", "R", "W", "B", "ST", "SR", "LT", "LR"])
    wg = ndimage.gaussian_filter(isg.astype(np.float32), 1.2)[..., None]
    g_gain = (tex_mean() / gc)[None, None, :]
    f_gain = (face_ref / fc)[None, None, :] if face_ref is not None else 1.0
    img = (img * g_gain * wg + img * f_gain * (1 - wg)).clip(0, 255)
    fmean = img[face].mean(0)
    # 按实际画的颜色分类（各类中心取参考图该色块往里缩几像素的均值）
    cent = {}
    for k in set(lab.ravel()):
        m = ndimage.binary_erosion(lab == k, iterations=2 if k == "SD" else 6)
        if m.sum() > 30: cent[k] = img[m].mean(0)
    ks = list(cent)
    dd = np.stack([((img - cent[k]) ** 2).sum(-1) for k in ks], -1)
    cls = np.array(ks)[dd.argmin(-1)]
    guide_solid = np.isin(lab, list(SOLID))
    near_guide = ndimage.distance_transform_edt(~guide_solid) <= 20
    solid = np.isin(cls, list(SOLID)) & near_guide | ndimage.binary_erosion(guide_solid, iterations=3)
    stair_g = np.isin(lab, ["ST", "SR", "LT", "LR"])                 # 土路和木桩台阶踏面颜色很近：路上只认台阶旁 6 像素内的
    if stair_g.any():
        solid &= ~(np.isin(lab, ["P", "R"]) & (ndimage.distance_transform_edt(~stair_g) > 6))
    solid = ndimage.binary_closing(solid, iterations=2)
    d = ndimage.distance_transform_edt(~solid)
    alpha = np.clip(1 - (d - KEEP) / FADE, 0, 1)
    road = np.isin(lab, ["P", "R"]) & ~solid
    alpha[road] = np.clip(1 - (d[road] - 4) / 6, 0, 1)
    water = (lab == "W") & ~solid
    alpha[water] = np.clip(1 - (d[water] - 8) / 6, 0, 1)
    # 崖脚以下网页画的草只留贴地 FOOT_KEEP 像素，FOOT_FADE 像素内换成底层草地（11-23 用户圈出崖脚发糊：两层草叶半透明叠得太宽会重影）。
    E = meta["E"]
    Hs = lab.shape[0]
    bpx = np.full(lab.shape[1], Hs, int)
    for x in range(lab.shape[1]):
        c = x // T
        es = [E[cc] for cc in (c - 1, c, c + 1) if 0 <= cc < len(E)]
        r0, r1 = (min(es) + 1) * T, min(Hs, (max(es) + 2) * T + 24)
        rr = np.nonzero(solid[r0:r1, x])[0]
        bpx[x] = r0 + rr.max() if len(rr) else (E[c] + 2) * T
    bpx = ndimage.median_filter(bpx, 9)
    gb = (np.arange(Hs)[:, None] > bpx[None, :]) & ~road & ~water
    alpha[gb] = np.minimum(alpha[gb], np.clip(1 - (d[gb] - FOOT_KEEP) / FOOT_FADE, 0, 1))
    rgba = np.concatenate([img, alpha[..., None] * 255], -1).astype(np.float32)
    if meta.get("water"):
        # 河边收头件只要崖面：网页画的护岸、河水和护岸旁的草都不要，用地图自己的护岸（不叠两层）。
        # 崖面在最后一列第 END_CUT 像素齐整收住，收口 6 像素压暗当侧面。
        cut = (meta["water"] - 1) * T + END_CUT
        rgba[:, cut:, 3] = 0
        nonface = ~np.isin(cls, ["FU", "FL", "SD"])
        for k in range(1, 17):                                     # 收口旁的草（崖顶草沿、崖脚草尖）16 像素渐隐，不留竖缝
            col = rgba[:, cut - k, 3]
            col[nonface[:, cut - k]] *= k / 17
        for k in range(6):
            rgba[:, cut - 1 - k, :3] *= 0.62 + 0.06 * k
        fx = ndimage.distance_transform_edt(~ndimage.binary_dilation(np.isin(lab, ["FU", "FL", "SD"]), iterations=4))
        far = np.zeros(lab.shape, bool)
        far[:, (meta["water"] - 2) * T:] = True
        a = rgba[..., 3]
        a[far] = np.minimum(a[far], np.clip(1 - (fx[far] - KEEP) / FADE, 0, 1) * 255)   # 收头附近的草只跟着崖面留，不跟着网页护岸留
    face_solid = solid & ~np.isin(lab, ["B", "W"])
    rgba, dev = warp(rgba, face_solid, meta)
    print(name, "崖顶/崖脚和标准差（像素）", dev)
    return meta, rgba, fmean, cls


BAND = 12
END_CUT = 46                         # 收头件崖面在最后一列第 46 像素收住：地图护岸石头最左到 44～56 像素，崖面不压石头（11-23 试过压石头、按石头轮廓切，程序认不全护岸石头，都不干净）


def warp(rgba, solid, meta):
    """网页画的崖面高度和参考图有出入（矮了或下沉十几到二十几像素）：每列量实际崖顶 t、崖脚 b（实心的第一行、最后一行，取列中间 40 像素的中位数），
    按列把 [t, b] 线性拉到标准 [E, E+2] 行，上面、下面整段平移；相邻两列在接缝两边各 BAND 像素里渐变，错台处崖顶崖脚跟着台阶走。"""
    E = meta["E"]
    xw = meta.get("water") or 12
    H, Wp = solid.shape
    par = []
    dev = []
    mids = {x for (sl, m0, m1, sr, kind) in meta.get("stairs", []) for x in range(m0, m1 + 1)}
    for x in range(12):
        xs = x if x < xw else xw - 1
        e = E[xs]
        if xs in mids:                                               # 台阶整块不拉（台阶是硬的，最下一级压到路上几像素正常）
            par.append((e * T, (e + 2) * T, e * T, (e + 2) * T)); dev.append((0, 0)); continue
        y0, y1 = (e - 1) * T, min(H, (e + 3) * T)
        ts, bs = [], []
        for px in range(xs * T + 12, xs * T + 52):
            r = np.nonzero(solid[y0:y1, px])[0]
            if len(r): ts.append(y0 + r.min()); bs.append(y0 + r.max())
        t, b = (np.median(ts), np.median(bs)) if ts else (e * T, (e + 2) * T)
        par.append((t, b, e * T, (e + 2) * T))
        dev.append((round(t - e * T), round(b - (e + 2) * T)))
    par = np.array(par, np.float32)
    # 每个像素列用的参数：同一档的两列在接缝两边 BAND 像素里渐变。
    # 错台处（两列 E 不同）：离错台 16 像素内两边整体同样平移（两列平均的偏差），网页画的错台（侧面、拐角草）原样保住；
    # 往外 40 像素渐变到各自的拉齐量，件的外边仍是标准高度（11-23 先试过格子线两边渐变、按错台边一刀切，都把错台拉错位）。
    pp = np.array([par[min(px // T, 11)] for px in range(Wp)], np.float32)
    Ecol = [E[x if x < xw else xw - 1] for x in range(12)]
    for x in range(1, 12):
        if Ecol[x] == Ecol[x - 1]: continue
        offs = [((par[c][0] - par[c][2]) + (par[c][1] - par[c][3])) / 2 for c in (x - 1, x)]
        o = sum(offs) / 2
        for px in range(max(0, x * T - T), min(Wp, x * T + T)):
            c = px // T
            t, b, T0, B0 = par[c]
            w = float(np.clip((abs(px + 0.5 - x * T) - 16) / 40, 0, 1))
            pp[px] = (T0 + o + (t - T0 - o) * w, B0 + o + (b - B0 - o) * w, T0, B0)
    for x in range(1, 12):
        if Ecol[x] != Ecol[x - 1]: continue
        for u in range(-BAND, BAND):
            px = x * T + u
            w = 0.5 + 0.5 * abs(u + 0.5) / BAND
            pp[px] = (par[x] if u >= 0 else par[x - 1]) * w + (par[x - 1] if u >= 0 else par[x]) * (1 - w)
    out = np.zeros_like(rgba)
    ys = np.arange(H, dtype=np.float32)
    for px in range(Wp):
        t, b, T0, B0 = pp[px]
        sy = np.where(ys < T0, ys - T0 + t, np.where(ys > B0, ys - B0 + b, t + (ys - T0) * (b - t) / (B0 - T0)))
        sy = np.clip(sy, 0, H - 1)
        i0 = np.floor(sy).astype(int)
        i1 = np.minimum(i0 + 1, H - 1)
        f = (sy - i0)[:, None]
        out[:, px] = rgba[i0, px] * (1 - f) + rgba[i1, px] * f
    return out, dev


def window(rgba, x, w, e, shift=0):
    """取第 x 列起 w 列、崖沿行 e 的窗口（6 行）；超出样板的部分透明。shift：整体往下挪几行（接缝带对错台用）。"""
    H = (WIN1 - WIN0) * T
    out = np.zeros((H, w * T, 4), np.float32)
    y0 = (e + WIN0 - shift) * T
    for yy in range(H):
        sy = y0 + yy
        if 0 <= sy < rgba.shape[0]: out[yy] = rgba[sy, x * T:(x + w) * T]
    return out


def premul(a):
    b = a.copy()
    b[..., :3] *= a[..., 3:4] / 255
    return b


def unpremul(b):
    a = b.copy()
    al = np.maximum(b[..., 3:4], 1e-3)
    a[..., :3] = np.where(b[..., 3:4] > 0.5, b[..., :3] * 255 / al, 0)
    return a


def blend_edge(piece, strip, side, shift=0):
    """piece 的左/右 SEAM 像素渐变换成标准接缝带（strip 32 像素宽：左 16 是接缝左边，右 16 是右边）。shift：这条边比窗口基准低几行。"""
    p, s = premul(piece), premul(np.roll(strip, shift * T, axis=0))
    if shift > 0: s[:shift * T] = 0
    if shift < 0: s[shift * T:] = 0
    W = p.shape[1]
    for dpx in range(SEAM):
        w = 1 - dpx / SEAM
        if side == "L":
            p[:, dpx] = w * s[:, SEAM + dpx] + (1 - w) * p[:, dpx]
        else:
            p[:, W - 1 - dpx] = w * s[:, SEAM - 1 - dpx] + (1 - w) * p[:, W - 1 - dpx]
    return unpremul(p)


def specs(meta):
    E = meta["E"]
    xw = meta.get("water") or 12
    out = []
    sc = {}
    for (sl, m0, m1, sr, kind) in meta.get("stairs", []):
        for x in range(sl, sr + 1): sc[x] = "wall" if x in (sl, sr) else "mid"
        out.append((f"SLM_{kind}", sl, 2, E[sl], ("face", 0), (kind, 0)))
        out.append((f"SMR_{kind}", m1, 2, E[m1], (kind, 0), ("face", 0)))
        for x in range(m0, m1 + 1):
            out.append((f"SM_{kind}", x, 1, E[x], (kind, 0), (kind, 0)))
    last = min(11, xw)
    for x in range(1, last):
        if sc.get(x) == "mid": continue
        if x + 1 < last and E[x + 1] != E[x] and x not in sc and x + 1 not in sc and E[x - 1] == E[x] and (x + 2 >= 12 or E[x + 2] == E[x + 1]):
            d = E[x + 1] - E[x]
            out.append(("JD" if d > 0 else "JU", x, 2, E[x], ("face", 0), ("face", d)))
        if x + 1 < xw and E[x - 1] == E[x] == E[x + 1] and sc.get(x - 1) != "mid" and sc.get(x + 1) != "mid" and x not in sc:
            out.append(("S", x, 1, E[x], ("face", 0), ("face", 0)))
    if xw < 12:
        out.append(("END", xw - 1, 2, E[xw - 1], ("face", 0), None))
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for f in OUT.glob("*.png"): f.unlink()
    sheets, face_ref = {}, v3_face()
    print("第九版崖面均值", face_ref.round(1))
    clss = {}
    for n in SHEETS:
        meta, rgba, fm, cls = load(n, face_ref)
        sheets[n] = (meta, rgba)
        clss[n] = cls
        print(n, "崖面均值", fm.round(1))
    strips = {}
    for k, (n, x, e) in STRIPS.items():
        if n in sheets: strips[k] = window_cols(sheets[n][1], x * T - SEAM, 2 * SEAM, e)
    kit = {}
    for n, (meta, rgba) in sheets.items():
        for typ, pc in stair_pieces(meta, rgba, clss[n]):
            pc = blend_edge(pc, strips["face"], "L") if typ.startswith("SLM") else pc
            pc = blend_edge(pc, strips["face"], "R") if typ.startswith("SMR") else pc
            fn = f"{typ}_{n}.png"
            Image.fromarray(pc.clip(0, 255).astype(np.uint8), "RGBA").save(OUT / fn)
            kit.setdefault(typ, []).append(fn)
        for typ, x, w, e, le, re_ in specs(meta):
            if typ.startswith("S") and "_" in typ: continue             # 石阶件另做（stair_pieces）
            pc = window(rgba, x, w, e)
            if le and le[0] in strips: pc = blend_edge(pc, strips[le[0]], "L", le[1])
            if re_ and re_[0] in strips: pc = blend_edge(pc, strips[re_[0]], "R", re_[1])
            fn = f"{typ}_{n}_{x}.png"
            Image.fromarray(pc.clip(0, 255).astype(np.uint8), "RGBA").save(OUT / fn)
            kit.setdefault(typ, []).append(fn)
    json.dump(dict(win0=WIN0, win1=WIN1, pieces=kit), open(OUT / "kit.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print({k: len(v) for k, v in kit.items()})


def stair_pieces(meta, rgba, cls):
    """石阶件（11-23 用户圈出宽石阶中间一道竖线：原来的标准接缝带正好取在两块石板的接缝上，每个接缝都重复一遍）。
    改法：量出网页画的台阶左右两头 L、R；在台阶里找一段 32 像素宽、没有竖缝的踏步（左右相邻列差最小），和它的左右镜像拼成 64 像素的中间块 SM，
    可以无缝重复；左帮件 SLM = 网页画的左帮（L 左边一列）+ 中间块，右帮件 SMR = 中间块 + 网页画的右帮（R 右边一列），交界 6 像素渐变。"""
    out = []
    E = meta["E"]
    for (sl, m0, m1, sr, kind) in meta.get("stairs", []):
        e = E[m0]
        y0, y1 = e * T + 8, (e + 2) * T - 8
        frac = (~np.isin(cls[y0:y1], ["FU", "FL", "G"])).mean(0)     # 崖面那两行里不是崖面、不是草的就是台阶连两帮（立面深色会认成侧面色）
        xs = np.nonzero(frac > 0.6)[0]
        xs = xs[(xs > sl * T) & (xs < (sr + 1) * T)]
        L, R = int(xs.min()), int(xs.max()) + 1
        lum = rgba[e * T:(e + 2) * T, :, :3].mean(-1)
        gx = np.abs(np.diff(lum, axis=1)).mean(0)
        best = min(range(L + 8, R - 8 - 32), key=lambda b: gx[b:b + 31].max())
        band = window_cols(rgba, best, 32, e)
        tile = np.concatenate([band, band[:, ::-1]], 1)
        k0 = 12
        slm = premul(window_cols(rgba, L - T, 2 * T, e))
        smr = premul(window_cols(rgba, R - T, 2 * T, e))
        tp = premul(tile)
        for k in range(k0 - 6, T):
            w = min(1.0, (k - (k0 - 6)) / 6)
            slm[:, T + k] = slm[:, T + k] * (1 - w) + tp[:, k] * w
        for k in range(0, T - k0 + 6):
            w = min(1.0, (T - k0 + 6 - k) / 6)
            smr[:, k] = smr[:, k] * (1 - w) + tp[:, k] * w
        print(kind, "台阶两头", L, R, "中间块取", best)
        out += [(f"SLM_{kind}", unpremul(slm)), (f"SM_{kind}", tile), (f"SMR_{kind}", unpremul(smr))]
    return out


def window_cols(rgba, px0, wpx, e):
    H = (WIN1 - WIN0) * T
    out = np.zeros((H, wpx, 4), np.float32)
    y0 = (e + WIN0) * T
    for yy in range(H):
        sy = y0 + yy
        if 0 <= sy < rgba.shape[0]: out[yy] = rgba[sy, px0:px0 + wpx]
    return out


if __name__ == "__main__":
    main()
