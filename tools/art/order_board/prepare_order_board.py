"""委托告示板新图处理（2026-11-16，商店街广场的大告示板）。
原图：art_work/order_board_20261116/raw/ 里 Codex 出的两张（左右并排的“平常 / 有新委托”两块板、便签小图标）。
做法：纯品红底按品红含量估透明度去底 → 两块板用同一个框裁（叠成两个状态不跳）→ 高缩到 248 源像素（62 世界单位，约 3.9 格）；
图标缩到高 48。输出到 assets/map_village_c/spring/。
用法：uv run --offline --no-project --with pillow python -X utf8 tools/art/order_board/prepare_order_board.py <板子原图> <图标原图>
"""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets" / "map_village_c" / "spring"
BOARD_H = 248  # 2026-11-16 主管看远景嫌小，放大一号：宽约 3.4 格（柱距约 3 格）、高约 3.9 格
ICON_H = 48


def clear_magenta(im):
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            k = max(0.0, min(1.0, (min(r, b) - g) / 255.0))  # 品红含量
            if k > 0.85:  # 原图边角有几颗偏暗的品红（约 0.89）
                px[x, y] = (0, 0, 0, 0)
                continue
            if k > 0.04:
                al = 1.0 - k
                fr = int(max(0, min(255, (r - 255 * k) / al)))
                fb = int(max(0, min(255, (b - 255 * k) / al)))
                px[x, y] = (fr, g if al >= 1 else int(min(255, g / al)), fb, int(255 * al))
    return im


def bbox(im):
    return im.getchannel("A").point(lambda v: 255 if v > 64 else 0).getbbox()


def fit(im, h):
    w = max(1, round(im.width * h / im.height))
    w += w % 2
    out = im.resize((round(im.width * h / im.height), h), Image.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(out, ((w - out.width) // 2, 0))
    return canvas


def main(board_path, icon_path):
    src = clear_magenta(Image.open(board_path))
    half = src.width // 2
    left, right = src.crop((0, 0, half, src.height)), src.crop((half, 0, src.width, src.height))
    bl, br = bbox(left), bbox(right)
    box = (min(bl[0], br[0]), min(bl[1], br[1]), max(bl[2], br[2]), max(bl[3], br[3]))
    print("平常", bl, "有新委托", br, "合用框", box)
    for im, name in [(left, "notice_board_big_h248.png"), (right, "notice_board_big_new_h248.png")]:
        o = fit(im.crop(box), BOARD_H)
        o.save(OUT / name)
        print(name, o.size)
    icon = clear_magenta(Image.open(icon_path))
    o = fit(icon.crop(bbox(icon)), ICON_H)
    o.save(OUT / "notice_board_note_icon_h48.png")
    print("notice_board_note_icon_h48.png", o.size)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
