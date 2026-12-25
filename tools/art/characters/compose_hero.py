"""把主角分层图按颜色叠成整张（检查、出图参考用）。

用法：uv run --offline --with pillow python tools/art/characters/compose_hero.py <角色目录> <表名> <输出.png> [放大倍数] [层=颜色 ...]
层默认 body、hair、bottom、top、shoes（缺的层跳过），颜色同 ui/clear_farm/prop.gd 的 HERO_TINTS；
目录里有 parts.json 时用它的 layers、tints。
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

LAYERS = ["body", "hair", "bottom", "top", "shoes"]
TINTS = {"body": "ffffff", "hair": "ffffff", "top": "eee5cf", "bottom": "3e4f78", "shoes": "6a4a2f"}


def tint(img, hexcol):
    c = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    return ImageChops.multiply(img, Image.new("RGBA", img.size, c))


def compose(d, sheet, tints=None, layers=None):
    d = Path(d)
    t = dict(TINTS)
    if (d / "parts.json").exists():
        cfg = json.loads((d / "parts.json").read_text(encoding="utf-8"))
        t.update(cfg.get("tints", {}))
        layers = layers or cfg.get("layers")
    t.update(tints or {})
    out = None
    for layer in layers or LAYERS:
        f = d / f"{sheet}_{layer}.png"
        if not f.exists():
            continue
        im = tint(Image.open(f).convert("RGBA"), t.get(layer, "ffffff"))
        out = im if out is None else Image.alpha_composite(out, im)
    return out


if __name__ == "__main__":
    d, sheet, dst = sys.argv[1:4]
    scale = int(sys.argv[4]) if len(sys.argv) > 4 else 1
    extra = dict(a.split("=") for a in sys.argv[5:])
    im = compose(d, sheet, extra)
    if scale > 1:
        im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    im.save(dst)
