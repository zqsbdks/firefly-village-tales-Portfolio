"""Generate window glow masks from checked pane rectangles and the seasonal sprites."""

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
WORLD = HERE.parents[2] / "assets/map_world"
SEASONS = ("spring", "summer", "autumn", "winter")


def alpha_mask(art, boxes, spring):
    panes = Image.new("L", art.size)
    draw = ImageDraw.Draw(panes)
    for box in boxes:
        draw.rectangle(box, fill=255)
    # Keep the mullions and silhouettes darker than the glass. In winter,
    # snow added over the opening must occlude the glow.
    glass = spring.convert("L").point(lambda value: min(230, max(0, (value - 64) * 2)))
    alpha = ImageChops.multiply(panes, glass)
    if art is not spring:
        pixels = art.load()
        original = spring.load()
        mask = alpha.load()
        for left, top, right, bottom in boxes:
            for y in range(top, bottom + 1):
                for x in range(left, right + 1):
                    r, g, b, _ = pixels[x, y]
                    if b >= 175 and b + 5 >= r and b + 5 >= g and max(r, g, b) - min(r, g, b) < 60 and (r, g, b) != original[x, y][:3]:
                        mask[x, y] = 0
    return ImageChops.multiply(alpha.filter(ImageFilter.GaussianBlur(0.7)), art.getchannel("A"))


def build():
    data = json.loads((HERE / "window_panes.json").read_text(encoding="utf-8"))
    for name, groups in data.items():
        spring = Image.open(WORLD / "spring" / f"{name}.png").convert("RGBA")
        for index, (kind, boxes) in enumerate(groups.items()):
            for l, t, r, b in boxes:
                if not (0 <= l < r < spring.width and 0 <= t < b < spring.height):
                    raise ValueError(f"Pane outside {name}: {l, t, r, b}")
            base = name if index == 0 else f"{name}_{kind}"
            baseline = alpha_mask(spring, boxes, spring)
            for season in SEASONS:
                folder = WORLD / season
                dest = folder / "glow" / f"{base}.png"
                source = folder / f"{name}.png"
                if season == "spring":
                    mask = baseline
                elif source.exists():
                    artwork = Image.open(source).convert("RGBA")
                    if artwork.size != spring.size:
                        raise ValueError(f"Seasonal panes need new coordinates: {source}")
                    mask = alpha_mask(artwork, boxes, spring)
                else:
                    continue
                if season != "spring" and mask.tobytes() == baseline.tobytes():
                    continue
                dest.parent.mkdir(exist_ok=True)
                white = Image.new("RGBA", spring.size, (255, 255, 255, 0))
                white.putalpha(mask)
                white.save(dest, optimize=True)


if __name__ == "__main__":
    build()
