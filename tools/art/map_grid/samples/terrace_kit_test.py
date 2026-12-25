# 台地套件试拼（2026-11-22 方法分析第五节“一张母版切完”）：在棋盘底和游戏草地底上拼几种刁钻组合，1 源像素对 1 屏像素。
# 行 1：西头接西南角的长直段（西南角＋loopW 排 20 格＋石阶）；行 2：东头接东南角的长直段（石阶＋loopE 排 14 格＋东南角）；
# 行 3：石阶紧挨两个转角（西南角＋石阶＋东南角）和只有 4 格的窄台（西南角＋loopW 两格＋石阶）；
# 每个转角往上叠 3 格侧边，看竖向循环。输出 <目录>/试拼_棋盘底.png、试拼_草地底.png。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/samples/terrace_kit_test.py <输出目录>
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
A = ROOT / "assets/map_shop_street/spring"
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
atlas = Image.open(A / "terrace_kit.png").convert("RGBA")
_kit = json.loads((A / "terrace_kit.json").read_text(encoding="utf-8"))
slots, LOOPS = _kit["slots"], _kit["loop"]
T = 64


def piece(n):
    x, y, w, h = slots[n]
    return atlas.crop((x * T, y * T, (x + w) * T, (y + h) * T))


def run(kind, n):
    """直墙 n 格：loopW 从左往右排、loopE 从右往左排（最后一列在右头）。"""
    x0, y0, w, h = slots[kind]
    L = LOOPS[kind]
    cols = [(k % L) for k in range(n)] if kind == "loopW" else [L - 1 - ((n - 1 - k) % L) for k in range(n)]
    out = Image.new("RGBA", (n * T, 3 * T))
    for i, c in enumerate(cols):
        out.alpha_composite(atlas.crop(((x0 + c) * T, y0 * T, (x0 + c + 1) * T, (y0 + 3) * T)), (i * T, 0))
    return out


ROWS = [[("sw2",), ("loopW", 20), ("stair5",)],
        [("stair5",), ("loopE", 14), ("se2",)],
        [("sw2",), ("stair5",), ("se2",), ("|",), ("sw2",), ("loopW", 2), ("stair5",)]]
SIDE = 3


def render(bg):
    rows = []
    for row in ROWS:
        parts = []
        for it in row:
            if it[0] == "|":
                parts.append(None)
            elif len(it) == 2:
                parts.append((it[0], run(it[0], it[1])))
            else:
                parts.append((it[0], piece(it[0])))
        w = sum(p[1].width if p else 2 * T for p in parts)
        canvas = Image.new("RGBA", (w + 2 * T, (SIDE + 3) * T + T), (0, 0, 0, 0))
        x = T
        for p in parts:
            if p is None:
                x += 2 * T
                continue
            n, img = p
            canvas.alpha_composite(img, (x, SIDE * T))
            if n in ("sw2", "se2"):
                col = x if n == "sw2" else x + T
                side = piece("w1" if n == "sw2" else "e1")
                for k in range(SIDE):
                    canvas.alpha_composite(side, (col, (SIDE - 1 - k) * T))
            x += img.width
        rows.append(canvas)
    W = max(r.width for r in rows)
    H = sum(r.height for r in rows)
    out = bg(W, H)
    y = 0
    for r in rows:
        out.alpha_composite(r, (0, y))
        y += r.height
    return out


def checker(W, H):
    a = np.zeros((H, W, 4), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    c = ((xx // 32 + yy // 32) % 2).astype(bool)
    a[..., :3] = np.where(c[..., None], 205, 160)
    a[..., 3] = 255
    return Image.fromarray(a)


def grass(W, H):
    g = Image.open(ROOT / "assets/map_village_c/spring/ground_lawn.png").convert("RGBA")
    out = Image.new("RGBA", (W, H))
    for y in range(0, H, g.height):
        for x in range(0, W, g.width):
            out.alpha_composite(g, (x, y))
    return out


OUT.mkdir(parents=True, exist_ok=True)
render(checker).save(OUT / "试拼_棋盘底.png")
render(grass).save(OUT / "试拼_草地底.png")
print("试拼图好了")
