"""镰刀物品图换代（2026-11-16 用户：镰刀太小、像弯刀）：新画的灰铁镰刀（品红底）→ 7 个品级图标 tool_05_<1..7>_icon.png。

做法：去品红底、裁到内容、按原图标尺寸（128×128）缩放居中；刀刃金属（低饱和的灰，不含橙棕木柄和深色描边）
按亮度排名对到旧图标同一品级刀刃的颜色分布（直方图匹配），所以各品级配色照旧；木柄、描边、金属箍按第 1 级不变。
另写 scythe_grip.json：握点（柄尾）和刃尖方向，tool_swing.json 用。

用法：uv run --offline --with pillow python tools/art/characters/scythe_tiers.py <新镰刀.png> <输出目录> [--old assets/items/tool] [--id 03]
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_outfit import unmagenta  # noqa: E402

SIZE = 128
TOOL_ID = "05"


def hsv(p):
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return h * 360, s, v


def is_metal(p):
    if p[3] < 160:
        return False
    hh, ss, vv = hsv(p)
    return ss < 0.16 and vv > 0.35


def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]


def main():
    args = sys.argv[1:]
    old_dir = Path("assets/items/tool")
    if "--old" in args:
        i = args.index("--old")
        old_dir = Path(args[i + 1])
        del args[i:i + 2]
    global TOOL_ID
    if "--id" in args:  # 别的工具（2026-11-16 斧头换图用 03）
        i = args.index("--id")
        TOOL_ID = args[i + 1]
        del args[i:i + 2]
    src, out = Path(args[0]), Path(args[1])
    out.mkdir(parents=True, exist_ok=True)
    im = unmagenta(Image.open(src).convert("RGB"))
    im = im.crop(im.getbbox())
    side = max(im.size)
    pad = round(side * 0.06)
    sq = Image.new("RGBA", (side + 2 * pad, side + 2 * pad))
    sq.alpha_composite(im, ((side - im.width) // 2 + pad, (side - im.height) // 2 + pad))
    base = sq.resize((SIZE, SIZE), Image.LANCZOS)
    px = list(base.getdata())
    # 只换刀刃：木柄顶端（最上面的橙棕像素）往左的金属；金属箍、木柄上的高光不动
    wood = [i for i, p in enumerate(px) if p[3] > 160 and 15 <= hsv(p)[0] <= 45 and hsv(p)[1] > 0.45]
    top_x = (min(wood, key=lambda i: i // SIZE) % SIZE) if wood else SIZE
    metal_idx = [i for i, p in enumerate(px) if is_metal(p) and i % SIZE < top_x - 3]
    order = sorted(metal_idx, key=lambda i: lum(px[i]))
    rank = {i: k / max(1, len(order) - 1) for k, i in enumerate(order)}
    for tier in range(1, 8):
        old = Image.open(old_dir / f"tool_{TOOL_ID}_{tier}_icon.png").convert("RGBA")
        # 旧图标刀刃：不是橙棕木柄、不是深色描边的不透明像素
        ramp = []
        # 旧图标的刀刃在左上（柄从右下伸上来、刃在柄头往左）：只取这一块里不太暗的像素
        for y in range(old.height):
            for x in range(old.width):
                p = old.getpixel((x, y))
                if p[3] < 160 or x > old.width * 0.7 or y > old.height * 0.6:
                    continue
                if hsv(p)[2] < 0.3:
                    continue
                hh, ss, _ = hsv(p)
                if tier not in (2, 5) and 10 <= hh <= 50 and ss > 0.35:  # 铆钉、木柄的橙色（铜、金两级刀刃本身是这个色）
                    continue
                ramp.append(p[:3])
        ramp.sort(key=lum)
        # 色阶平滑（相邻 6% 取平均），不然铜、金两级会混进木柄橙色、刃上出杂点
        w = max(1, len(ramp) // 16)
        ramp = [tuple(round(sum(c[k] for c in ramp[max(0, j - w):j + w + 1]) / len(ramp[max(0, j - w):j + w + 1])) for k in range(3)) for j in range(len(ramp))]
        out_px = list(px)
        if tier > 1 and ramp:
            for i in metal_idx:
                c = ramp[min(len(ramp) - 1, int(rank[i] * (len(ramp) - 1)))]
                out_px[i] = c + (px[i][3],)
        t = Image.new("RGBA", base.size)
        t.putdata(out_px)
        t.save(out / f"tool_{TOOL_ID}_{tier}_icon.png")
    # 握点：最靠右下的不透明点（柄尾）；刃尖方向：金属像素重心相对握点的角度
    a = base.getchannel("A")
    pts = [(x, y) for y in range(SIZE) for x in range(SIZE) if a.getpixel((x, y)) > 128]
    grip = max(pts, key=lambda q: q[0] + q[1])
    mx = sum(i % SIZE for i in metal_idx) / max(1, len(metal_idx))
    my = sum(i // SIZE for i in metal_idx) / max(1, len(metal_idx))
    import math
    ang = math.degrees(math.atan2(my - grip[1], mx - grip[0]))
    far = max(pts, key=lambda q: (q[0] - grip[0]) ** 2 + (q[1] - grip[1]) ** 2)
    length = math.dist(far, grip)
    (out / "scythe_grip.json").write_text(json.dumps({"grip": [grip[0] - 4, grip[1] - 4], "head_angle": round(ang, 1), "length": round(length, 1)}, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({"grip": grip, "head_angle": round(ang, 1), "length": round(length, 1), "metal_px": len(metal_idx)}))


if __name__ == "__main__":
    main()
