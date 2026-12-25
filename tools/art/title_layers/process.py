"""标题画面分层素材处理（2026-11-12，玩家体验会话）：
art_work/title_layers_20261112/raw/ → assets/ui/title/<季>/<层>.png 和 assets/ui/title/sprites/*.png。
- 天空：竖长图，宽缩到 1672，不抠；
- 窗灯：黑底，转成“亮度当透明度”的发光图（游戏里叠加）；
- 其余层、精灵帧：抠纯品红底（#FF00FF 附近的颜色变透明，边上去品红溢色）；
- 各层统一缩到 1672×941（样张的画布）。另出每季拼回整屏的检查图 .test_runs/title_layers_check/<季>.jpg。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/title_layers/process.py
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
RAW = os.path.join(ROOT, "art_work", "title_layers_20261112", "raw")
OUT = os.path.join(ROOT, "assets", "ui", "title")
CHECK = os.path.join(ROOT, ".test_runs", "title_layers_check")
W, H = 1672, 941
LAYERS = ["sky", "clouds", "mountains", "village", "lights", "fields", "foreground", "branch"]


def key_magenta(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # 品红程度：红蓝都高、绿低
    mag = np.clip((np.minimum(r, b) - g) / 255.0, 0, 1)
    alpha = np.clip(1.0 - (mag - 0.35) / 0.3, 0, 1)
    # 去品红溢色：半透明边上把红蓝往绿拉
    spill = np.clip(mag * 1.2, 0, 1)[..., None]
    rgb = a.copy()
    rgb[..., 0] = r - (r - g) * spill[..., 0] * 0.6
    rgb[..., 2] = b - (b - g) * spill[..., 0] * 0.6
    out = np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def glow(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    lum = a.max(axis=2)
    alpha = np.clip((lum - 18) / 200.0, 0, 1)
    rgb = np.where(alpha[..., None] > 0, np.clip(a / np.maximum(alpha[..., None], 0.05), 0, 255), 0)
    return Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA")


def season(name: str) -> None:
    os.makedirs(os.path.join(OUT, name), exist_ok=True)
    canvas = None
    for layer in LAYERS:
        im = Image.open(os.path.join(RAW, f"title_{name}_{layer}.png"))
        if layer == "sky":
            out = im.convert("RGB").resize((W, round(im.height * W / im.width)), Image.LANCZOS)
            out.save(os.path.join(OUT, name, "sky.png"))
            canvas = Image.new("RGBA", (W, H))
            canvas.alpha_composite(out.convert("RGBA").crop((0, out.height - H, W, out.height)))
            continue
        im = im.resize((W, H), Image.LANCZOS)
        out = glow(im) if layer == "lights" else key_magenta(im)
        out.save(os.path.join(OUT, name, f"{layer}.png"))
        if layer != "clouds": canvas.alpha_composite(out)
    os.makedirs(CHECK, exist_ok=True)
    canvas.convert("RGB").resize((W // 2, H // 2)).save(os.path.join(CHECK, f"{name}.jpg"), quality=85)


def sprites() -> None:
    os.makedirs(os.path.join(OUT, "sprites"), exist_ok=True)
    for f in ["frog", "sparrow", "birds", "beetle_real", "beetle_cute", "golden", "dragonfly", "petals", "ripple", "star"]:
        key_magenta(Image.open(os.path.join(RAW, f + ".png"))).save(os.path.join(OUT, "sprites", f + ".png"))


if __name__ == "__main__":
    for s in ["spring", "summer", "autumn", "winter"]: season(s)
    sprites()
    print("处理好了")


def _bands(occ: np.ndarray, gap: int) -> list:
    """一维占用 → 连续段 [起, 止)，间隔小于 gap 的并在一起。"""
    idx = np.nonzero(occ)[0]
    if len(idx) == 0: return []
    out = [[int(idx[0]), int(idx[0]) + 1]]
    for i in idx[1:]:
        if i - out[-1][1] <= gap: out[-1][1] = int(i) + 1
        else: out.append([int(i), int(i) + 1])
    return out


def slice_sprites() -> None:
    """按透明度找每一帧的框：先分行，再在每行里分列；写 assets/ui/title/sprites/sprites.json（{名字: [[[x,y,w,h], …] 每行一组]}）。"""
    import json
    table = {}
    for f in ["frog", "sparrow", "birds", "beetle_real", "beetle_cute", "golden", "dragonfly", "petals", "ripple", "star"]:
        a = np.asarray(Image.open(os.path.join(OUT, "sprites", f + ".png")))[..., 3] > 40
        rows = [r for r in _bands(a.any(axis=1), 12) if r[1] - r[0] > 6]
        sheet = []
        for r0, r1 in rows:
            cols = [list(c) for c in _bands(a[r0:r1].any(axis=0), 10) if c[1] - c[0] > 2]
            while len(cols) > 6:  # 每行都是 6 帧：零碎的羽毛、淡掉的涟漪会分出多余的段，和最近的那段并起来
                gaps = [cols[i + 1][0] - cols[i][1] for i in range(len(cols) - 1)]
                i = gaps.index(min(gaps))
                cols[i] = [cols[i][0], cols[i + 1][1]]
                del cols[i + 1]
            sheet.append([[c0, r0, c1 - c0, r1 - r0] for c0, c1 in cols])
        table[f] = sheet
        print(f, [len(r) for r in sheet])
    with open(os.path.join(OUT, "sprites", "sprites.json"), "w", encoding="utf-8") as fp:
        json.dump(table, fp, ensure_ascii=False)


if __name__ == "__main__":
    slice_sprites()
