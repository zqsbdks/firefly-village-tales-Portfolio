"""把 fit_outfit.py 的拆层结果装进主角部件目录（2026-11-16 主角部件分层）。

assets/characters/<主角>/parts/<部位>_<编号>/<表名>_<层>.png：
  hair_<编号>   —— hair、hairskin
  top_<编号>    —— top
  bottom_<编号> —— bottom
  face_<编号>   —— face（眼镜等）
编号 01 是默认（直接用角色目录根下的图，不进 parts）。
某格新层完全没有像素、默认层有（泡汤头上的毛巾、裹浴巾）：那格沿用默认层，换装不会把它弄丢。

用法：uv run --offline --with pillow python tools/art/characters/install_parts.py <角色目录> <拆层输出目录> <cells.json 或 -> <表名> hair=02 top=02 bottom=02 face=01
  cells.json 给 “-” 表示输出就是整张原排法（没打包）。
"""
import json
import sys
from pathlib import Path

from PIL import Image

LAYER_SLOT = {"hair": "hair", "hairskin": "hair", "top": "top", "bottom": "bottom", "face": "face"}
CELLS = {"walk": (96, 128), "run": (96, 128), "carry": (96, 128), "pose": (96, 128), "walk_towel": (96, 128), "chair": (96, 128)}


def main():
    hero, fit_dir, cells_json, sheet = sys.argv[1:5]
    ids = dict(a.split("=") for a in sys.argv[5:])
    hero, fit_dir = Path(hero), Path(fit_dir)
    size = Image.open(hero / f"{sheet}_body.png").size
    cfg = None if cells_json == "-" else json.loads(Path(cells_json).read_text(encoding="utf-8"))
    cw, ch = tuple(cfg["cell"]) if cfg else CELLS.get(sheet, (224, 224))
    out = {}
    for layer, slot in LAYER_SLOT.items():
        if slot not in ids:
            continue
        f = fit_dir / f"{sheet}_{layer}.png"
        if not f.exists():
            continue
        src = Image.open(f).convert("RGBA")
        dst_dir = hero / "parts" / f"{slot}_{ids[slot]}"
        dst_dir.mkdir(parents=True, exist_ok=True)
        target = dst_dir / f"{sheet}_{layer}.png"
        im = Image.open(target).convert("RGBA") if target.exists() else Image.new("RGBA", size)
        if cfg:
            for m in cfg["cells"]:
                c, r = m["src"]
                x, y = m["dst"]
                im.paste(src.crop((x * cw, y * ch, x * cw + cw, y * ch + ch)), (c * cw, r * ch))
        else:
            im = src
        out[target] = im
    # 新上衣、下装某格整格是空的：沿用默认层那一格
    for target, im in out.items():
        layer = target.stem[len(sheet) + 1:]
        if layer in ("top", "bottom"):
            default = Image.open(hero / f"{sheet}_{layer}.png").convert("RGBA")
            for r in range(size[1] // ch):
                for c in range(size[0] // cw):
                    box = (c * cw, r * ch, c * cw + cw, r * ch + ch)
                    if im.crop(box).getbbox() is None and default.crop(box).getbbox() is not None:
                        im.paste(default.crop(box), box[:2])
        if im.getbbox() is None and layer in ("hairskin", "face"):
            if target.exists():
                target.unlink()
            continue
        im.save(target)
    print(sheet, [str(t.relative_to(hero)) for t in out])


if __name__ == "__main__":
    main()
