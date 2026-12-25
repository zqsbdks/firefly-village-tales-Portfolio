# 村民卧室门（2026-11-16）：ChatGPT 网页版出的三帧原图（art_work/bedroom_doors_20261116/raw/<种类>_<朝向>_vN.png，纯品红底、三帧一排）
# → assets/map_interior/doors/<种类>_<朝向>_<帧>.png（帧 0 关、1 开一半、2 全开）。
# 做法：品红去底（按到品红的距离给透明度，去掉品红溢色）→ 按列找三块不透明区域（三帧彼此分开）→ 三帧取同一个高度
# （三帧门框一样大，取最高那帧的上沿到最低的下沿）→ 正面门按门框外沿宽缩到 64 源像素（一格），侧面门按高度缩到 SIDE_H。
# 用法：uv run --offline --with pillow python tools/art/prepare_bedroom_doors.py shoji_front_v1 [更多…]
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "art_work" / "bedroom_doors_20261116" / "raw"
OUT = ROOT / "assets" / "map_interior" / "doors"
FRONT_W = 64
SIDE_H = 120


def key_out(im):
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            # 品红 (255,0,255)：g 低、r 和 b 高
            m = min(r, b) - g
            if m > 150:
                px[x, y] = (0, 0, 0, 0)
            elif m > 60:
                a = int(255 * (150 - m) / 90)
                # 去溢色：把多出来的品红减掉
                k = (m - 60) / 90.0
                px[x, y] = (int(r - (r - g) * k), g, int(b - (b - g) * k), a)
    return im


def columns(im, rows=False):
    a = im.getchannel("A")
    if rows: a = a.transpose(Image.Transpose.TRANSPOSE)
    w, h = a.size
    data = a.load()
    filled = [any(data[x, y] > 40 for y in range(0, h, 2)) for x in range(w)]
    runs, start = [], None
    for x, f in enumerate(filled + [False]):
        if f and start is None: start = x
        if not f and start is not None:
            if x - start > 20: runs.append((start, x))
            start = None
    return runs


# 侧面门三种画在一张图里（三排：障子、隔扇、木板门，每排三帧）
SIDE_ROWS = ["shoji_side", "fusuma_side", "plank_side"]


def main(names):
    OUT.mkdir(parents=True, exist_ok=True)
    for name in names:
        if "=" in name:   # 别的批次的原图：<项目内路径.png>=<种类_朝向>（2026-11-19 室内门补图）
            src, style = name.split("=", 1)
            cut(key_out(Image.open(ROOT / src)), style)
            continue
        im = key_out(Image.open(RAW / f"{name}.png"))
        if name.startswith("sides_"):
            bands = columns(im, rows=True)
            assert len(bands) == 3, (name, bands)
            for style, (y0, y1) in zip(SIDE_ROWS, bands):
                cut(im.crop((0, y0, im.width, y1)), style)
            continue
        cut(im, name.rsplit("_v", 1)[0])


def cut(im, style):
    if True:
        runs = columns(im)
        assert len(runs) == 3, (style, runs)
        boxes = []
        for x0, x1 in runs:
            bb = im.crop((x0, 0, x1, im.height)).getbbox()
            boxes.append((x0, bb[1], x1, bb[3]))
        top = min(b[1] for b in boxes)
        bottom = max(b[3] for b in boxes)
        # 以第一帧（关着）的门框中线对齐：转开的门板可能伸出门框（侧面木板门），画布两边对称放宽
        off = (boxes[0][2] - boxes[0][0]) / 2.0
        half = max(max(off, (x1 - x0) - off) for x0, _, x1, _ in boxes)
        width = int(round(half * 2))
        for i, (x0, _, x1, _) in enumerate(boxes):
            cx = x0 + off
            frame = im.crop((int(round(cx - half)), top, int(round(cx - half)) + width, bottom))
            if style.endswith("_front"):
                size = (FRONT_W, round(FRONT_W * frame.height / frame.width))   # 正面门三帧同宽，门框外沿就是一格
            else:
                size = (max(8, round(SIDE_H * frame.width / frame.height)), SIDE_H)
            frame = frame.resize(size, Image.LANCZOS)
            frame.save(OUT / f"{style}_{i}.png")
            print(style, i, size)


if __name__ == "__main__":
    main(sys.argv[1:])
