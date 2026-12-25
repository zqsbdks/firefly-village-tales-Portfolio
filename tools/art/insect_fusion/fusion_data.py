"""Shared rig-space geometry for the offline fusion study (Python 3.10+, Pillow)."""

import itertools
import json
import math
import os
import sys
from functools import lru_cache
from pathlib import Path
from threading import Timer

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
PARTS = ROOT / "assets/items/insect_parts_v3"
RULES = ROOT / "config/insect_fusion_rules.json"
ATLAS = ROOT / "config/insect_fusion_parts.json"
REPORT = ROOT / "reports/insect_fusion_20261119"
REPORT35 = ROOT / "reports/insect_fusion35_20261119"
REPORT36 = ROOT / "reports/insect_fusion36_20261119"
REPORT38 = ROOT / "reports/insect_fusion38_20261120"
REPORT37 = ROOT / "reports/insect_fusion37_20261120"


def limit_batch():
    def timeout():
        print("融合工具超过五分钟，已中止。", file=sys.stderr, flush=True)
        os._exit(124)

    timer = Timer(300, timeout)
    timer.daemon = True
    timer.start()


def slot_order(slot):
    """JSON map order is unspecified. Resolve torso/head before dependent sockets."""
    if slot.startswith("L"):
        return 7, int(slot[1:])
    if slot.startswith("W"):
        return 8, int(slot[1:])
    return ("body", "head", "H", "C", "A", "T", "D").index(slot), 0


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


@lru_cache(maxsize=256)
def pixels(file, region=None):
    with Image.open(PARTS / file) as src:
        img = src.convert("RGBA")
    if region:
        x, y, w, h = region
        img = img.crop((x, y, x + w, y + h))
    return img


def texture(spec):
    img = pixels(spec["file"], tuple(spec.get("region", [])))
    if "cut" not in spec and "dorsal_repair" not in spec:
        return img
    return _painted(spec["file"], tuple(spec.get("region", [])),
                    tuple(map(tuple, spec.get("dorsal_repair", []))),
                    tuple(map(tuple, spec.get("cut", []))), spec.get("complement", False))


@lru_cache(maxsize=96)
def _painted(file, region, knots, cut, complement):
    img = pixels(file, region)
    if knots:
        # Two abdomens have forewings painted on top of them as well as separate forewings.
        # Mirror the clean centre of each abdominal segment into the occluded area.
        img = img.copy()
        for start, end in itertools.pairwise(knots):
            for row in range(start[0], end[0]):
                t = (row - start[0]) / (end[0] - start[0])
                left, inner, right_inner, right = [round(a + (b - a) * t) for a, b in zip(start[1:], end[1:])]
                width = max(1, right_inner - inner)
                for x in range(img.width):
                    if x < left or x > right:
                        img.putpixel((x, row), (0, 0, 0, 0))
                    elif x < inner or x > right_inner:
                        sample = inner + abs(x - inner) % (2 * width)
                        if sample > right_inner:
                            sample = 2 * right_inner - sample
                        img.putpixel((x, row), img.getpixel((sample, row)))
    if cut:
        mask = Image.new("L", img.size)
        ImageDraw.Draw(mask).polygon(cut, fill=255)
        if complement:
            mask = ImageChops.invert(mask)
        img = img.copy()
        img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    return img


def plus(a, b):
    return [a[0] + b[0], a[1] + b[1]]


def minus(a, b):
    return [a[0] - b[0], a[1] - b[1]]


def times(a, k):
    return [a[0] * k, a[1] * k]


def local(spec, point):
    x, y = minus(point, spec["pivot"])
    x *= -1 if spec.get("flip") else 1
    y *= -1 if spec.get("flip_y") else 1
    a = math.radians(spec.get("rot", 0))
    return times([x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)], spec["scale"])


def joint(spec):
    """Nearest solid root and median of three transverse chords slightly inside the part."""
    import statistics

    img = texture(spec)
    alpha = img.getchannel("A").point(lambda a: 255 if a >= 48 else 0)
    box = alpha.getbbox()
    if box is None:
        raise ValueError(f"empty part {spec['file']}")
    px, py = spec["pivot"]
    # Search successively larger windows. Compare all pixels inside the best radius.
    radius = 4
    while True:
        x0, y0 = max(0, int(px - radius)), max(0, int(py - radius))
        x1, y1 = min(img.width, int(px + radius + 1)), min(img.height, int(py + radius + 1))
        points = ((x, y) for y in range(y0, y1) for x in range(x0, x1) if alpha.getpixel((x, y)))
        hit = min(points, key=lambda p: math.dist(p, (px, py)), default=None)
        if hit and math.dist(hit, (px, py)) <= radius:
            break
        radius *= 2
    # Root points in the outer third orient the cut towards the opaque bounds' centre.
    probe = spec.get("width_probe", hit)
    to = spec.get("knee", spec.get("tip", [(box[0] + box[2]) / 2, (box[1] + box[3]) / 2]))
    dx, dy = minus(to, probe)
    length = math.hypot(dx, dy) or 1
    dx, dy = dx / length, dy / length

    def solid(x, y):
        x, y = round(x), round(y)
        return 0 <= x < img.width and 0 <= y < img.height and alpha.getpixel((x, y)) != 0

    widths = []
    for depth in (2, 4, 6):
        x, y = probe[0] + dx * depth, probe[1] + dy * depth
        if not solid(x, y):
            near = [(x + i, y + j) for i in range(-4, 5) for j in range(-4, 5) if solid(x + i, y + j)]
            if not near:
                continue
            x, y = min(near, key=lambda p: math.dist(p, (x, y)))
        width = 1
        for sign in (-1, 1):
            for step in range(1, max(img.size) * 2):
                if not solid(x - sign * dy * step, y + sign * dx * step):
                    break
                width += 1
        widths.append(width)
    return list(hit), round(max(1, statistics.median(widths or [1])) * spec["scale"], 2)


def render_part(spec, anchor, factor, side=1):
    """Affine map (cropped source pixels -> rig -> result pixels), tight transparent tile."""
    img = texture(spec)
    a, b = local(spec, plus(spec["pivot"], [1, 0])), local(spec, plus(spec["pivot"], [0, 1]))
    xx, xy, yx, yy = a[0] * factor * side, b[0] * factor * side, a[1] * factor, b[1] * factor
    px, py = spec["pivot"]

    def point(x, y):
        return anchor[0] + xx * (x - px) + xy * (y - py), anchor[1] + yx * (x - px) + yy * (y - py)

    corners = [point(x, y) for x in (0, img.width) for y in (0, img.height)]
    left, top = math.floor(min(x for x, y in corners)), math.floor(min(y for x, y in corners))
    width = max(1, math.ceil(max(x for x, y in corners)) - left)
    height = max(1, math.ceil(max(y for x, y in corners)) - top)
    det = xx * yy - xy * yx
    a, b, d, e = yy / det, -xy / det, -yx / det, xx / det
    x, y = left - anchor[0], top - anchor[1]
    tile = img.transform(
        (width, height),
        Image.Transform.AFFINE,
        (a, b, px + a * x + b * y, d, e, py + d * x + e * y),
        Image.Resampling.BICUBIC,
    )
    return tile, (left, top)
