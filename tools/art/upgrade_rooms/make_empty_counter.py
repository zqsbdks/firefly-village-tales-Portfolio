"""厨房空台面（2026-11-11，家园会话；主管定：没买烤箱、甜品台时那块画空台面）。

不出新图：从二级灶台 assets/map_interior/upgrade/home_stove_2.png 改出来——
去掉挂勺子的背板，木背板用左边干净的一段接满，台面上的锅、炉头、砧板换成原图颜色的白瓷砖，下面的柜子原样保留。
  home_counter_3.png：3 格宽（184 像素，烤箱的位置）
  home_counter_2.png：2 格宽（去掉中间的抽屉段，120 像素，甜品台的位置）
uv run --offline --with pillow python -X utf8 tools/art/upgrade_rooms/make_empty_counter.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "assets/map_interior/upgrade/home_stove_2.png"
OUT = ROOT / "assets/map_interior/upgrade"

PANEL_END = 24      # 0～23 行：挂勺子的背板
SPLASH_END = 46     # 24～45 行：木背板
TOP_END = 72        # 46～71 行：台面（放锅的地方）；72 行起是台面前沿和柜子，原样保留
TILE = (251, 243, 229, 255)
GROUT = (226, 211, 197, 255)
SHADOW = (205, 186, 168, 255)


def empty_counter() -> Image.Image:
    src = Image.open(SRC).convert("RGBA")
    w, h = src.size
    out = src.copy()
    px, sp = out.load(), src.load()
    for y in range(PANEL_END):
        for x in range(w):
            px[x, y] = (0, 0, 0, 0)
    # 木背板：两头的圆角留着，中间用 x 138～171 那段（砧板上方，没被锅挡住的木纹）一段段接上
    for y in range(PANEL_END, SPLASH_END):
        for x in range(12, w - 12):
            if sp[x, y][3] > 0:
                px[x, y] = sp[138 + (x - 12) % 34, y]
    # 台面：每行左右最外两个不透明像素是描边，留着；中间铺白瓷砖（9×9 一块），靠背板的三行压暗当影子
    for y in range(SPLASH_END, TOP_END):
        xs = [x for x in range(w) if sp[x, y][3] > 200]
        if not xs:
            continue
        left, right = xs[0] + 2, xs[-1] - 2
        for x in range(left, right + 1):
            if y < SPLASH_END + 3:
                px[x, y] = SHADOW
            elif (x - left) % 9 == 0 or (y - SPLASH_END) % 9 == 0:
                px[x, y] = GROUT
            else:
                px[x, y] = TILE
    # 砧板压到台面前沿的那几行：照左边干净的前沿补上
    for y in range(TOP_END, TOP_END + 4):
        for x in range(130, w - 6):
            if sp[x, y][3] > 200 and sp[x - 100, y][3] > 200:
                px[x, y] = sp[x - 100, y]
    return out


def narrow(img: Image.Image, cut_from: int, cut_to: int) -> Image.Image:
    w, h = img.size
    out = Image.new("RGBA", (w - (cut_to - cut_from), h), (0, 0, 0, 0))
    out.paste(img.crop((0, 0, cut_from, h)), (0, 0))
    out.paste(img.crop((cut_to, 0, w, h)), (cut_from, 0))
    return out


def main() -> None:
    three = empty_counter()
    three.save(OUT / "home_counter_3.png")
    two = narrow(three, 60, 124)
    two.save(OUT / "home_counter_2.png")
    print("COUNTER", three.size, two.size)


if __name__ == "__main__":
    main()
