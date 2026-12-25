"""主角动作表的“打包／拆回”（2026-11-16 主角部件分层）：ChatGPT 只出 1536×1024、1024×1024 两种比例，
所以把一张表（或其中几格）重排成 3:2 或 1:1 的格子阵，出图、对位拆层后再放回原排法。

pack   <角色目录> <表名> <输出目录> <列数> [--cells 列,行 列,行 ...] [--ratio 3:2|1:1]
       在输出目录写同名各层（body、hair、top、bottom、shoes、metal、rod…，有哪层写哪层）、cells.json、
       reference.png（默认颜色叠好、浅色底、放大到出图尺寸）。
unpack <对位输出目录> <cells.json> <目标目录> <表名>
       把 fit_outfit.py 的输出（hair、hairskin、top、bottom、face）按 cells.json 放回原表大小，写到目标目录。
"""
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compose_hero import compose  # noqa: E402

CELLS = {"walk": (96, 128), "run": (96, 128), "carry": (96, 128), "pose": (96, 128), "walk_towel": (96, 128), "chair": (96, 128)}
NEW_LAYERS = ["hair", "hairskin", "top", "bottom", "face"]


def cell_of(sheet):
    return CELLS.get(sheet, (224, 224))


def pack(hero, sheet, out, cols, cells=None, ratio="3:2"):
    hero, out = Path(hero), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    cw, ch = cell_of(sheet)
    body = Image.open(hero / f"{sheet}_body.png")
    if not cells:
        cells = [(c, r) for r in range(body.height // ch) for c in range(body.width // cw)]
    rows = (len(cells) + cols - 1) // cols
    W, H = cols * cw, rows * ch
    rw, rh = (3, 2) if ratio == "3:2" else (1, 1)
    # 补成要的比例（右边、下边补空）
    if W * rh < H * rw:
        W = (H * rw + rh - 1) // rh
    else:
        H = (W * rh + rw - 1) // rw
    mapping = []
    for f in sorted(hero.glob(f"{sheet}_*.png")):
        layer = f.stem[len(sheet) + 1:]
        if "_" in layer and layer not in ("hairskin",):
            continue  # 别的表（walk_towel_* 对 walk）
        src = Image.open(f).convert("RGBA")
        dst = Image.new("RGBA", (W, H))
        for i, (c, r) in enumerate(cells):
            dst.paste(src.crop((c * cw, r * ch, c * cw + cw, r * ch + ch)), ((i % cols) * cw, (i // cols) * ch))
        dst.save(out / f"{sheet}_{layer}.png")
    for i, (c, r) in enumerate(cells):
        mapping.append({"src": [c, r], "dst": [i % cols, i // cols]})
    full = compose(hero, sheet)
    ref = Image.new("RGBA", (W, H), (250, 246, 236, 255))
    for m in mapping:
        c, r = m["src"]
        x, y = m["dst"]
        ref.alpha_composite(full.crop((c * cw, r * ch, c * cw + cw, r * ch + ch)), (x * cw, y * ch))
    size = (1536, 1024) if ratio == "3:2" else (1024, 1024)
    ref.resize(size, Image.LANCZOS).convert("RGB").save(out / "reference.png")
    (out / "cells.json").write_text(json.dumps({"sheet": sheet, "cell": [cw, ch], "size": list(body.size), "packed": [W, H], "cells": mapping}, ensure_ascii=False), encoding="utf-8")
    print(out / "reference.png", W, H, len(cells))


def unpack(fit_dir, cells_json, dst, sheet):
    fit_dir, dst = Path(fit_dir), Path(dst)
    dst.mkdir(parents=True, exist_ok=True)
    cfg = json.loads(Path(cells_json).read_text(encoding="utf-8"))
    cw, ch = cfg["cell"]
    for layer in NEW_LAYERS:
        f = fit_dir / f"{sheet}_{layer}.png"
        if not f.exists():
            continue
        src = Image.open(f).convert("RGBA")
        target = dst / f"{sheet}_{layer}.png"
        out = Image.open(target).convert("RGBA") if target.exists() else Image.new("RGBA", tuple(cfg["size"]))
        for m in cfg["cells"]:
            c, r = m["src"]
            x, y = m["dst"]
            out.paste(src.crop((x * cw, y * ch, x * cw + cw, y * ch + ch)), (c * cw, r * ch))
        if out.getbbox() is None and layer in ("face", "hairskin"):
            continue
        out.save(target)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "pack":
        args = sys.argv[2:]
        cells = None
        ratio = "3:2"
        if "--ratio" in args:
            i = args.index("--ratio")
            ratio = args[i + 1]
            del args[i:i + 2]
        if "--cells" in args:
            i = args.index("--cells")
            cells = [tuple(int(v) for v in a.split(",")) for a in args[i + 1:]]
            args = args[:i]
        pack(args[0], args[1], args[2], int(args[3]), cells, ratio)
    else:
        unpack(*sys.argv[2:6])
