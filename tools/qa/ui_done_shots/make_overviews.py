"""Run from the project root with uv run --offline --with pillow."""

import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


REPORT = Path("reports/ui_done_shots_20261118")
FONT = "C:/Windows/Fonts/msyh.ttc"
TILE = (600, 337)
GAP = 10
PER_PAGE = 9


def make_overviews() -> None:
    shots: list[tuple[int, str, Path]] = []
    for path in REPORT.glob("*.png"):
        match = re.fullmatch(r"(\d+)_(.+)", path.stem)
        if match:
            shots.append((int(match[1]), match[2], path))
    shots.sort()
    if not shots or [n for n, _, _ in shots] != list(range(1, len(shots) + 1)):
        raise SystemExit("Expected one screenshot for each consecutive number, starting at 01")

    font = ImageFont.truetype(FONT, 21)
    for start in range(0, len(shots), PER_PAGE):
        page = Image.new("RGB", (3 * TILE[0] + 4 * GAP, 3 * TILE[1] + 4 * GAP), "#302920")
        draw = ImageDraw.Draw(page)
        group = shots[start : start + PER_PAGE]
        for index, (number, name, path) in enumerate(group):
            row, column = divmod(index, 3)
            x = GAP + column * (TILE[0] + GAP)
            y = GAP + row * (TILE[1] + GAP)
            with Image.open(path) as shot:
                if shot.size != (1280, 720):
                    raise SystemExit(f"{path} has size {shot.size}")
                page.paste(shot.convert("RGB").resize(TILE, Image.Resampling.LANCZOS), (x, y))
            label = f"{number:02d}  {name}"
            width = int(draw.textlength(label, font=font)) + 20
            draw.rounded_rectangle((x + 5, y + 5, x + 5 + width, y + 38), 5, fill="#2B241C")
            draw.text((x + 15, y + 21), label, font=font, fill="#FFF5DB", anchor="lm")
        out = REPORT / f"已改好_总览_{start // PER_PAGE + 1}.jpg"
        page.save(out, quality=95, subsampling=0, optimize=True)
        print(f"{out}  {group[0][0]:02d}–{group[-1][0]:02d}")


if __name__ == "__main__":
    make_overviews()
