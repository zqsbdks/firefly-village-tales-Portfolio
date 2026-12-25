"""墙裙版墙纸（2026-11-22 朝仓家室内加密样板）：上半截用原墙纸，下半截换成美术画的墙裙板条 wainscot_panel（64×85，三张随便排无接缝）。
输出 assets/map_format/interior/<墙纸>_ws.png（带 _v2、_v3 三列变化），房间的 wall 写 "<墙纸>_ws" 即可。
用法：uv run --offline --with pillow python tools/art/map_grid/make_wainscot_walls.py wall_shoji_pattern wall_gingham ...
"""
import sys
from pathlib import Path

from PIL import Image

ART = Path(__file__).resolve().parents[3] / "assets" / "map_format" / "interior"
PANEL = "wainscot_panel"
TOP = 107          # 墙裙从第 107 行（源像素）开始，往下到墙脚（板条高 85）


def strip(name: str, suffix: str) -> Path:
    p = ART / f"{name}{suffix}.png"
    return p if p.exists() else ART / f"{name}.png"


def main(names: list[str]) -> None:
    for name in names:
        for suffix in ("", "_v2", "_v3"):
            wall = Image.open(strip(name, suffix)).convert("RGBA")
            panel = Image.open(strip(PANEL, suffix)).convert("RGBA")
            wall.paste(panel, (0, TOP), panel)
            out = ART / f"{name}_ws{suffix}.png"
            wall.save(out)
            print(out.name)


if __name__ == "__main__":
    main(sys.argv[1:])
