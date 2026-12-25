# -*- coding: utf-8 -*-
"""开局旧农场小屋切图（2026-11-13，美术会话；原图 art_work/farmhouse_old_20261113/raw/fo_house_old.png，2 行 × 2 列：春、夏 / 秋、冬）。
每格去品红底后，按整洁版同一季 assets/map_world/<季节>/house_主角的家.png 的不透明外框对齐：宽高都不超过它、底边（石基）和左右中线对齐，
存成同样大小的 assets/map_world/<季节>/house_主角的家_旧.png（门、碰撞不变）。游戏里由 ui/clear_farm/farm.gd 的 _sync_farmhouse 换图。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/slice_farmhouse_1113.py
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_audit_art as A  # noqa: E402

ROOT = Path(A.ROOT)
im = A.keyed(ROOT / "art_work/farmhouse_old_20261113/raw/fo_house_old.png")
w, h = im.width // 2, im.height // 2
for i, s in enumerate(("spring", "summer", "autumn", "winter")):
    cell = im.crop(((i % 2) * w, (i // 2) * h, (i % 2 + 1) * w, (i // 2 + 1) * h))
    piece = cell.crop(cell.getchannel("A").getbbox())
    clean = Image.open(ROOT / ("assets/map_world/%s/house_主角的家.png" % s)).convert("RGBA")
    x0, y0, x1, y1 = clean.getchannel("A").getbbox()
    # 宽和高都不超过整洁版外框（取较小的比例），左右居中、底边对齐，屋脊不会被画布切掉
    q = A.scale(piece, min((x1 - x0) / piece.width, y1 / piece.height))
    out = Image.new("RGBA", clean.size, (0, 0, 0, 0))
    out.alpha_composite(q, ((x0 + x1 - q.width) // 2, y1 - q.height))
    A.save(out, "assets/map_world/%s/house_主角的家_旧.png" % s)
    print(s, "整洁版外框", (x1 - x0, y1 - y0), "旧版", q.size)
