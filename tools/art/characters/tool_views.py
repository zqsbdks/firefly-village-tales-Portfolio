"""工具角度图切图（2026-11-16 用户：工具挥到不同角度要有透视变化）：ChatGPT 出的 4 行 3 列品红底图
（行：镰刀、锄头、斧头、镐子；列：侧面、正面、朝镜头砸下）→ 每格一张透明图 + 握柄点。

侧面、正面：木柄竖直、柄尾在下，握点取柄尾往上一点的柄中线，工具头朝上（tip_angle -90）；
朝镜头：柄尾在上，握点取柄尾往下一点，工具头朝下（tip_angle 90）。
scale 是相对 tool_swing.json 里这把工具 scale 的倍数：让侧面图的全长等于 length 源像素（和原来图标一样长）。
用法：uv run --offline --with pillow python tools/art/characters/tool_views.py <角度图> <输出目录> [length=120]
输出 <工具>_<side|front|toward>.png 和 views.json。
"""
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_outfit import unmagenta  # noqa: E402

TOOLS = ["scythe", "hoe", "axe", "pickaxe"]
VIEWS = ["side", "front", "toward"]
SHRINK = 2  # 存图缩小倍数（原格子三百多像素）


def handle_center(im, y):
    a = im.getchannel("A")
    xs = [x for x in range(im.width) if a.getpixel((x, y)) > 128]
    return sum(xs) / len(xs) if xs else im.width / 2


def main():
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    length = float(sys.argv[3]) if len(sys.argv) > 3 else 120.0
    out.mkdir(parents=True, exist_ok=True)
    raw = unmagenta(Image.open(src).convert("RGB"))
    cw, ch = raw.width // 3, raw.height // 4
    res = {}
    for r, tool in enumerate(TOOLS):
        res[tool] = {}
        side_len = None
        for c, view in enumerate(VIEWS):
            cell = raw.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            bb = cell.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
            cell = cell.crop((bb[0] - 2, bb[1] - 2, bb[2] + 2, bb[3] + 2))
            cell = cell.resize((cell.width // SHRINK, cell.height // SHRINK), Image.LANCZOS)
            h = cell.height
            if view == "toward":
                gy = 2 + round(h * 0.06)
                tip = 90
            else:
                gy = h - 3 - round(h * 0.14)
                tip = -90
            gx = handle_center(cell, gy)
            if view == "side":
                side_len = h
            name = f"{tool}_{view}.png"
            cell.save(out / name)
            res[tool][view] = {"file": name, "grip": [round(gx, 1), gy], "tip_angle": tip, "height": h}
        for view in VIEWS:
            res[tool][view]["scale"] = round(length / side_len, 3)
    (out / "views.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({t: {v: (res[t][v]["grip"], res[t][v]["height"]) for v in VIEWS} for t in TOOLS}, ensure_ascii=False))


if __name__ == "__main__":
    main()
