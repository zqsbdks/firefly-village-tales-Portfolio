"""家具开关的另一个样子（2026-11-16，docs/gameplay/家具互动.md 第四节）：把 GPT 出的“关灯／熄火／开机”原图做成和原图同画布、同轮廓的图。

用法：
  uv run --offline --with pillow --with numpy python tools/art/furniture_switch/make_switch_art.py <原图母版> <原图地图版> <GPT 原图> <输出地图版> [--master-out <输出母版>] [--threshold 40]

做法：
1. GPT 原图去纯品红底（边上混了品红的按品红含量估透明度再减掉品红）。
2. 按不透明部分的包围盒缩放、对齐到原母版的包围盒（同画布、同脚底）。
3. 只取和原母版颜色差得多的地方（灯罩、火、屏幕），羽化后叠回原母版；轮廓、透明度一律用原图的，换图时不跳。
4. 地图版 = 原地图版 + （新母版缩小 − 原母版缩小），没变的像素和原地图版完全一样。
"""
import argparse
import numpy as np
from PIL import Image, ImageFilter


def unmagenta(img: Image.Image) -> np.ndarray:
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    k = np.clip(np.minimum(r, b) - g, 0.0, 1.0)  # 品红含量
    k = np.where(k > 0.75, 1.0, k)  # GPT 的品红底常不纯（如 239,13,242），品红含量够高的都算底
    alpha = 1.0 - k
    rgb = np.empty_like(a)
    safe = np.maximum(alpha, 1e-4)
    rgb[..., 0] = np.clip((r - k) / safe, 0, 1)
    rgb[..., 1] = np.clip(g / safe, 0, 1)
    rgb[..., 2] = np.clip((b - k) / safe, 0, 1)
    return np.dstack([rgb, alpha])


def bbox(alpha: np.ndarray, cut: float = 0.5):
    ys, xs = np.nonzero(alpha > cut)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def premul_resize(arr: np.ndarray, size) -> np.ndarray:
    pm = arr.copy()
    pm[..., :3] *= pm[..., 3:4]
    chans = [np.asarray(Image.fromarray((pm[..., i] * 255).astype(np.float32), mode="F").resize(size, Image.LANCZOS)) / 255.0 for i in range(4)]
    out = np.dstack(chans)
    out = np.clip(out, 0, 1)
    a = np.maximum(out[..., 3:4], 1e-4)
    out[..., :3] = np.where(out[..., 3:4] > 1e-4, out[..., :3] / a, 0)
    return np.clip(out, 0, 1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("master")
    ap.add_argument("map")
    ap.add_argument("raw")
    ap.add_argument("out")
    ap.add_argument("--master-out")
    ap.add_argument("--threshold", type=float, default=40.0)
    ap.add_argument("--shape", action="store_true")
    ap.add_argument("--align", default="top", choices=["top", "left"])
    o = ap.parse_args()
    om = np.asarray(Image.open(o.master).convert("RGBA")).astype(np.float32) / 255.0
    omap = np.asarray(Image.open(o.map).convert("RGBA")).astype(np.float32) / 255.0
    gen = unmagenta(Image.open(o.raw))
    x0, y0, x1, y1 = bbox(om[..., 3])
    g0, h0, g1, h1 = bbox(gen[..., 3])
    crop = gen[h0:h1, g0:g1]
    if o.shape:
        # 形状会变的（竹帘卷起、障子拉开）：top 按宽度缩、贴原图上沿；left 按高度缩、贴原图左沿；透明度用新图的
        k = (x1 - x0) / crop.shape[1] if o.align == "top" else (y1 - y0) / crop.shape[0]
        w, h = max(1, round(crop.shape[1] * k)), max(1, round(crop.shape[0] * k))
        fit = premul_resize(crop, (w, h))
        new = np.zeros_like(om)
        hh, ww = min(h, om.shape[0] - y0), min(w, om.shape[1] - x0)
        new[y0:y0 + hh, x0:x0 + ww] = fit[:hh, :ww]
        if o.master_out:
            Image.fromarray((np.clip(new, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(o.master_out)
        size = (omap.shape[1], omap.shape[0])
        out = premul_resize(new, size)
        Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(o.out)
        print("ok", o.out, size, "shape")
        return
    fit = premul_resize(crop, (x1 - x0, y1 - y0))
    alt = om.copy()
    alt[y0:y1, x0:x1, :3] = fit[..., :3]
    # 和原图差得多的地方才换（RGB 距离，0～255），羽化一点
    diff = np.sqrt(((alt[..., :3] - om[..., :3]) ** 2).sum(-1)) * 255.0
    mask = (diff > o.threshold).astype(np.float32) * (om[..., 3] > 0.5)
    m = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.5))
    m = np.asarray(m).astype(np.float32)[..., None] / 255.0
    new = om.copy()
    new[..., :3] = om[..., :3] * (1 - m) + alt[..., :3] * m
    if o.master_out:
        Image.fromarray((np.clip(new, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(o.master_out)
    size = (omap.shape[1], omap.shape[0])
    delta = premul_resize(new, size)[..., :3] - premul_resize(om, size)[..., :3]
    out = omap.copy()
    out[..., :3] = np.clip(omap[..., :3] + delta, 0, 1)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(o.out)
    print("ok", o.out, size, "changed %.1f%%" % (100.0 * float((m[..., 0] > 0.5).sum()) / max(1.0, float((om[..., 3] > 0.5).sum()))))


if __name__ == "__main__":
    main()
