"""Compare the packed, neutral dorsal skeleton to the independently painted whole, in whole-image coordinates."""

import argparse
import base64
import io
import json
from zipfile import ZipFile, ZIP_DEFLATED
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from bake_lookup import TABLE, WORK, Fusion, native_layout
from fusion_data import PARTS, ROOT, RULES, local, plus, read, render_part, save
from study import font

REPORT = ROOT / "reports/insect_fusion38_20261120"
LANDMARKS = ROOT / "config/insect_native_landmarks.json"


def pieces(raw, layout):
    p = layout["parts"]
    extras = {e["key"]: e for e in layout["extras"]}
    for key, item in p.items():
        if "dorsal_z" not in item or (
            key == "hindwing" and not raw.get("wings_spread")
        ):
            continue
        at = item["at"]
        paired = (
            key in raw["legs"]
            or key in ("antenna", "elytron", "hindwing")
            or key.startswith("foreclaw")
        )
        if key in extras:
            paired = extras[key]["paired"]
        elif key in ("antenna", "mouth", "mandible"):
            if key != "mandible" or raw.get("horn") != "claw":
                at = plus(at, p["head"]["at"])
            paired = key == "antenna" or (
                key == "mandible" and raw.get("horn") != "single"
            )
        elif key.endswith(("_2", "_3")):
            root = key.split("_")[0]
            if root == "foreclaw":
                root = "foreclaw"
            if root in ("abdomen", "mandible", "foreclaw"):
                at = p[root]["at"]
                if root == "mandible" and raw.get("horn") != "claw":
                    at = plus(at, p["head"]["at"])
                for j in range(1, int(key[-1])):
                    parent = p[root if j == 1 else root + "_2"]
                    at = plus(at, local(parent, parent["tip"]))
                paired = root != "abdomen"
        yield key, item, at, paired


def rest(raw, layout, whole_size, pad, factor=1):
    w, h = whole_size
    canvas = Image.new(
        "RGBA", (round((w + 2 * pad) * factor), round((h + 2 * pad) * factor))
    )
    ox, oy = raw["whole_origin"]
    bounds = {}
    stamps = []
    for key, spec, at, paired in pieces(raw, layout):
        for side in (1, -1) if paired else (1,):
            pin = [(ox + pad + side * at[0]) * factor, (oy + pad + at[1]) * factor]
            if not spec.get("file"):
                if not spec.get("png"):
                    continue
                tile = Image.open(io.BytesIO(base64.b64decode(spec["png"]))).convert(
                    "RGBA"
                )
                tile = tile.resize(
                    tuple(max(1, round(v * spec["scale"] * factor)) for v in tile.size)
                )
                pos = tuple(map(round, pin))
            else:
                tile, pos = render_part(spec, pin, factor, side)
            stamps.append((spec["dorsal_z"] + int(side == -1), tile, pos))
            box = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0).getbbox()
            if box:
                box = [(v + pos[i % 2]) / factor - pad for i, v in enumerate(box)]
                if key in bounds:
                    old = bounds[key]
                    box = [
                        min(old[0], box[0]),
                        min(old[1], box[1]),
                        max(old[2], box[2]),
                        max(old[3], box[3]),
                    ]
                bounds[key] = box
    for _, tile, pos in sorted(stamps, key=lambda s: s[0]):
        canvas.alpha_composite(tile, pos)
    return canvas, bounds


def engine_rest(raw, layout, whole_size, pad, folder, rows, landmarks):
    """Rasterize the actual Godot Sprite2D textures, including both halves of knee joints."""
    import cv2

    w, h = whole_size
    canvas = Image.new("RGBA", (w + 2 * pad, h + 2 * pad))
    origin = np.array(raw["whole_origin"]) + pad
    ranks = {layout["parts"][key]["dorsal_z"]: key for key in landmarks}
    bounds = {}
    for rank, filename, *affine in sorted(rows, key=lambda r: r[0]):
        data = np.asarray(Image.open(folder / filename).convert("RGBA"))
        t = np.array(affine).reshape(2, 3)
        # Godot's local Sprite2D rect uses edge coordinates; OpenCV samples centres.
        t[:, 2] += origin + t[:, :2] @ [0.5, 0.5] - 0.5
        height, width = data.shape[:2]
        corners = t @ np.array(
            [[0, width, width, 0], [0, 0, height, height], [1, 1, 1, 1]]
        )
        pos = np.floor(corners.min(1)).astype(int) - 2
        size = np.ceil(corners.max(1)).astype(int) - pos + 2
        t[:, 2] -= pos
        tile = Image.fromarray(
            cv2.warpAffine(data, t, tuple(size), flags=cv2.INTER_LINEAR)
        )
        canvas.alpha_composite(tile, tuple(pos))
        if rank in ranks:
            box = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0).getbbox()
            if box:
                bounds[ranks[rank]] = [
                    int(v + pos[i % 2] - pad) for i, v in enumerate(box)
                ]
    return canvas, bounds


def compare(archive=None, output=REPORT, runtime_parts=None):
    actual = read(runtime_parts / "manifest.json") if runtime_parts else None
    limits = read(RULES)["native_rest_review"]
    refs = read(LANDMARKS)
    sheet = Image.new("RGB", (2200, 10 * 172), "#f6f4ef")
    d = ImageDraw.Draw(sheet)
    results = []
    with ZipFile(archive or TABLE) as z:
        for i in range(1, 101):
            key = f"insect_v3_{i:03d}_rig"
            raw = read(PARTS / (key + ".json"))
            whole = Image.open(PARTS / (key + "_whole.png")).convert("RGBA")
            layout = json.loads(z.read(f"native{i:03d}.json"))
            pad = 100
            if actual is None:
                img, boxes = rest(raw, layout, whole.size, pad)
            else:
                number = f"{i:03d}"
                img, boxes = engine_rest(
                    raw,
                    layout,
                    whole.size,
                    pad,
                    runtime_parts,
                    actual[number],
                    refs[number],
                )
            ref = Image.new("RGBA", img.size)
            ref.alpha_composite(whole, (pad, pad))
            a = np.asarray(img)[:, :, 3] >= 48
            b = np.asarray(ref)[:, :, 3] >= 48
            iou = float((a & b).sum() / (a | b).sum())
            failures = [] if iou >= limits["silhouette_iou_min"] else ["轮廓"]
            marks = {}
            for organ, box in refs[f"{i:03d}"].items():
                # Boxes were read on 160 x 150 contact sheets of independent originals.
                target = np.array(box) * ([whole.width / 160, whole.height / 150] * 2)
                visible = np.array(boxes[organ])
                ts = target[2:] - target[:2]
                vs = visible[2:] - visible[:2]
                distance = float(
                    np.linalg.norm((target[:2] + ts / 2) - (visible[:2] + vs / 2))
                    / raw["body"]
                )
                error = float(max(abs(ts - vs)) / max(ts))
                prefix = "head" if organ in ("head", "native_face") else "horn"
                marks[organ] = dict(
                    reference=np.round(target, 2).tolist(),
                    assembled=visible.tolist(),
                    center=round(distance, 4),
                    size=round(error, 4),
                )
                if (
                    distance > limits[prefix + "_center_per_body_max"]
                    or error > limits[prefix + "_size_error_max"]
                ):
                    failures.append(organ)
            results.append(
                dict(
                    id=i,
                    name=raw["v3_name"],
                    iou=round(iou, 4),
                    landmarks=marks,
                    failed=failures,
                )
            )
            union = Image.fromarray(((a | b) * 255).astype("uint8")).getbbox()
            x = (i - 1) % 10 * 220
            y = (i - 1) // 10 * 172
            for j, im in enumerate([img, ref]):
                im = im.crop(union)
                im.thumbnail((108, 143))
                sheet.paste(
                    im,
                    (x + j * 110 + (110 - im.width) // 2, y + (144 - im.height) // 2),
                    im,
                )
            d.text(
                (x + 3, y + 145),
                f"{i:03d} {raw['v3_name']}  {iou:.2f}",
                font=font(13),
                fill="#9b3427" if failures else "#244838",
            )
    output.mkdir(parents=True, exist_ok=True)
    evidence = dict(
        limits=limits, failed=sum(bool(r["failed"]) for r in results), species=results
    )
    if actual is None:
        save(output / "原生复原.json", evidence)
        sheet.save(output / "百种部件复原与整图.jpg", quality=96)
    else:
        evidence["visible_sprites"] = sum(len(row) for row in actual.values())
        evidence["mean_iou"] = round(sum(r["iou"] for r in results) / 100, 5)
        save(output / "Godot原生实色复核.json", evidence)
    return [r["id"] for r in results if r["failed"]]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--baseline",
        action="store_true",
        help="Measure unregistered source bones for native_contours.py",
    )
    parser.add_argument("--output", type=Path)
    parser.add_argument(
        "--runtime-parts",
        type=Path,
        help="Read the manifest from capture_native.gd --neutral",
    )
    args = parser.parse_args()
    if args.baseline:
        output = args.output or WORK
        output.mkdir(parents=True, exist_ok=True)
        archive = output / "native-source.zip"
        engine = Fusion()
        with ZipFile(archive, "w", ZIP_DEFLATED) as z:
            for key in engine.catalog:
                z.writestr(
                    "native" + key[-3:] + ".json",
                    json.dumps(native_layout(engine, key)),
                )
        compare(archive, output)
    else:
        failures = compare(
            output=args.output or REPORT, runtime_parts=args.runtime_parts
        )
        if failures:
            raise SystemExit(f"Native rest outside configured tolerances: {failures}")
