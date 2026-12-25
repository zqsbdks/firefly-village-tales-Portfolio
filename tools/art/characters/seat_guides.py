"""主角坐卧出图底稿（2026-11-16 主角部件分层）：按“方向×座位类别”画纯绿占位凳、床垫，ChatGPT 把人画在上面，
去掉绿色后凳面就是坐点（cat_anchors.json 的 seat）。每格 128×128 源像素，列 0 朝下、1 朝上、2 朝左、3 朝右。

坐（sit_guide.png，6 行）：low 坐好、low 正在坐下、mid 坐好、mid 正在坐下、high 坐好、high 正在坐下。
躺（lie_guide.png，3 行）：lie 躺好、lie_edge 坐床沿、lie_in 正在钻进被子（三行床垫同一处）。
凳面离地：low 20、mid 33、high 48（家具源像素，和人同比例；分界见 runtime/seats.gd 的 CAT_LOW_MAX、CAT_MID_MAX）。
写 guides.json：每格的凳面中点、床头位置，切图和写对位用。

用法：uv run --offline --with pillow python tools/art/characters/seat_guides.py <输出目录>
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

CELL = 128
FLOOR = 124
GREEN = (0, 255, 0, 255)
BG = (250, 246, 236, 255)
SEAT_H = {"low": 20, "mid": 33, "high": 48}
FACES = ["down", "up", "left", "right"]


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    info = {"cell": [CELL, CELL], "sit": {}, "lie": {}}
    sit = Image.new("RGBA", (CELL * 4, CELL * 6), BG)
    d = ImageDraw.Draw(sit)
    for r, (cat, stage) in enumerate([(c, s) for c in ("low", "mid", "high") for s in ("", "_in")]):
        top = FLOOR - SEAT_H[cat]
        for c, face in enumerate(FACES):
            x0 = c * CELL
            y0 = r * CELL
            w = 40 if face in ("down", "up") else 34
            d.rectangle([x0 + 64 - w // 2, y0 + top, x0 + 64 + w // 2 - 1, y0 + FLOOR], fill=GREEN)
            info["sit"].setdefault(cat + stage, {})[face] = {"seat": [64, top], "feet": FLOOR}
    sit.save(out / "sit_guide.png")
    lie = Image.new("RGBA", (CELL * 4, CELL * 3), BG)
    d = ImageDraw.Draw(lie)
    for r, stage in enumerate(["", "_edge", "_in"]):
        for c, face in enumerate(FACES):
            x0, y0 = c * CELL, r * CELL
            # 过渡帧（坐床沿、钻被子）和躺好共用一份对位（prop.gd 的 _cat_geom），床垫画在同一处
            if face in ("down", "up"):  # 竖着的床：床垫 60×110
                d.rectangle([x0 + 34, y0 + 12, x0 + 93, y0 + 122], fill=GREEN)
                head = [64, 34] if face == "down" else [64, 100]
            else:  # 横着的床：床垫 112×56
                d.rectangle([x0 + 8, y0 + 50, x0 + 119, y0 + 105], fill=GREEN)
                head = [28, 70] if face == "right" else [100, 70]
            info["lie"].setdefault("lie" + stage, {})[face] = {"head": head}
    lie.save(out / "lie_guide.png")
    (out / "guides.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf-8")
    # 出图用的放大版（ChatGPT 只出 1024×1536、1536×1024）
    sit.resize((1024, 1536), Image.NEAREST).convert("RGB").save(out / "sit_guide_x2.png")
    pad = Image.new("RGBA", (576, 384), BG)
    pad.alpha_composite(lie, (0, 0))
    pad.resize((1536, 1024), Image.NEAREST).convert("RGB").save(out / "lie_guide_x.png")


if __name__ == "__main__":
    main()
