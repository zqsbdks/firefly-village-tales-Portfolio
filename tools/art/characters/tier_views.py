"""工具七级换色（2026-11-16 主管：升级后挥动时的样子要和背包七级图标一致）。

色阶：第 t 级图标里和第 1 级不一样的像素（就是换过色的金属），按亮度排好、平滑。
换色：图里的金属像素（低饱和、不太暗），按亮度排名对到这一级的色阶；木柄、描边、铜铆钉、红漆不动。
用法：uv run --offline --with pillow python tools/art/characters/tier_views.py <项目根> <输出根> [--icons 03,05]
  输出根/assets/items/tool/views/<角度图>_t<级>.png（2～7 级）；--icons 的工具连图标也按第 1 级重换（刃和箍一起换）。
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

TOOLS = {"hoe": "01", "pickaxe": "02", "axe": "03", "scythe": "05"}


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]


def is_metal(p):
    if p[3] < 160:
        return False
    h, s, v = hsv(p)
    return s < 0.2 and v > 0.3


def ramp_of(root, tid, tier):
    a = Image.open(root / f"assets/items/tool/tool_{tid}_1_icon.png").convert("RGBA")
    b = Image.open(root / f"assets/items/tool/tool_{tid}_{tier}_icon.png").convert("RGBA")
    out = []
    for p, q in zip(a.getdata(), b.getdata()):
        if is_metal(p) and q[3] > 160 and sum(abs(p[k] - q[k]) for k in range(3)) > 40:
            out.append(q[:3])
    out.sort(key=lum)
    w = max(1, len(out) // 16)
    return [tuple(round(sum(c[k] for c in out[max(0, j - w):j + w + 1]) / len(out[max(0, j - w):j + w + 1])) for k in range(3)) for j in range(len(out))]


def recolor(im, ramp):
    px = list(im.getdata())
    idx = [i for i, p in enumerate(px) if is_metal(p)]
    order = sorted(idx, key=lambda i: lum(px[i]))
    for k, i in enumerate(order):
        c = ramp[min(len(ramp) - 1, int(k / max(1, len(order) - 1) * (len(ramp) - 1)))]
        px[i] = c + (px[i][3],)
    o = Image.new("RGBA", im.size)
    o.putdata(px)
    return o


def main():
    root, out = Path(sys.argv[1]), Path(sys.argv[2])
    icons = sys.argv[sys.argv.index("--icons") + 1].split(",") if "--icons" in sys.argv else []
    swing = json.loads((root / "assets/characters/protagonist/tool_swing.json").read_text(encoding="utf-8"))
    ramps = {tid: {t: ramp_of(root, tid, t) for t in range(2, 8)} for tid in TOOLS.values()}
    (out / "assets/items/tool/views").mkdir(parents=True, exist_ok=True)
    for tid in icons:
        base = Image.open(root / f"assets/items/tool/tool_{tid}_1_icon.png").convert("RGBA")
        for t in range(2, 8):
            recolor(base, ramps[tid][t]).save(out / f"assets/items/tool/tool_{tid}_{t}_icon.png")
    for tool, tid in TOOLS.items():
        sw = swing.get(tool, {})
        files = {str(v["sprite"]) for v in sw.get("views", {}).values()} | ({str(sw["sprite"])} if "views" not in sw and "sprite" in sw else set())
        for f in files:
            src = root / f.replace("res://", "")
            if "views/" not in f:
                continue  # 用物品图标当挥动图的（镰刀）直接取各级图标
            im = Image.open(src).convert("RGBA")
            for t in range(2, 8):
                recolor(im, ramps[tid][t]).save(out / f"assets/items/tool/views/{src.stem}_t{t}.png")
        print(tool, sorted(files))


if __name__ == "__main__":
    main()
