"""Build the versioned catalogue from the v3 dorsal rigs and reviewed anatomical exceptions."""

import json
import math

from dorsal import catalog_layers, neck_socket, rests_over_back, seat_abdomen, section

from fusion_data import ATLAS, PARTS, ROOT, RULES, joint, limit_batch, local, plus, read, render_part, texture


def includes(numbers, n):
    for group in numbers.split():
        ends = list(map(int, group.split("-")))
        if ends[0] <= n <= ends[-1]:
            return True
    return False


def lookup(table, n, default=None):
    return next((value for numbers, value in table.items() if includes(numbers, n)), default)


def split_piece(parts, old, new, path, pivot):
    """Lossless complementary masks. All coordinates are fractions of the existing region."""
    spec = parts[old]
    w, h = texture(spec).size
    cut = [[round(x * w), round(y * h)] for x, y in path]
    pin = [round(pivot[0] * w), round(pivot[1] * h)]
    parts[new] = dict(spec, pivot=pin, at=plus(spec["at"], local(spec, pin)), cut=cut)
    spec.update(cut=cut, complement=True)


def cap(y, curve=0.03):
    return [(0, 0), (1, 0), (1, y - curve), (0.75, y), (0.5, y + curve), (0.25, y), (0, y - curve)]


def trim_rig(rig, n, reviews):
    p = {
        k: dict(v)
        for k, v in rig["parts"].items()
        if "belly" not in k and k not in ("abdomen_tucked", "abdomen_2_up")
    }
    for k, s in p.items():
        s.setdefault("scale", 1)
        s.setdefault("at", [0, 0])
    if n in (55, 58):
        p["abdomen"]["dorsal_repair"] = {
            55: [
                [0, 73, 84, 95, 106],
                [14, 44, 76, 102, 133],
                [74, 17, 84, 96, 162],
                [105, 13, 75, 103, 166],
                [139, 13, 42, 137, 166],
                [160, 14, 20, 159, 165],
            ],
            58: [
                [0, 64, 73, 88, 94],
                [20, 47, 72, 89, 112],
                [68, 32, 72, 87, 128],
                [111, 24, 62, 99, 136],
                [161, 20, 45, 113, 141],
                [213, 25, 30, 130, 136],
            ],
        }[n]
        reviews.append("腹部背图自带重复短翅，用同腹节原色补出被遮挡的腹缘")
    for i, k in enumerate(rig["legs"]):
        p[k]["rot"] = p[k].get("rot", 0) + rig.get("leg_base", [0] * len(rig["legs"]))[i]
    old_head = p["head"]["at"]
    if n == 97:
        # Undo the historical flattened head using the original painter's two transforms.
        h = p["head"]
        h.update(file="insect_v3_097_rig_head.png", pivot=[78, 150])
        p["head_horn"] = {
            "file": "insect_v3_097_rig_horn.png",
            "pivot": [32, 118],
            "at": plus(old_head, local(h, [78, 59.5])),
            "scale": 0.915 * h["scale"],
            "rot": -4.9,
        }
        reviews.append("按原拼图记录还原琥珀蚁独立头角，双颚随头")
    # Empty head nodes on a cephalothorax: separate the face plate so it can be donated.
    if "file" not in p["head"]:
        y = {82: 0.58, 83: 0.46, 84: 0.54, 85: 0.49, 86: 0.46, 87: 0.43, 92: 0.53, 95: 0.49}[n]
        split_piece(p, "thorax", "head", cap(y), (0.50, y))
        reviews.append("头胸共图，按面甲分出可换的头")
    for k in ("mandible", "antenna", "mouth"):
        if k in p and not (k == "mandible" and rig.get("horn") == "claw"):
            p[k]["at"] = plus(old_head, p[k]["at"])
    for key in ("mandible", "abdomen"):
        prev = key
        for k in (key + "_2", key + "_3"):
            if k in p:
                s = p[prev]
                p[k]["at"] = plus(s["at"], local(s, s["tip"]))
                prev = k
    if n in (1, 2):
        y = 0.42 if n == 1 else 0.73
        path = [
            (0, 0),
            (1, 0),
            (1, y + 0.05),
            (0.74, y + 0.05),
            (0.64, y),
            (0.5, y - 0.035),
            (0.36, y),
            (0.26, y + 0.05),
            (0, y + 0.05),
        ]
        split_piece(p, "thorax", "thoracic_horn", path, (0.5, y))
        reviews.append("胸角和胸背共图，沿角根拆双掩膜")
    if n in (72, 73, 74, 6, 46, 51, 58, 59, 80, 100, 39):
        key = "abdomen_2" if n == 39 else "abdomen"
        y = {
            6: 0.53,
            39: 0.35,
            46: 0.82,
            51: 0.71,
            58: 0.79,
            59: 0.87,
            72: 0.874,
            73: 0.91,
            74: 0.89,
            80: 0.51,
            100: 0.64,
        }[n]
        path = [(0, y - 0.06), (0.3, y), (0.5, y + 0.035), (0.7, y), (1, y - 0.06), (1, 1), (0, 1)]
        split_piece(p, key, "tail_cut", path, (0.50, y))
        reviews.append("尾针、尾须或尾扇与腹同图，沿末节拆出")
    if n in (36, 37, 38, 39, 40, 41, 42, 70, 71, 93):
        # Both antennae on one transparent layer, retaining the outline of the eyes.
        y = {
            36: 0.18,
            37: 0.18,
            38: 0.20,
            39: 0.32,
            40: 0.32,
            41: 0.30,
            42: 0.31,
            70: 0.42,
            71: 0.70,
            93: 0.25,
        }[n]
        if n == 70:
            path = [(0.37, 0), (0.63, 0), (0.55, y), (0.50, y - 0.05), (0.45, y)]
        elif n == 71:  # keep the upright proboscis with the mouth
            path = [
                (0, 0),
                (0.46, 0),
                (0.485, y),
                (0.52, y),
                (0.55, 0),
                (1, 0),
                (1, y),
                (0.58, y),
                (0.53, y + 0.035),
                (0.47, y + 0.035),
                (0.42, y),
                (0, y),
            ]
        else:
            path = cap(y, -0.035)
        split_piece(p, "head", "antenna_pair", path, (0.5, y))
        reviews.append("触角与头共图，成对拆出")
    # These pivots sit in a thin claw-like protrusion or in the notch between two roots.
    # Keep the artist's rotation centre; measure the width a few pixels inside the main shaft.
    probes = {
        6: ("leg_front", [13, 111]),
        29: ("leg_hind", [12, 60]),
        30: ("leg_hind", [13, 65]),
        31: ("leg_hind", [12, 62]),
        48: ("antenna", [10, 75]),
        51: ("tail_cut", [55, 310]),
        58: ("tail_cut", [51, 317]),
        80: ("tail_cut", [124, 237]),
    }
    if n in probes:
        k, pt = probes[n]
        p[k]["width_probe"] = pt
        reviews.append(k + " 接点在尖刺或双根夹缝，移入近端实色处测宽")
    return p


def annotate(rig, item, n, rules, legacy=False):
    reviews = []
    p = trim_rig(rig, n, reviews)
    if not legacy and n == 1:
        # The old detached sprite includes a painted brass cuff. Take only the
        # fork and shaft from the original dorsal painting, excluding both legs.
        p["mandible"] = {"file":"insect_v3_001_rig_whole.png","region":[109,0,115,101],
                         "cut":[[0,0],[114,0],[114,74],[72,74],[69,93],[58,100],[47,93],[43,74],[0,74]],
                         "pivot":[58,96],"tip":[58,2],"scale":1.0,"at":[0,-121]}
        p["head"].update(scale=0.84, at=[0,-41])
        p["antenna"]["at"] = [41,-83]
    if not legacy and n == 2:
        # Both lower tines in the reference join a single cephalic base.
        p["mandible"] = {"file":"insect_v3_002_rig_whole.png","region":[156,101,62,63],
                         "cut":[[0,0],[61,0],[61,42],[53,54],[32,62],[8,54],[0,44]],
                         "pivot":[31,56],"tip":[31,4],"scale":1.0,"at":[0,-83]}
    replacement = PARTS / f"insect_v3_{n:03d}_rig_head_dorsal.png"
    if not legacy and replacement.is_file():
        old = p["head"]
        w, h = texture(old).size
        head = {"file": replacement.name, "at": old["at"], "scale": old["scale"]}
        image = texture(head)
        if image.size != (w, h) or not image.getbbox() or image.getchannel("A").getextrema()[0] != 0:
            raise ValueError(f"{replacement.name}: expected transparent {w} × {h} dorsal cutout")
        # New art is drawn forward (-y), even when the superseded art used flip_y.
        head["pivot"] = [w//2, round((h-1)*0.90)]
        p["head"] = head
        reviews.append("独立重画的俯视头；重新测量面宽、颈插头及实色接点")
    if not legacy and seat_abdomen(p, rules["harmony"]["canvas_body_px"]/rig["body"]):
        reviews.append("展开或移除前翅仍须胸腹连续：恢复可用的腹背原画，沿中轴接好腹节链")
    motion = rig["motion"]
    insect = not includes(rules["non_insect"], n)
    parts, plugs, slots = {}, {}, {}
    slots_by_kind = rules["socket_accepts"]
    native_tags = rules["tags"]

    def tags(slot):
        return [tag for tag, numbers in native_tags.get(slot, {}).items() if includes(numbers, n)]

    def add(slot, kind, at, keys, plug_type, paired, extra=(), hidden=False):
        ident = keys[0] if keys else None
        if keys:
            for k in keys:
                if k not in parts:
                    spec = p[k].copy()
                    spec["contact"], spec["width"] = joint(spec)
                    parts[k] = spec
            width = parts[ident]["width"]
            plugs[slot] = {
                "type": plug_type,
                "pieces": keys,
                "at": at,
                "paired": paired,
                "width": width,
                "tags": sorted({plug_type, *tags(slot), *extra}),
                "can_fly": plug_type in rules["flying_types"],
                "hidden_rest": hidden,
            }
            if plug_type not in slots_by_kind[kind]:
                raise ValueError((n, slot, kind, plug_type))
        else:
            # Empty openings have no corresponding plug to measure. Anatomical estimate, rig units.
            width = max(2, round(rig["body"] * (0.038 if kind.startswith("wing") else 0.045), 2))
        slots[slot] = {
            "type": kind,
            "at": [round(float(v), 2) for v in at],
            "width": width,
            "width_source": "native_plug" if keys else "estimated",
            "native": slot if keys else None,
        }

    body = ["thorax"]
    if texture(p["abdomen"]).getbbox():
        body.append("abdomen")
    else:
        reviews.append("腹部为全透明占位，身体轮廓取头胸件")
    tail = []
    if "tail_cut" in p:
        tail = ["tail_cut"]
    if "abdomen_2" in p:
        if n in (22, 36, 37, 38, 39, 93, 95):
            body.append("abdomen_2")
            if n == 95:
                tail = ["abdomen_3"]
        else:
            tail = ["abdomen_2"]
    foreclaw = rules["body_foreclaws"].get(f"{n:03d}") if not legacy else None
    if foreclaw:
        # These paired pedipalps are attached to the prosoma independently of the face.
        root = p["mandible"]["at"]
        turn = math.radians(foreclaw["turn"])
        for key in ("mandible", "mandible_2"):
            if key not in p:
                continue
            src = p[key]
            x,y = [(a-b)*foreclaw["scale"] for a,b in zip(src["at"],root)]
            name = key.replace("mandible","foreclaw")
            p[name] = dict(src, scale=src["scale"]*foreclaw["scale"],
                           rot=src.get("rot",0)+foreclaw["turn"],
                           at=[root[0]+x*math.cos(turn)-y*math.sin(turn),
                               root[1]+x*math.sin(turn)+y*math.cos(turn)])
            body.append(name)
        reviews.append("成对捕捉螯属于身体两侧的触肢，朝外张开，与步足分别计数")
    add("body", "body", p["thorax"]["at"], body, "身体", False)
    mouth = lookup(rules["mouth_overrides"], n, "咀嚼")
    if not legacy and n in (88,89):
        mouth = "毒爪"
    if not legacy and n in (92,95):
        mouth = "螯肢"
    head = ["head"]
    if "mouth" in p:
        head.append("mouth")
    jaw = "mandible" in p
    head_horn = jaw and (n in (1, 2) or rig.get("horn") == "single") and n != 42
    claw = rig.get("horn") == "claw"
    if jaw and not (head_horn or claw or foreclaw or n == 42):
        head.extend(k for k in ("mandible", "mandible_2") if k in p)
    add("head", "neck", p["head"]["at"], head, "头", False, [mouth])
    if not legacy:
        scale = rules["harmony"]["canvas_body_px"] / rig["body"]
        front, width = neck_socket(p["thorax"], scale, rules["neck_fit"]["socket_depth"] * rig["body"]*scale)
        slots["head"].update(width=round(width,4), front_y=round(front,4), width_source="thorax_cross_section")
        tile, _ = render_part(p["head"], (0,0), 1)
        l,_,r,_ = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0).getbbox()
        plugs["head"]["face_width"] = r-l
        chest, _ = render_part(p["thorax"], (0,0), 1)
        l,_,r,_ = chest.getchannel("A").point(lambda a: 255 if a >= 48 else 0).getbbox()
        slots["body"]["thorax_width"] = r-l
        if foreclaw:
            plugs["head"]["tags"].remove("螯钳")
            plugs["body"]["tags"].append("螯钳")
    head_at = p["head"]["at"]
    head_top = texture(p["head"]).getbbox()
    head_len = (head_top[3] - head_top[1]) * p["head"]["scale"]
    eta = plus(head_at, [0, -head_len * 0.66])
    hk = ["head_horn"] if n == 97 else ["mandible"] if head_horn else []
    add("H", "head_horn", p[hk[0]]["at"] if hk else eta, hk, "头角", legacy and n == 2, ["角"])
    ck = ["thoracic_horn"] if n in (1, 2) else ["mandible"] if n == 42 else []
    add("C", "chest_horn", p[ck[0]]["at"] if ck else head_at, ck, "胸角", False, ["角"])
    ak = next((k for k in ("antenna", "antenna_pair") if k in p), None)
    add(
        "A",
        "antenna",
        p[ak]["at"] if ak else plus(eta, [head_len * 0.28, 0]),
        [ak] if ak else [],
        "触肢" if not legacy and n in (82,83,84,86) else "触须",
        ak == "antenna",
    )
    last = p[next(key for key in reversed(body) if not key.startswith("foreclaw"))]
    box = texture(last).getbbox()
    end = plus(last["at"], local(last, last.get("tip", [(box[0] + box[2]) / 2, box[3] - 2])))
    add("T", "tail", p[tail[0]]["at"] if tail else end, tail, "尾件", False)
    add("D", "ornament", p.get("prop", {}).get("at", head_at), ["prop"] if "prop" in p else [], "饰件", False)
    legs = (["mandible"] if claw else []) + rig["legs"]
    if n == 88 and not legacy:
        # The painted rig samples ten stations, including a distinct terminal leg.
        # Interpolate their roots along the same flank, keeping the terminal art last.
        original = legs
        legs = []
        for i in range(21):
            position = i * (len(original) - 1) / 20
            lo = int(position)
            hi = min(lo + 1, len(original) - 1)
            left, right = p[original[lo]], p[original[hi]]
            source = original[min(round(position), len(original)-2)] if i < 20 else original[-1]
            at = [round(a + (b-a)*(position-lo), 2) for a,b in zip(left["at"], right["at"])]
            name = f"walking_leg_{i+1}"
            p[name] = dict(p[source], at=at)
            legs.append(name)
    leg_override = lookup(rules["leg_overrides"], n, {})
    for i, k in enumerate(legs):
        which = "first" if i == 0 else "last" if i == len(legs) - 1 else "mid"
        kind = {"first": "leg_front", "last": "leg_hind", "mid": "leg_mid"}[which]
        inferred = (
            "捕捉足" if k == "mandible" else "跳跃足" if motion == "hopper" and which == "last" else "行走足"
        )
        legtype = leg_override.get(which, inferred)
        if legtype != inferred:
            reviews.append(f"L{i + 1} {inferred} → {legtype}")
        keys = [k] if k != "mandible" else [q for q in ("mandible", "mandible_2", "mandible_3") if q in p]
        if i == 0 and not legacy and f"{n:03d}" in rules["front_leg_turn"]:
            p[k]["rot"] = p[k].get("rot",0) + rules["front_leg_turn"][f"{n:03d}"]
        add(
            f"L{i + 1}",
            kind,
            p[k]["at"],
            keys,
            legtype,
            True,
            ["足"] + (["长足"] if n in (48, 70, 71, 84, 89) else []),
        )
        if i == 0 and not legacy and includes(rules["front_leg_flank_species"], n):
            # The original legs hinge under the face. Seat them on the prothoracic flank.
            tile,(x,y) = render_part(p["thorax"],(0,0),scale)
            mask = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0)
            row = round(max(slots["L1"]["at"][1], front + rig["body"]*0.055)*scale)
            _,right = section(mask,row-y)
            slots["L1"]["at"] = [round((x+right-2)/scale,2),round(row/scale,2)]
            reviews.append("第一对足由面甲下移到前胸侧缘")
    if insect:
        fore = {
            "stag": "鞘翅",
            "beetle": "鞘翅",
            "horn": "鞘翅",
            "butterfly": "鳞翅",
            "hopper": "革翅",
            "mantis": "革翅",
            "waterbug": "半鞘翅",
        }.get(motion, "膜翅")
        rear = "鳞翅" if motion == "butterfly" else "膜翅"
        override = lookup(rules["wing_overrides"], n)
        rearward = False
        for i, (k, kind, typ) in enumerate(
            [("elytron", "wing_front", fore), ("hindwing", "wing_hind", rear)]
        ):
            if k in p and override and typ != override[i]:
                reviews.append(f"W{i + 1} {typ} → {override[i]}（{override[2]}）")
                typ = override[i]
            # Interpolate the middle/posterior thorax behind the first leg.
            leg = p[legs[min(i + 1, len(legs) - 1)]]["at"]
            estimated = [abs(leg[0]) * 0.54, leg[1] - rig["body"] * 0.045]
            at = p[k]["at"] if k in p else estimated
            add(
                f"W{i + 1}",
                kind,
                at,
                [k] if k in p else [],
                typ,
                True,
                [] if typ == "退化翅" else ["活动翅"],
                hidden=i == 1 and not rig.get("wings_spread", False),
            )
            if not legacy and k in p:
                if i == 0 and typ not in rules["folded_wing_types"]:
                    rearward = rests_over_back(parts[k], rules["folded_wing_rear_to_side"])
                folded = typ in rules["folded_wing_types"] or rearward
                plugs[f"W{i+1}"]["pose"] = "folded" if folded or plugs[f"W{i+1}"]["hidden_rest"] else "spread"
    elif not legacy:
        for i, at in enumerate(rules["borrowed_wing_roots"][f"{n:03d}"]):
            slot = f"W{i+1}"
            add(slot, ("wing_front", "wing_hind")[i], at, [], None, True)
            slots[slot]["borrowed"] = True
    if not legacy:
        # Record a real point on each thoracic flank even for empty receiving sockets.
        chest = p["thorax"]
        tile, (x, y) = render_part(chest, [v*scale for v in chest["at"]], scale)
        mask = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0)
        for slot in ("W1", "W2"):
            socket = slots[slot]
            target = socket["at"][1]*scale-y
            rows = sorted(range(mask.height), key=lambda j: abs(j-target))
            for j in rows:
                left, right = section(mask, j)
                if right-left >= 4 and x+right > 2:
                    socket["shoulder"] = [round((x+right-1)*rules["wing_root"]["shoulder_fraction"]/scale, 4),
                                          round((j+y)/scale, 4)]
                    break
            if "shoulder" not in socket:
                raise ValueError((n, slot, "empty thorax"))
    return {
        "name": item["name"],
        "rig": item["rig"],
        "body": rig["body"],
        "front": rig["front"],
        "motion": motion,
        "insect": insect,
        "leg_pairs": len(legs),
        "slots": slots,
        "plugs": plugs,
        "pieces": parts,
        "reviews": reviews,
    }


def build(legacy=False, destination=ATLAS):
    items = read(ROOT / "config/items_v2.json")["items"]
    rules = read(RULES)
    motion_source = (ROOT / "ui/components/insect_motion.gd").read_text("utf8")

    def motion_table(name):
        return json.JSONDecoder().raw_decode(motion_source.split("const " + name + " := ", 1)[1])[0]

    named, shapes = motion_table("NAME_KIND"), motion_table("SHAPE_KIND")
    species = {}
    for f in sorted(PARTS.glob("*_rig.json")):
        key = f.stem.removesuffix("_rig")
        species[key] = annotate(read(f), items[key], int(key[-3:]), rules, legacy)
        row = species[key]
        if not legacy:
            catalog_layers(row, rules, assign=True)
        row["action_shape"] = named.get(row["name"], shapes.get(items[key]["insect"]["shape"], row["motion"]))
    if len(species) != 100:
        raise ValueError("Expected 100 current layouts")
    # One line per plug / socket / piece, so individual corrections have reviewable diffs.
    with destination.open("w", encoding="utf8", newline="\n") as out:
        out.write('{"version": 1, "species": {\n')
        for index, (key, row) in enumerate(species.items()):
            out.write(("," if index else "") + json.dumps(key) + ": {\n")
            for i, (k, v) in enumerate(row.items()):
                if i:
                    out.write(",\n")
                out.write(json.dumps(k) + ": ")
                if isinstance(v, dict):
                    out.write(
                        "{\n"
                        + ",\n".join(
                            json.dumps(label) + ": " + json.dumps(entry, ensure_ascii=False)
                            for label, entry in v.items()
                        )
                        + "\n}"
                    )
                else:
                    out.write(json.dumps(v, ensure_ascii=False))
            out.write("\n}")
        out.write("\n}}\n")
    return species


if __name__ == "__main__":
    limit_batch()
    build()
