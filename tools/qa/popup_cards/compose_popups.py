"""uv run --offline --with pillow python tools/qa/popup_cards/compose_popups.py"""

import argparse
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[3] / "reports" / "popup_cards_20261118"
FRAME_SIZE = (1280, 720)
SAMPLES = (
    ("01_惊蛰宫修复总览", "神社"),
    ("23_腌菜桶加工", "加工"),
    ("38_斗虫塔一层", "斗虫塔"),
)


def read_frame(path: Path) -> Image.Image:
    with Image.open(path) as frame:
        if frame.size != FRAME_SIZE:
            raise ValueError(f"{path}: expected {FRAME_SIZE}, got {frame.size}")
        return frame.convert("RGB")


def compose() -> None:
    old = ROOT / "旧弹窗"
    frames = sorted(old.glob("[0-9][0-9]_*.png"))
    width, height = (dimension // 2 for dimension in FRAME_SIZE)
    for offset in range(0, len(frames), 6):
        overview = Image.new("RGB", (width * 3, height * 2), "#e6dcc7")
        for idx, path in enumerate(frames[offset:offset + 6]):
            overview.paste(
                read_frame(path).resize((width, height), Image.Resampling.LANCZOS),
                ((idx % 3) * width, (idx // 3) * height),
            )
        overview.save(ROOT / f"旧弹窗总览_{offset // 6 + 1}.png", optimize=True)

    width, height = FRAME_SIZE
    comparison = Image.new("RGB", (width * 2, height * len(SAMPLES)))
    for row, (before, after) in enumerate(SAMPLES):
        comparison.paste(read_frame(old / f"{before}.png"), (0, row * height))
        comparison.paste(read_frame(ROOT / f"{after}_改后.png"), (width, row * height))
    comparison.save(ROOT / "对比总图.png", optimize=True)


def compose_after() -> None:
    old = ROOT / "旧弹窗"
    after = ROOT / "改后"
    excluded = {15, 63, 64, 65, 66, 67, 68}
    frames = [
        path for path in sorted(old.glob("[0-9][0-9]_*.png"))
        if int(path.stem.split("_", 1)[0]) not in excluded
    ]
    if len(frames) != 72:
        raise ValueError(f"expected 72 comparison pairs, got {len(frames)}")
    width, height = (dimension // 2 for dimension in FRAME_SIZE)
    for offset in range(0, len(frames), 6):
        comparison = Image.new("RGB", (width * 2, height * 6), "#e6dcc7")
        for row, before in enumerate(frames[offset:offset + 6]):
            current = after / "原图" / before.name
            for col, path in enumerate((before, current)):
                resized = read_frame(path).resize((width, height), Image.Resampling.LANCZOS)
                comparison.paste(resized, (col * width, row * height))
        comparison.save(after / f"对比总览_{offset // 6 + 1:02d}.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--after", action="store_true", help="compose round 3 comparisons")
    if parser.parse_args().after:
        compose_after()
    else:
        compose()
