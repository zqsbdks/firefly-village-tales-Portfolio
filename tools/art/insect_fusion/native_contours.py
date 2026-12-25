"""Fit a single continuous coordinate map to the native rest silhouette.

Re-sample each existing articulated skin independently with that same map.
Selected forked or curved limbs use traced paint from the original whole.
Each skin keeps its own pivot, tip and knee, with underpaint retained in covered areas.
"""

import argparse
import json
from pathlib import Path
from zipfile import ZipFile
import cv2
import numpy as np
from PIL import Image
from fusion_data import PARTS, ROOT, local, read, render_part, save
from native_rest import LANDMARKS, pieces, rest

REGISTRATION = ROOT / "config/insect_native_registration.json"


def gray(rgba):
    # Signed distance provides a capture radius for narrow legs on a plain background.
    alpha = rgba[:, :, 3] / 255
    mask = (alpha >= 0.18).astype("uint8")
    inside = cv2.distanceTransform(mask, cv2.DIST_L2, 3)
    outside = cv2.distanceTransform(1 - mask, cv2.DIST_L2, 3)
    luminance = cv2.cvtColor(rgba[:, :, :3], cv2.COLOR_RGB2GRAY)
    return np.uint8(
        np.clip(
            125
            + 4 * np.clip(inside - outside, -30, 18)
            + alpha * (68 - luminance * 0.42),
            0,
            255,
        )
    )


def fit_map(a, b):
    y, x = np.indices(a.shape, dtype=np.float32)
    grid = np.dstack((x, y))
    warp = grid.copy()
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    for step, smoothing in [(2, 8), (1, 5), (1, 3), (0, 2), (0, 1.5)]:
        dis.setFinestScale(step)
        posed = cv2.remap(a, warp, None, cv2.INTER_LINEAR)
        flow = dis.calc(b, posed, None)
        flow = cv2.GaussianBlur(flow, (0, 0), smoothing)
        # Keep every incremental displacement smooth enough for an articulated
        # leg to remain a continuous ribbon when the table is sampled in reverse.
        magnitude = np.maximum(
            abs(np.gradient(flow, axis=0)).max(2), abs(np.gradient(flow, axis=1)).max(2)
        )
        flow /= max(1, float(np.quantile(magnitude, 0.999)) / 0.6)
        warp = cv2.remap(
            warp, grid + flow, None, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE
        )
    return warp


def centipede_limbs(whole):
    """Follow 089's fourteen visible leg curves back to their lateral insertions."""
    import heapq

    rgba = np.asarray(whole)
    h, w = rgba.shape[:2]
    y, x = np.indices((h, w))
    # Artist-read envelopes. Every distal branch is disjoint outside the outer
    # curve. Flood only through opaque leg paint between there and the trunk.
    outer = np.interp(
        y[:, 0],
        [0, 80, 120, 180, 240, 285, 303, 320, 332, 345, 365, 400, 489],
        [220, 243, 250, 258, 249, 234, 227, 214, 205, 197, 190, 181, 180],
    )
    inner = np.interp(
        y[:, 0],
        [0, 85, 106, 175, 250, 294, 315, 337, 351, 489],
        [179, 191, 199, 202, 199, 194, 189, 181, 179, 179],
    )
    opaque = rgba[:, :, 3] >= 36
    count, seeds, stats, _ = cv2.connectedComponentsWithStats(
        np.uint8(opaque & (x >= outer[:, None]))
    )
    labels = np.zeros((h, w), np.int16)
    todo = []
    regions = [i for i in range(1, count) if stats[i, cv2.CC_STAT_AREA] >= 150]
    regions.sort(key=lambda i: stats[i, cv2.CC_STAT_TOP])
    if len(regions) != 15:
        raise ValueError("Review 089 appendage boundaries against the new master")
    edge = cv2.dilate(np.uint8(x < outer[:, None]), np.ones((3, 3), "uint8")).astype(
        bool
    )
    for i, k in enumerate(regions, 1):
        mask = seeds == k
        labels[mask] = i
        for row, col in zip(*np.nonzero(mask & edge)):
            todo.append((0, int(row), int(col), i))
    heapq.heapify(todo)
    allowed = opaque & (x >= inner[:, None])
    while todo:
        distance, row, col, i = heapq.heappop(todo)
        for dy, dx in (
            (1, 0),
            (-1, 0),
            (0, 1),
            (0, -1),
            (1, 1),
            (1, -1),
            (-1, 1),
            (-1, -1),
        ):
            v, u = row + dy, col + dx
            if 0 <= v < h and 0 <= u < w and allowed[v, u] and labels[v, u] == 0:
                labels[v, u] = i
                heapq.heappush(todo, (distance + (14 if dx and dy else 10), v, u, i))
    groups = {
        "antenna": [1],
        "leg_1": [2, 3],
        "leg_2": [4],
        "leg_3": [5, 6],
        "leg_4": [7],
        "leg_5": [8],
        "leg_6": [9, 10],
        "leg_7": [11],
        "leg_8": [12],
        "leg_9": [13],
        "leg_10": [14],
        "leg_tail": [15],
    }
    result = {}
    for key, indices in groups.items():
        mask = np.isin(labels, indices)
        im = np.array(whole)
        im[:, :, 3] = np.where(
            cv2.dilate(mask.astype("uint8"), np.ones((3, 3), "uint8")), im[:, :, 3], 0
        )
        rows, cols = np.nonzero(labels == indices[0])
        at = np.argmin(cols - inner[rows])
        start = np.array([cols[at], rows[at]])
        end = np.argmax((cols - start[0]) ** 2 + (rows - start[1]) ** 2)
        tip = np.array([cols[end], rows[end]])
        # A measured knee on the same painted shaft, about one third of its reach.
        near = np.argmin(
            (cols - (start[0] + 0.36 * (tip[0] - start[0]))) ** 2
            + (rows - (start[1] + 0.36 * (tip[1] - start[1]))) ** 2
        )
        result[key] = (
            Image.fromarray(im),
            start,
            np.array([cols[near], rows[near]]),
            tip,
        )
    return result


def contours(number, layout):
    raw = read(PARTS / f"insect_v3_{number}_rig.json")
    whole = Image.open(PARTS / f"insect_v3_{number}_rig_whole.png").convert("RGBA")
    pad = 100
    before, _ = rest(raw, layout, whole.size, pad)
    target = Image.new("RGBA", before.size)
    target.alpha_composite(whole, (pad, pad))
    warp = fit_map(gray(np.asarray(before)), gray(np.asarray(target)))
    h, w = warp.shape[:2]
    ys, xs = np.indices((h, w), dtype=np.float32)
    grid = np.dstack((xs, ys))
    origin = np.array(raw["whole_origin"]) + pad
    marks = read(LANDMARKS)[number]
    source = {k: (s, a) for k, s, a, _ in pieces(raw, layout)}
    for _ in range(2):
        for key, box in marks.items():
            s, at = source[key]
            tile, pos = render_part(s, origin + at, 1.0)
            alpha = np.asarray(tile.getchannel("A"))

            def remap_mask():
                return (
                    cv2.remap(alpha, warp - np.float32(pos), None, cv2.INTER_LINEAR)
                    > 47
                )

            y0, x0 = np.nonzero(remap_mask())
            if not len(x0):
                continue
            old = np.array([x0.min(), y0.min(), x0.max() + 1, y0.max() + 1])
            wanted = np.array(box) * ([whole.width / 160, whole.height / 150] * 2) + pad
            size = wanted[2:] - wanted[:2]
            mid = (wanted[2:] + wanted[:2]) * 0.5
            ratio = (old[2:] - old[:2]) / size
            if np.max(abs(old - wanted)) < 0.025 * raw["body"] and np.max(
                abs(old[2:] - old[:2] - size)
            ) < 0.20 * max(size):
                continue
            # Taper the correction beyond the marked face. Its antennae and
            # mouth roots move through exactly the same continuous field.
            delta = (grid - mid) * (ratio - 1) + (old[2:] + old[:2]) * 0.5 - mid
            outside = np.maximum(abs(grid - mid) - size * 0.5, 0)
            weight = np.exp(
                -np.sum(outside**2, axis=2) / (max(10, raw["body"] * 0.13) ** 2)
            )
            warp = cv2.remap(
                warp,
                np.float32(grid + delta * weight[:, :, None]),
                None,
                cv2.INTER_LINEAR,
                borderMode=cv2.BORDER_REPLICATE,
            )

    def moved(point):
        goal = origin + point
        current = goal.astype(float)
        for _ in range(24):
            probe = np.float32(current).reshape((1, 1, 2))
            v = cv2.remap(
                warp, probe, None, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE
            )[0, 0]
            delta = np.clip(goal - v, -8, 8)
            current += delta * 0.75
            if max(abs(delta)) < 0.12:
                break
        return current - origin

    fan = centipede_limbs(whole) if number == "089" else {}
    traces = read(Path(__file__).with_name("native_limb_traces.json")).get(number, {})
    skins = []
    head = moved(np.array(layout["parts"]["head"]["at"]))
    if isinstance(traces.get("head"), dict):
        head = (
            np.array(traces["head"]["root"])
            * (
                1
                if traces["head"].get("source_pixels")
                else np.array([whole.width / 160, whole.height / 150])
            )
            - raw["whole_origin"]
        )
    extras = {e["key"] for e in layout["extras"]}
    seams = {}
    for key, s, at, paired in pieces(raw, layout):
        if not s["file"]:
            if s.get("png"):
                import base64, io

                with Image.open(io.BytesIO(base64.b64decode(s["png"]))) as tile:
                    half = np.array(tile.size) * s["scale"] / 2
                seams[key] = {
                    "at": (moved(np.array(at) + half) - half).round(4).tolist()
                }
            continue
        pin = origin + at
        tile, pos = render_part(s, pin, 1.0)
        # Sample the untouched source tile, including paint covered at rest.
        coord = warp - np.float32(pos)
        mapped = cv2.remap(np.asarray(tile), coord, None, cv2.INTER_LINEAR)
        if key in ("elytron", "hindwing") and raw.get("wings_spread"):
            mapped[:, :, 3][xs - origin[0] < np.ceil(raw["body"] * 0.02)] = 0
        im = Image.fromarray(mapped)
        box = im.getbbox()
        if not box:
            continue
        at_new = moved(np.array(at))
        if not paired:
            at_new[0] = at[0]
        pivot = origin + at_new - box[:2]
        stored = (
            at_new - head
            if key in ("mouth", "antenna", "mandible")
            and key not in extras
            and not (key == "mandible" and raw.get("horn") == "claw")
            else at_new
        )
        spec = {
            "pivot": pivot.round(4).tolist(),
            "at": stored.round(4).tolist(),
            "scale": 1,
            "rot": 0,
            "flip": False,
            "flip_y": False,
        }
        for name in ("tip", "knee"):
            if name in s:
                point = moved(np.array(at) + local(s, s[name]))
                spec[name] = (origin + point - box[:2]).round(4).tolist()
        image = im.crop(box)
        trace = traces.get(key)
        if isinstance(trace, dict):
            ratio = (
                np.ones(2)
                if trace.get("source_pixels")
                else np.array([whole.width / 160, whole.height / 150])
            )
            polygons = trace["polygons"] if "polygons" in trace else [trace["polygon"]]
            vertices = [
                np.rint(np.array(path) * ratio).astype("int32") for path in polygons
            ]
            rgba = np.array(whole)
            mask = np.zeros(rgba.shape[:2], dtype=np.uint8)
            cv2.fillPoly(mask, vertices, 255, cv2.LINE_AA)
            rgba[:, :, 3] = np.minimum(rgba[:, :, 3], mask)
            image = Image.fromarray(rgba)
            bounds = image.getbbox()
            image = image.crop(bounds)
            root = np.array(trace["root"]) * ratio
            pin = root - raw["whole_origin"]
            if key in ("mandible", "antenna"):
                pin = pin - head
            spec.update(
                at=pin.round(4).tolist(),
                pivot=(root - bounds[:2]).round(4).tolist(),
                tip=(np.array(trace["tip"]) * ratio - bounds[:2]).round(4).tolist(),
            )
        elif trace:
            radius, *path = trace
            points = np.array(path) * [whole.width / 160, whole.height / 150]
            rgba = np.array(whole)
            selected = np.zeros((whole.height, whole.width), dtype=np.uint8)
            paths = [traces[key]]
            if key + "b" in traces:
                paths.append(traces[key + "b"])
            for brush, *line in paths:
                path_px = np.rint(
                    np.array(line) * [whole.width / 160, whole.height / 150]
                ).astype("int32")
                stroke = np.zeros_like(selected)
                cv2.polylines(
                    stroke,
                    [path_px],
                    False,
                    255,
                    max(2, round(2 * brush * whole.width / 160)),
                    cv2.LINE_AA,
                )
                alpha = np.minimum(rgba[:, :, 3], stroke)
                count, labels, stats, _ = cv2.connectedComponentsWithStats(
                    np.uint8(alpha >= 24)
                )
                if count > 1 and (number, key) != ("085", "leg_1"):
                    largest = 1 + stats[1:, cv2.CC_STAT_AREA].argmax()
                    alpha[
                        cv2.dilate(
                            np.uint8(labels == largest), np.ones((3, 3), "uint8")
                        )
                        == 0
                    ] = 0
                selected = np.maximum(selected, alpha)
            rgba[:, :, 3] = selected
            image = Image.fromarray(rgba)
            bounds = image.getbbox()
            image = image.crop(bounds)
            pivot = points[0] - bounds[:2]
            pin = points[0] - raw["whole_origin"]
            if key == "antenna":
                pin = pin - head
            spec.update(at=pin.round(4).tolist(), pivot=pivot.round(4).tolist())
            if "tip" in spec:
                spec["tip"] = (points[-1] - bounds[:2]).round(4).tolist()
            if "knee" in spec:
                spec["knee"] = (
                    (points[min(2, len(points) - 2)] - bounds[:2]).round(4).tolist()
                )
        if key in fan:
            limb, root, knee, tip = fan[key]
            bounds = limb.getbbox()
            image = limb.crop(bounds)
            pin = root - raw["whole_origin"]
            if key == "antenna":
                pin = pin - head
            spec.update(at=pin.tolist(), pivot=(root - bounds[:2]).tolist())
            if "knee" in spec:
                spec["knee"] = (knee - bounds[:2]).tolist()
            if "tip" in spec:
                spec["tip"] = (tip - bounds[:2]).tolist()
        skins.append((key, image, spec))
    width = max(640, max(im.width for _, im, _ in skins))
    x = y = line = 0
    coords = []
    for _, im, _ in skins:
        if x + im.width > width:
            x, y, line = 0, y + line + 2, 0
        coords.append((x, y))
        x += im.width + 2
        line = max(line, im.height)
    sheet = Image.new("RGBA", (width, y + line))
    name = f"insect_v3_{number}_native_contours.png"
    specs = seams
    for (key, im, spec), (x, y) in zip(skins, coords):
        sheet.paste(im, (x, y))
        specs[key] = dict(spec, file=name, region=[x, y, im.width, im.height])
    sheet.save(PARTS / name)
    if not layout["parts"]["head"].get("file"):
        specs["head"] = {"at": head.round(4).tolist()}
    return specs


def build(baseline, diagnoses, only):
    changes = read(REGISTRATION) if only else {}
    cv2.setNumThreads(2)
    with ZipFile(baseline) as z:
        for row in read(diagnoses)["species"]:
            if not row["failed"] or (only and row["id"] not in only):
                continue
            number = f"{row['id']:03d}"
            layout = json.loads(z.read(f"native{number}.json"))
            changes[number] = contours(number, layout)
    save(REGISTRATION, changes)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("baseline", type=Path)
    p.add_argument("diagnoses", type=Path)
    p.add_argument("--species", type=int, nargs="+")
    args = p.parse_args()
    build(args.baseline, args.diagnoses, args.species)
