"""钓鱼全屏背景水的遮罩（2026-11-14，docs/gameplay/钓鱼手感方案.md 4.1：背景水动起来，石头水草不动）。

背景 assets/minigames/fishing/water_<地点>.png 由着色器 ui/clear_farm/fishing_water.gdshader 画成会动的水；
遮罩里白的是水（会晃、水纹会流），黑的是石头、水草、荷叶、红叶（不动）。按颜色自动抠，但只在每张图手写的框里抠：
石头水草都在画面边上，框外一律算水（免得池塘浅水的黄绿底、白色水纹被当成石头）。再闭运算、补洞、外扩几像素，
缩成一半存 assets/minigames/fishing/mask/water_<地点>_mask.png（着色器线性采样，边是软的）。不用新画图。

用法：uv run --offline --with pillow --with numpy python -I tools/art/fishing/make_water_masks.py [--check 预览图路径]
  --check：另存一张预览（石头水草染红盖在原图上，七张拼一起），改了框逐张看图再修。
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[3]
SRC = ROOT / "assets" / "minigames" / "fishing"
OUT = SRC / "mask"

# 框：原图像素（左, 上, 右, 下），原图 1672×941。框住石头、水草、荷叶、红叶，框可以大一点，框里的水按颜色认出来。
BOXES = {
    "pond": [(0, 0, 300, 250), (1440, 320, 1672, 580), (0, 640, 270, 941), (225, 750, 395, 855), (1180, 820, 1320, 905), (1295, 745, 1545, 900)],
    "river": [(0, 40, 270, 250), (1420, 520, 1672, 760), (1600, 90, 1672, 260)],
    "stream": [(0, 0, 230, 330), (1400, 30, 1672, 300), (0, 520, 270, 880)],
    "lake": [(1260, 0, 1672, 210), (0, 470, 430, 941)],
    "sea": [(1430, 270, 1672, 525), (0, 550, 260, 941)],
    "onsen": [(0, 80, 310, 330), (1200, 0, 1672, 260), (1430, 285, 1672, 570), (0, 700, 310, 941)],
    "cave": [(0, 0, 300, 320), (1380, 280, 1672, 600), (0, 660, 300, 941)],
}
GROW = 3  # 外扩几像素：晃动的水不会把石头的描边扯进来
CLOSE = {"cave": 11}  # 闭运算多大（默认 7）：地下河的石头纹理碎，用大一点的连成整块


def water_like(rgb: np.ndarray, site: str) -> np.ndarray:
    """框里哪些像素是水。rgb 是 0～255 的 float 数组 (h, w, 3)。"""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hi, lo = rgb.max(axis=-1), rgb.min(axis=-1)
    white = (lo > 200) & (hi - lo < 45)  # 白色水纹、浪花
    if site == "cave":
        # 地下河：水几乎不带红（红 0～2），石头连暗面都带一点红（18～30），蘑菇是浅青
        return ((r < 12) & (b - r > 30)) | white
    # 别处：水偏蓝绿（蓝比红多、绿不比蓝多太多）；石头偏棕灰（红不比蓝少），水草荷叶偏绿（绿比蓝多得多），红叶偏红
    return ((b - r > 15) & (g - b < 25)) | white


def solid_mask(site: str, img: Image.Image) -> Image.Image:
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32)
    h, w = rgb.shape[:2]
    solid = np.zeros((h, w), dtype=bool)
    for x0, y0, x1, y1 in BOXES[site]:
        solid[y0:y1, x0:x1] |= ~water_like(rgb[y0:y1, x0:x1], site)
    m = Image.fromarray((solid * 255).astype(np.uint8), "L")
    k = CLOSE.get(site, 7)
    m = m.filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.MinFilter(k))  # 闭运算：描边、碎块连成一片
    # 补洞：从画面中间（开阔的水）灌水，灌不到的水（荷叶中间的花、石头缝）算石头
    fill = m.copy()
    ImageDraw.floodfill(fill, (w // 2, h // 2), 128)
    holes = np.asarray(fill) == 0
    solid = (np.asarray(m) > 0) | holes
    m = Image.fromarray((solid * 255).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(GROW * 2 + 1))
    return m


def main() -> None:
    check = sys.argv[sys.argv.index("--check") + 1] if "--check" in sys.argv else ""
    OUT.mkdir(parents=True, exist_ok=True)
    previews = []
    for site in BOXES:
        img = Image.open(SRC / f"water_{site}.png")
        solid = solid_mask(site, img)
        water = Image.eval(solid, lambda v: 255 - v)
        half = water.resize((img.width // 2, img.height // 2), Image.BOX).filter(ImageFilter.GaussianBlur(0.8))
        half.save(OUT / f"water_{site}_mask.png", optimize=True)
        share = 1.0 - float(np.asarray(solid).mean()) / 255.0
        print(f"{site}: 水占 {share:.1%}，存 {OUT / f'water_{site}_mask.png'}")
        if check:
            red = Image.new("RGB", img.size, (255, 0, 0))
            over = Image.composite(Image.blend(img.convert("RGB"), red, 0.55), img.convert("RGB"), solid)
            draw = ImageDraw.Draw(over)
            for box in BOXES[site]:
                draw.rectangle(box, outline=(255, 255, 0), width=3)
            previews.append(over.resize((img.width // 3, img.height // 3), Image.LANCZOS))
    if check and previews:
        pw, ph = previews[0].size
        sheet = Image.new("RGB", (pw * 2 + 6, (ph + 6) * ((len(previews) + 1) // 2)), (40, 40, 40))
        for k, p in enumerate(previews):
            sheet.paste(p, ((k % 2) * (pw + 6), (k // 2) * (ph + 6)))
        sheet.save(check)
        print("预览：" + check)


if __name__ == "__main__":
    main()
