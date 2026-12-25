"""动作表按行拼合（2026-11-16 镰刀逐帧版）：新拆出来的表里只有部分方向，其余方向从旧表拿，或用另一行左右镜像。

用法：uv run --offline --with pillow python tools/art/characters/merge_rows.py <角色目录> <表名> <旧表目录> keep=0 mirror=2:3 [hit=4]
  keep=0      第 0 行（朝下）从旧表目录同名文件拿
  mirror=2:3  第 2 行（朝左）= 第 3 行（朝右）每格左右翻
顺手重算 anchors.json 里这张表的每帧头顶和每个方向的打中点（同 split_work.py）。
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageOps

CELL = 224
LAYERS = ("body", "hair", "top", "bottom", "shoes", "metal")


def main():
    hero, sheet, old_dir = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    opts = dict(a.split("=", 1) for a in sys.argv[4:])
    keep = [int(v) for v in opts.get("keep", "").split(",") if v]
    mirror = [tuple(int(x) for x in m.split(":")) for m in opts.get("mirror", "").split(",") if m]
    hit = int(opts.get("hit", 4))
    out = {}
    for k in LAYERS:
        path = hero / f"{sheet}_{k}.png"
        if not path.exists():
            continue
        im = Image.open(path).convert("RGBA")
        n = im.width // CELL
        old_path = old_dir / f"{sheet}_{k}.png"
        if keep and old_path.exists():
            old = Image.open(old_path).convert("RGBA")
            for r in keep:
                im.paste((0, 0, 0, 0), (0, r * CELL, im.width, (r + 1) * CELL))
                im.paste(old.crop((0, r * CELL, im.width, (r + 1) * CELL)), (0, r * CELL))
        for dst, src in mirror:
            im.paste((0, 0, 0, 0), (0, dst * CELL, im.width, (dst + 1) * CELL))
            for i in range(n):
                cell = im.crop((i * CELL, src * CELL, (i + 1) * CELL, (src + 1) * CELL))
                im.paste(ImageOps.mirror(cell), (i * CELL, dst * CELL))
        im.save(path)
        out[k] = im
    n = out["body"].width // CELL
    person = Image.alpha_composite(out["body"], out["hair"])
    heads, hits = [], []
    for r in range(4):
        for i in range(n):
            c = person.crop((i * CELL, r * CELL, (i + 1) * CELL, (r + 1) * CELL)).getchannel("A")
            bb = c.point(lambda v: 255 if v > 128 else 0).getbbox()
            xs = [x for x in range(CELL) if c.getpixel((x, bb[1] + 1)) > 128] if bb else []
            heads.append([float(sum(xs) / len(xs)) if xs else 112.0, float(bb[1]) if bb else 96.0])
        mc = out["metal"].crop((hit * CELL, r * CELL, (hit + 1) * CELL, (r + 1) * CELL)).getchannel("A")
        pts = [(x, y) for y in range(CELL) for x in range(CELL) if mc.getpixel((x, y)) > 128]
        hits.append([round(sum(x for x, _ in pts) / len(pts), 1), round(sum(y for _, y in pts) / len(pts), 1)] if pts else [112.0, 196.0])
    ap = hero / "anchors.json"
    anchors = json.loads(ap.read_text(encoding="utf-8")) if ap.exists() else {}
    anchors[sheet] = heads
    anchors[sheet + "_hit"] = hits
    ap.write_text(json.dumps(anchors, ensure_ascii=False, indent=1), encoding="utf-8")
    print("ok", n, "帧")


if __name__ == "__main__":
    main()
