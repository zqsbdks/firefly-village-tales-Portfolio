# 商店街返工（2026-11-22，主管：拼接都是缝）：一排几节绿篱、茶垄摞起来节与节之间有缝，改成按长度合成一整根。
# 竖的：取原图上 30% 当上端头、下 30% 当下端头，中间 40% 来回镜像铺满（镜像接缝两边一样，看不出断）；
# 横的：左右端头用 hedge_end_l / hedge_end_r（缩到同高），中间用 hedge_h 中段镜像铺。四季各出一份，同名同尺寸。
# 另外把石阶、石垣端头的内侧做 24 源像素的羽化（透明度渐变），盖在石垣横条上时和横条颜色接上，不出直缝。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/shop_street_long_pieces.py
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
A = ROOT / "assets/map_shop_street"
SEASONS = ["spring", "summer", "autumn", "winter"]
LONG_V = [("hedge_v", 6), ("hedge_v", 9), ("tea_row_v", 8)]
LONG_H = [("hedge_h", 6), ("hedge_h", 3)]


def blend_cat(parts, axis: int, ov: int = 16) -> np.ndarray:
    """几段首尾交叠 ov 像素拼起来，交叠处线性渐变混合（RGBA 预乘），接口不出线。"""
    out = parts[0].astype(np.float32)
    for p in parts[1:]:
        p = p.astype(np.float32)
        if axis == 0:
            n = min(ov, out.shape[0], p.shape[0])
            w = np.linspace(1.0, 0.0, n)[:, None, None]
            mix = out[-n:] * w + p[:n] * (1 - w)
            out = np.concatenate([out[:-n], mix, p[n:]], axis=0)
        else:
            n = min(ov, out.shape[1], p.shape[1])
            w = np.linspace(1.0, 0.0, n)[None, :, None]
            mix = out[:, -n:] * w + p[:, :n] * (1 - w)
            out = np.concatenate([out[:, :-n], mix, p[:, n:]], axis=1)
    return out.clip(0, 255).astype(np.uint8)


def fill(band: np.ndarray, length: int, axis: int, ov: int = 16) -> list:
    parts, n = [], 0
    step = band.shape[axis] - ov
    while n < length:
        parts.append(band)
        n += step
    return parts


def crop_len(a: np.ndarray, length: int, axis: int) -> np.ndarray:
    return a[:length] if axis == 0 else a[:, :length]


def long_v(src: np.ndarray, cells: int) -> np.ndarray:
    h = src.shape[0]
    top, mid, bot = src[: int(h * 0.35)], src[int(h * 0.3): int(h * 0.7)], src[int(h * 0.65):]
    target = cells * 64
    body = blend_cat([top] + fill(mid, target, 0), 0)
    body = crop_len(body, target - bot.shape[0] + 16, 0)
    return blend_cat([body, bot], 0)


def long_h(mid_src: np.ndarray, left: np.ndarray, right: np.ndarray, cells: int) -> np.ndarray:
    h = mid_src.shape[0]
    def fit(a):
        im = Image.fromarray(a)
        return np.array(im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS))
    left, right = fit(left), fit(right)
    left = left[:, : int(left.shape[1] * 0.6)]          # 端头只取外侧（不要它靠里那一侧的描边）
    right = right[:, int(right.shape[1] * 0.4):]
    w = mid_src.shape[1]
    mid = mid_src[:, int(w * 0.15): int(w * 0.85)]
    target = cells * 64
    body = blend_cat([left] + fill(mid, target, 1), 1)
    body = crop_len(body, target - right.shape[1] + 16, 1)
    return blend_cat([body, right], 1)


def feather(a: np.ndarray, sides: str, px: int = 24) -> np.ndarray:
    a = a.copy().astype(np.float32)
    w = a.shape[1]
    ramp = np.linspace(0.0, 1.0, px)
    if "l" in sides: a[:, :px, 3] *= ramp[None, :]
    if "r" in sides: a[:, w - px:, 3] *= ramp[::-1][None, :]
    return a.clip(0, 255).astype(np.uint8)


for s in SEASONS:
    d = A / s
    for name, cells in LONG_V:
        p = d / f"{name}.png"
        if p.exists():
            Image.fromarray(long_v(np.array(Image.open(p).convert("RGBA")), cells)).save(d / f"{name}_l{cells}.png")
    for name, cells in LONG_H:
        p, l, r = d / f"{name}.png", d / "hedge_end_l.png", d / "hedge_end_r.png"
        if p.exists() and l.exists() and r.exists():
            Image.fromarray(long_h(np.array(Image.open(p).convert("RGBA")), np.array(Image.open(l).convert("RGBA")),
                                   np.array(Image.open(r).convert("RGBA")), cells)).save(d / f"{name}_l{cells}.png")
    # 石阶两侧、端头内侧羽化（盖在横条上，颜色接上）
    for name, sides in [("ledge_stairs", "lr"), ("ledge_end_l", "r"), ("ledge_end_r", "l")]:
        p = d / f"{name}.png"
        if p.exists():
            Image.fromarray(feather(np.array(Image.open(p).convert("RGBA")), sides)).save(d / f"{name}_soft.png")
    # 石垣横条循环版：原图两头是圆角收口，循环铺时每隔一张露一道竖缝；切掉两头 30 像素，首尾 64 像素交叉渐变，铺起来无缝
    p = d / "ledge_straight.png"
    if p.exists():
        c = np.array(Image.open(p).convert("RGBA")).astype(np.float32)[:, 30:-30]
        n = 64
        L = c.shape[1] - n
        out = c[:, :L].copy()
        w = np.linspace(0.0, 1.0, n)[None, :, None]
        out[:, :n] = c[:, :n] * w + c[:, L:] * (1 - w)
        Image.fromarray(out.clip(0, 255).astype(np.uint8)).save(d / "ledge_straight_loop.png")
print("合成好了")
