"""Remeasure the atlas and rebuild both runtime packages after installing a dorsal head."""
import argparse
import hashlib
import json
import sys
import subprocess
import shutil
from pathlib import Path
from tempfile import NamedTemporaryFile, TemporaryDirectory

from PIL import Image

from annotate import build
from assemble import Fusion
from bake_lookup import WORK, bake_all
from fusion_data import PARTS, save, texture
from render import render
from verify_harmony import layer_plate


def preserve_version(config, parts, history, publish=False):
    """Freeze the package and its source pixels before a replacement can overwrite them."""
    marker = config / "insect_fusion_version.json"
    package = ["insect_fusion_" + s for s in ("lookup.zip", "skins.zip", "parts.json", "rules.json", "signatures.json")]
    if (config / "insect_fusion_flight.json").is_file():
        package.append("insect_fusion_flight.json")
    lookup = hashlib.sha256((config / package[0]).read_bytes()).hexdigest()
    version = json.loads(marker.read_text(encoding="utf-8")) if marker.is_file() else lookup
    if not publish and (history / version).is_dir():
        return history / version
    atlas = json.loads((config / "insect_fusion_parts.json").read_text(encoding="utf-8"))
    files = {piece["file"] for row in atlas["species"].values() for piece in row["pieces"].values()}
    images = history / "images"
    images.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=history) as staging:
        staging = Path(staging)
        originals = {}
        for filename in sorted(files):
            raw = (parts / filename).read_bytes()
            key = hashlib.sha256(raw).hexdigest() + ".png"
            if not (images / key).exists():
                candidate = staging / key
                candidate.write_bytes(raw)
                candidate.replace(images / key)
            originals[filename] = key
        index = json.dumps(originals, sort_keys=True).encode("utf-8")
        if publish:
            # 单独换图，即使几何查表完全相同，也应产生新的可读版本。
            digest = hashlib.sha256(index)
            for filename in package:
                digest.update(hashlib.sha256((config / filename).read_bytes()).digest())
            version = digest.hexdigest()
        target = history / version
        if not target.is_dir():
            bundle = staging / version
            bundle.mkdir()
            for filename in package:
                shutil.copyfile(config / filename, bundle / filename)
            (bundle / "originals.json").write_bytes(index)
            if version != lookup:
                (bundle / marker.name).write_text(json.dumps(version), encoding="utf-8")
            bundle.rename(target)
        if publish:
            staged_marker = staging / marker.name
            staged_marker.write_text(json.dumps(version), encoding="utf-8")
            staged_marker.replace(marker)
    return target


def inspect_head(key, output):
    engine = Fusion()
    row = engine.catalog[key]
    parent = engine.parent(key)
    plan = engine.assemble([parent, parent], 0, locks=dict.fromkeys(row["slots"], 0), version=3, profile=1.)
    stack = []
    image, qa = render(plan, engine.catalog, engine.rules, layer_stack=stack)
    output.mkdir(parents=True, exist_ok=True)
    layer_plate(engine, plan, image, stack, row["name"], output/"拆层图.png")
    report = {"species":key, "piece":row["pieces"]["head"], "plug":row["plugs"]["head"],
              "socket":row["slots"]["head"], "issues":qa["issues"]}
    save(output/"接点测量.json", report)
    if qa["issues"]:
        raise ValueError((key, qa["issues"]))
    print(output)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("species", type=int, choices=range(1,101), metavar="1..100")
    cli.add_argument("--jobs", type=int, default=8)
    cli.add_argument("--png", type=Path, help="Install this approved, transparent dorsal PNG before rebuilding")
    args = cli.parse_args()
    key = f"insect_v3_{args.species:03d}"
    if args.jobs < 1:
        cli.error("--jobs must be positive")
    destination = PARTS / f"{key}_rig_head_dorsal.png"
    config = PARTS.parents[2] / "config"
    history = config / "insect_fusion_history"
    if args.png and args.png.resolve() != destination:
        expected = texture(Fusion().catalog[key]["pieces"]["head"]).size
        with Image.open(args.png) as image:
            low, high = image.convert("RGBA").getchannel("A").getextrema()
            if image.format != "PNG" or image.size != expected or low != 0 or high < 48:
                cli.error(f"需要 {expected} 的透明 PNG")
        preserve_version(config, PARTS, history)
        with NamedTemporaryFile(dir=PARTS, suffix=".tmp", delete=False) as tmp:
            staged = Path(tmp.name)
        try:
            shutil.copyfile(args.png, staged)
            staged.replace(destination)
        finally:
            staged.unlink(missing_ok=True)
    if not destination.is_file():
        cli.error(f"请放入 {destination}，或用 --png 指定已重画的文件")
    preserve_version(config, PARTS, history)
    build()
    subprocess.run([sys.executable, str(Path(__file__).with_name("signatures.py"))], check=True)
    inspect_head(key, WORK/"换头复验"/key)
    bake_all(args.jobs)
    # 留下这一版已批准的图，下一次即使手动覆盖同名头图也能读回。
    preserve_version(config, PARTS, history, publish=True)
