"""Build one in-memory Godot rig from the exact joints used by the static compositor."""

import argparse
import base64
import io
import json

from PIL import Image
from assemble import Fusion
from fusion_data import limit_batch, minus, texture
from render import render


def png(image):
    out = io.BytesIO()
    image.save(out, format="PNG")
    return base64.b64encode(out.getvalue()).decode("ascii")


def battle_rig(engine, plan):
    rows = []
    _, quality = render(plan, engine.catalog, engine.rules, rows)
    host = engine.catalog[plan["parents"][plan["body"]]["id"]]
    parts = {}
    extras = []
    legs = []
    length = plan["body_px"]
    layout = {"parts_dir": "res://assets/items/insect_parts_v3", "parts": parts, "legs": legs,
              "extras": extras, "motion": host["motion"], "body": length,
              "front": host["front"] * length / host["body"], "fx_scale": length / 35}
    for slot, key, source, at, factor, paired in rows:
        extra_parent = None
        if key == "collar":
            name = "seam_" + str(len(extras))
            spec = {"file": "", "png": png(source), "pivot": [0, 0], "at": at, "scale": 1}
            extra_parent = "head" if slot in ("A", "H") else "thorax"
        else:
            spec = {**source, "at": at, "scale": source["scale"] * factor}
            if "cut" in spec or "dorsal_repair" in spec:
                spec["png"] = png(texture(source))
                spec.pop("region", None)
            if slot == "body" or slot == "head":
                name = key
                if slot == "head" and key in ("mandible", "mouth"):
                    spec["at"] = minus(at, parts["head"]["at"])
            elif slot.startswith("L"):
                donor = engine.catalog[plan["parents"][plan["parts"][slot]["donor"]]["id"]]
                plug = donor["plugs"][plan["parts"][slot]["source"]]
                index = plug["pieces"].index(key)
                name = slot if index == 0 else f"{slot}_{index + 1}"
                if index == 0:
                    legs.append(name)
            elif slot in ("W1", "W2"):
                name = "elytron" if slot == "W1" else "hindwing"
                donor = engine.catalog[plan["parents"][plan["parts"][slot]["donor"]]["id"]]
                if slot == "W1" and donor["plugs"]["W1"]["type"] in ("膜翅", "鳞翅"):
                    layout["wings_spread"] = True
                if slot == "W2":
                    layout["wings_spread"] = not donor["plugs"]["W2"]["hidden_rest"] or plan["parts"][slot].get("exposed", False)
                    layout["hind_under"] = True
            elif slot == "A" and paired:
                name = "antenna"
                spec["at"] = minus(at, parts["head"]["at"])
            else:
                name = "extra_" + slot
                extra_parent = "head" if slot in ("A", "H") else "abdomen" if slot == "T" else "thorax"
        if extra_parent:
            # All extra coordinates are in torso space, including left seam tiles.
            extras.append({"key": name, "parent": extra_parent, "paired": paired,
                           "z": -1 if key == "collar" or slot == "A" else 1})
        parts[name] = spec
    if "abdomen" not in parts:
        parts["abdomen"] = {"file": "", "at": [0, 0], "pivot": [0, 0],
                            "png": png(Image.new("RGBA", (1, 1)))}
    layout["leg_base"] = [0] * len(legs)  # Atlas rotations already include the standing leg angles.
    return layout, quality


def build(a, b, seed):
    engine = Fusion.legacy()
    parents = [engine.parent(a), engine.parent(b)]
    plan = engine.assemble(parents, seed)
    layout, quality = battle_rig(engine, plan)
    return {"plan": plan, "layout": layout, "quality": quality}


if __name__ == "__main__":
    limit_batch()
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("a")
    args.add_argument("b")
    args.add_argument("seed", type=int)
    ns = args.parse_args()
    print(json.dumps(build(ns.a, ns.b, ns.seed), separators=(",", ":")))
