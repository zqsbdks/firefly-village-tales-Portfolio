# 北阶试做第三关四季版（2026-11-22）：把 ChatGPT 网页画的三季版（同一对话，附春天母版的截块，一张图画夏、秋、冬三季）
# 拆开、逐件对齐回春天母版的坐标，存成和春天母版同尺寸、同位置的季节母版 raw/so_<件>_<季节>.png，切图脚本照原坐标重切。
# 对齐：先按不透明范围缩放到春天那件的范围，再在 ±10 像素、±3% 里找和春天那件边缘最吻合的位置和大小（只做缩放平移，不画东西）。
# 三种图（附图见 raw/season_src_*.png）：
#   t1     石阶截块 (700,380)～(1300,800)，三排：夏、秋、冬 → so_t1_terrace_<季节>.png
#   t3     长墙截块 (0,260)～(1536,800)，三排 → so_t3_terrace_long_<季节>.png
#   banks  三列夏、秋、冬，每列从上到下：北池石岸一段 (400,120)～(1150,360)、泥岸一段 (400,120)～(1150,380)、落脚石板（t5 整件）
#          → so_t4_north_pond_<季节>.png、so_t6_mud_bank_<季节>.png、so_t5_stair_landing_<季节>.png，另出 <季节>/stair_landing.png
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/samples/season_masters.py <t1|t3|banks> <网页图.png>
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage, signal

ROOT = Path(__file__).resolve().parents[4]
ART = ROOT / "art_work/shop_street_outdoor_20261122"
sys.path.insert(0, str(ART))
from cut import unmagenta  # noqa: E402

RAW = ART / "raw"
SEASONS = ["summer", "autumn", "winter"]
MAG = np.array([255, 0, 255], np.uint8)
# 每件：(母版名, 截块框, 重点区域)。重点区域（截块里的坐标）是切图真正用到的那块，按它的边缘做相关匹配对齐（网页会改两边比例，
# 比如石阶截块里把挡墙画宽、石阶画窄），没写的按整件不透明范围对齐。
SPECS = {
    "t1": [("so_t1_terrace", (700, 380, 1300, 800), (73, 0, 524, 420))],          # 石阶五格：母版 x773～1224
    "t3": [("so_t3_terrace_long", (0, 260, 1536, 800), None)],
    "banks": [("so_t4_north_pond", (400, 120, 1150, 360), (150, 40, 600, 200)),     # 盖石、岸面、浅水带的中段（两头网页会画成弯的）
              ("so_t6_mud_bank", (400, 120, 1150, 380), (150, 60, 600, 200)),
              ("so_t5_stair_landing", (299, 199, 1220, 807), None)],
}


def items(alpha, n_groups, axis):
    """按 axis（0 竖着排、1 横着排）把内容分成 n_groups 组，返回每组的 (y0, x0, y1, x1)，从上到下或从左到右。"""
    prof = alpha.any(axis=1 - axis) if axis == 0 else alpha.any(axis=0)
    lab, k = ndimage.label(ndimage.binary_closing(prof, iterations=6))
    runs = sorted(ndimage.find_objects(lab), key=lambda s: -(s[0].stop - s[0].start))[:n_groups]
    runs = sorted(runs, key=lambda s: s[0].start)
    out = []
    for r in runs:
        sub = alpha[r[0], :] if axis == 0 else alpha[:, r[0]]
        ys, xs = np.nonzero(sub)
        if axis == 0:
            out.append((r[0].start + ys.min(), xs.min(), r[0].start + ys.max() + 1, xs.max() + 1))
        else:
            out.append((ys.min(), r[0].start + xs.min(), ys.max() + 1, r[0].start + xs.max() + 1))
    assert len(out) == n_groups, (len(out), n_groups)
    return out


def edges(rgba):
    g = rgba[..., :3].astype(np.float32).mean(axis=2) * (rgba[..., 3] > 128)
    return np.hypot(ndimage.sobel(g, 0), ndimage.sobel(g, 1))


def fit(season_rgba, ref_rgba):
    """把季节那件对到春天那件上：返回和 ref 同尺寸的 RGBA。"""
    ra = ref_rgba[..., 3] > 128
    ys, xs = np.nonzero(ra)
    ry0, rx0, ry1, rx1 = ys.min(), xs.min(), ys.max() + 1, xs.max() + 1
    sa = season_rgba[..., 3] > 128
    ys, xs = np.nonzero(sa)
    src = Image.fromarray(season_rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    er = edges(ref_rgba)
    best = None
    H, W = ref_rgba.shape[:2]
    for sc in (0.97, 0.985, 1.0, 1.015, 1.03):
        w = max(8, round((rx1 - rx0) * sc))
        h = max(8, round((ry1 - ry0) * sc))
        im = np.array(src.resize((w, h), Image.LANCZOS))
        for dy in range(-10, 11, 2):
            for dx in range(-10, 11, 2):
                y0 = ry0 + (ry1 - ry0 - h) // 2 + dy
                x0 = rx0 + (rx1 - rx0 - w) // 2 + dx
                canvas = np.zeros_like(ref_rgba)
                ya, xa = max(0, y0), max(0, x0)
                yb, xb = min(H, y0 + h), min(W, x0 + w)
                if yb <= ya or xb <= xa:
                    continue
                canvas[ya:yb, xa:xb] = im[ya - y0:yb - y0, xa - x0:xb - x0]
                es = edges(canvas)
                score = float((es * er).sum() / (np.sqrt((es * es).sum() * (er * er).sum()) + 1e-6))
                if best is None or score > best[0]:
                    best = (score, canvas, sc, dx, dy)
    return best


def fit_feature(season_rgba, ref_rgba, feat):
    """先按不透明范围粗对，再横向缩放 0.85～1.5、竖向 0.95～1.05，用重点区域的边缘做 FFT 相关找最吻合的位置。"""
    ra = ref_rgba[..., 3] > 128
    ys, xs = np.nonzero(ra)
    ry0, rx0, ry1, rx1 = ys.min(), xs.min(), ys.max() + 1, xs.max() + 1
    sa = season_rgba[..., 3] > 128
    ys, xs = np.nonzero(sa)
    src = Image.fromarray(season_rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    fx0, fy0, fx1, fy1 = feat
    tpl = edges(ref_rgba)[fy0:fy1, fx0:fx1]
    tpl = tpl - tpl.mean()
    tn = np.sqrt((tpl * tpl).sum()) + 1e-6
    H, W = ref_rgba.shape[:2]
    pad = 80
    best = None
    for sy in (0.95, 0.975, 1.0, 1.025, 1.05):
        for sx in np.arange(0.85, 1.501, 0.01):
            w = max(8, round((rx1 - rx0) * sx))
            h = max(8, round((ry1 - ry0) * sy))
            im = np.array(src.resize((w, h), Image.LANCZOS))
            canvas = np.zeros((H + 2 * pad, W + 2 * pad, 4), np.uint8)
            y0 = pad + ry0 + (ry1 - ry0 - h) // 2
            x0 = pad + rx0 + (rx1 - rx0 - w) // 2
            ya, xa = max(0, y0), max(0, x0)
            yb, xb = min(canvas.shape[0], y0 + h), min(canvas.shape[1], x0 + w)
            canvas[ya:yb, xa:xb] = im[ya - y0:yb - y0, xa - x0:xb - x0]
            e = edges(canvas)
            num = signal.fftconvolve(e, tpl[::-1, ::-1], mode="valid")
            den = np.sqrt(np.maximum(signal.fftconvolve(e * e, np.ones_like(tpl), mode="valid"), 1e-6)) * tn
            sc = num / den
            py, px = np.unravel_index(np.argmax(sc), sc.shape)
            if best is None or sc[py, px] > best[0]:
                best = (float(sc[py, px]), canvas, py, px, sx, sy)
    score, canvas, py, px, sx, sy = best
    oy, ox = py - fy0, px - fx0                         # 画布里的 (oy+y, ox+x) 对到截块里的 (y, x)
    out = canvas[oy:oy + H, ox:ox + W]
    if out.shape[:2] != (H, W):
        full = np.zeros((H, W, 4), np.uint8)
        full[:out.shape[0], :out.shape[1]] = out
        out = full
    return score, out, (round(sx, 3), sy), ox - pad, oy - pad


def main():
    kind, sheet_path = sys.argv[1], Path(sys.argv[2])
    sheet = unmagenta(np.array(Image.open(sheet_path).convert("RGB")))
    alpha = sheet[..., 3] > 128
    specs = SPECS[kind]
    if kind == "banks":
        cols = items(alpha, 3, 1)                                  # 三列：夏、秋、冬
        cells = []
        for (y0, x0, y1, x1) in cols:
            sub = alpha[:, x0:x1]
            rows = items(sub, 3, 0)
            cells.append([(a, x0 + b, c, x0 + d) for (a, b, c, d) in rows])
    else:
        rows = items(alpha, 3, 0)                                  # 三排：夏、秋、冬
        cells = [[r] for r in rows]
    report = []
    for si, season in enumerate(SEASONS):
        for (name, box, feat), (y0, x0, y1, x1) in zip(specs, cells[si]):
            spring = np.array(Image.open(RAW / f"{name}_spring.png").convert("RGB"))
            ref = unmagenta(spring[box[1]:box[3], box[0]:box[2]])
            if feat is None:
                score, fitted, sc, dx, dy = fit(sheet[y0:y1, x0:x1], ref)
            else:
                score, fitted, sc, dx, dy = fit_feature(sheet[y0:y1, x0:x1], ref, feat)
            out = np.tile(MAG, (spring.shape[0], spring.shape[1], 1))
            a = fitted[..., 3:4].astype(np.float32) / 255.0
            region = out[box[1]:box[3], box[0]:box[2]].astype(np.float32)
            out[box[1]:box[3], box[0]:box[2]] = (fitted[..., :3] * a + region * (1 - a)).astype(np.uint8)
            dst = RAW / f"{name}_{season}.png"
            Image.fromarray(out).save(dst)
            report.append(f"{dst.name}：缩放 {sc}、平移 ({dx},{dy})、边缘吻合 {score:.3f}")
            if name == "so_t5_stair_landing":                      # 落脚石板：和春天 stair_landing.png 同一个变换（整件框缩到 192×126）
                land = unmagenta(out)[204:801, 304:1214]                # 和春天那张对过：这个框缩到 192×126 和现用的差 1 以内
                d = ROOT / "assets/map_shop_street" / season
                d.mkdir(parents=True, exist_ok=True)
                Image.fromarray(land).resize((192, 126), Image.LANCZOS).save(d / "stair_landing.png")
    print("\n".join(report))


if __name__ == "__main__":
    main()
