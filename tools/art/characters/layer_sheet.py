"""出主角分层样张：每个朝向一帧，按 身体｜下装｜上衣｜鞋｜头发(+额头皮肤)｜脸部配饰｜叠好 排一行，旧新两套上下对照。

用法：uv run --offline --with pillow python tools/art/characters/layer_sheet.py <角色目录> <新层目录> <表名> <输出.png> [帧号]
新层目录里是 fit_outfit.py 的输出（<表名>_hair/_hairskin/_top/_bottom.png 和 fit.json 的 tints）。
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

BG = (236, 232, 220, 255)
OLD_TINTS = {"top": (0xee, 0xe5, 0xcf), "bottom": (0x3e, 0x4f, 0x78), "shoes": (0x6a, 0x4a, 0x2f)}


def tint(im, c):
    return ImageChops.multiply(im, Image.new("RGBA", im.size, tuple(c) + (255,)))


def main():
    hero, new_dir, sheet, dst = sys.argv[1:5]
    frame = int(sys.argv[5]) if len(sys.argv) > 5 else 0
    hero, new_dir = Path(hero), Path(new_dir)
    cw, ch = 96, 128
    cfg = json.loads((new_dir / "fit.json").read_text(encoding="utf-8"))
    new_t = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in cfg["tints"].items()}
    load = lambda p: Image.open(p).convert("RGBA") if p.exists() else None
    body = load(hero / f"{sheet}_body.png")
    shoes = tint(load(hero / f"{sheet}_shoes.png"), OLD_TINTS["shoes"])
    old = {"face": Image.new("RGBA", body.size), "hair": load(hero / f"{sheet}_hair.png"), "bottom": tint(load(hero / f"{sheet}_bottom.png"), OLD_TINTS["bottom"]), "top": tint(load(hero / f"{sheet}_top.png"), OLD_TINTS["top"])}
    hs = load(new_dir / f"{sheet}_hairskin.png")
    nh = load(new_dir / f"{sheet}_hair.png")
    fc = load(new_dir / f"{sheet}_face.png")
    new = {"face": fc if fc else Image.new("RGBA", nh.size), "hair": Image.alpha_composite(hs, nh), "bottom": tint(load(new_dir / f"{sheet}_bottom.png"), new_t["bottom"]), "top": tint(load(new_dir / f"{sheet}_top.png"), new_t["top"])}
    cols = 7
    S = 3
    out = Image.new("RGBA", (cols * cw * S, 8 * ch * S), BG)
    for si, layers in enumerate((old, new)):
        for row in range(4):
            box = (frame * cw, row * ch, frame * cw + cw, row * ch + ch)
            parts = [body, layers["bottom"], layers["top"], shoes, layers["hair"], layers["face"]]
            crops = [p.crop(box) for p in parts]
            full = Image.new("RGBA", (cw, ch))
            for c in crops:
                full.alpha_composite(c)
            for ci, c in enumerate(crops + [full]):
                cell = Image.new("RGBA", (cw, ch), BG if ci == 6 else (250, 248, 242, 255))
                cell.alpha_composite(c)
                out.paste(cell.resize((cw * S, ch * S), Image.NEAREST), (ci * cw * S, (si * 4 + row) * ch * S))
    out.convert("RGB").save(dst)


if __name__ == "__main__":
    main()
