"""写主角部件清单 parts.json 和创建人物页的缩略图（2026-11-16 主角部件分层）。

每个部位一组件：{"id": 件号, "color": 默认色（空＝原色）, "icon": 缩略图}。件号 01 是默认（角色目录根下的图），
其余看 parts/<部位>_<件号>/ 有没有 walk_<层>.png。face 多一件 id "" 表示不戴。
缩略图：走路图朝下第 0 帧，默认身体叠上这一件（其余部位用默认），按部位裁头、上身或腿，放大成 64×64，不带字。

用法：uv run --offline --with pillow python tools/art/characters/make_parts_index.py assets/characters/protagonist [assets/characters/protagonist_female]
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

DEFAULT_COLOR = {"hair": "", "top": "eee5cf", "bottom": "3e4f78", "shoes": "6a4a2f", "face": ""}
NEW_COLOR = {"top_02": "93a34d", "bottom_02": "57585e"}
CROP = {"hair": (20, 0, 76, 56), "face": (24, 14, 72, 62), "top": (18, 44, 78, 104), "bottom": (22, 70, 74, 122), "shoes": (22, 90, 74, 128)}
LAYERS = {"hair": ["hairskin", "hair"], "top": ["top"], "bottom": ["bottom"], "shoes": ["shoes"], "face": ["face"]}


def tint(im, hexcol):
    if not hexcol:
        return im
    c = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    return ImageChops.multiply(im, Image.new("RGBA", im.size, c))


def layer_img(hero, slot, pid, layer):
    f = hero / f"walk_{layer}.png" if pid == "01" and slot != "face" else hero / "parts" / f"{slot}_{pid}" / f"walk_{layer}.png"
    if not f.exists():
        return None
    return Image.open(f).convert("RGBA").crop((0, 0, 96, 128))


def icon(hero, slot, pid, color):
    pick = {"hair": "01", "top": "01", "bottom": "01", "shoes": "01", "face": ""}
    pick[slot] = pid
    im = Image.new("RGBA", (96, 128))
    im.alpha_composite(Image.open(hero / "walk_body.png").convert("RGBA").crop((0, 0, 96, 128)))
    for s in ("bottom", "top", "shoes", "hair", "face"):
        if s == "face" and pick[s] == "":
            continue
        col = color if s == slot else (NEW_COLOR.get(f"{s}_{pick[s]}") or DEFAULT_COLOR[s])
        for layer in LAYERS[s]:
            li = layer_img(hero, s, pick[s], layer)
            if li is not None:
                im.alpha_composite(tint(li, col if layer not in ("hair", "hairskin", "face") else ""))
    out = im.crop(CROP[slot])
    side = max(out.size)
    sq = Image.new("RGBA", (side, side))
    sq.alpha_composite(out, ((side - out.width) // 2, (side - out.height) // 2))
    return sq.resize((64, 64), Image.LANCZOS)


def main():
    for hero in map(Path, sys.argv[1:]):
        res = "res://" + hero.as_posix().split("/", 0)[0] + "/"
        res = "res://" + "/".join(hero.as_posix().split("/")) + "/"
        icons = hero / "parts" / "icons"
        icons.mkdir(parents=True, exist_ok=True)
        index = {}
        for slot in ("hair", "top", "bottom", "shoes", "face"):
            ids = ([""] if slot == "face" else ["01"]) + sorted(p.name.split("_", 1)[1] for p in (hero / "parts").glob(f"{slot}_*") if (p / f"walk_{LAYERS[slot][-1]}.png").exists())
            items = []
            for pid in ids:
                color = NEW_COLOR.get(f"{slot}_{pid}") or (DEFAULT_COLOR[slot] if pid in ("01", "") else "")
                name = f"{slot}_{pid or 'none'}.png"
                icon(hero, slot, pid, color).save(icons / name)
                items.append({"id": pid, "color": color, "icon": res + f"parts/icons/{name}"})
            index[slot] = items
        (hero / "parts.json").write_text(json.dumps(index, ensure_ascii=False, indent=1), encoding="utf-8")
        print(hero, {k: [i["id"] for i in v] for k, v in index.items()})


if __name__ == "__main__":
    main()
