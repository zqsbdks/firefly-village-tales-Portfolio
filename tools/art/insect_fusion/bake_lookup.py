"""Bake independently selectable sockets, alpha intersections and front-to-back visibility.

Each shard is a bounded work unit. Pack validated shards in body order for random access.
"""
import argparse
import colorsys
import hashlib
import itertools
import json
import random
import time
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

import numpy as np
from PIL import Image, ImageChops

from annotate import trim_rig
from assemble import Fusion, SCALES
from battle_rig import png
from dorsal import catalog_layers
from fusion_data import PARTS, ROOT, limit_batch, minus, read, slot_order, texture, times
from flight import rebuild as rebuild_flight
from render import render, solid

WORK = ROOT / ".test_runs/fusion38"
TABLE = ROOT / "config/insect_fusion_lookup.zip"
SKINS = ROOT / "config/insect_fusion_skins.zip"


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


class Pool:
    def __init__(self):
        self.ids = {}
        self.rows = []

    def add(self, value):
        key = compact(value)
        if key not in self.ids:
            self.ids[key] = len(self.rows)
            self.rows.append(value)
        return self.ids[key]


def small_mask(image):
    bounds = image.getbbox()
    if bounds is None:
        return None
    return (bounds, image.crop(bounds))


def overlap(a, b):
    (ax, ay, ar, ab), am = a
    (bx, by, br, bb), bm = b
    x, y, r, d = max(ax, bx), max(ay, by), min(ar, br), min(ab, bb)
    if x >= r or y >= d:
        return 0
    left = am.crop((x-ax, y-ay, r-ax, d-ay))
    right = bm.crop((x-bx, y-by, r-bx, d-by))
    return ImageChops.multiply(left, right).histogram()[255]


@lru_cache(maxsize=2048)
def dominant(file_key, spec_json):
    spec = json.loads(spec_json)
    image = texture(spec).copy()
    image.thumbnail((48, 48))
    pixels = np.asarray(image)
    rgb = pixels[:, :, :3][pixels[:, :, 3] >= 48]
    if not len(rgb):
        return -1
    # Most populated 32-level RGB cube; average its actual samples before HSV conversion.
    bins = rgb.astype(int) // 32
    keys = bins @ [64, 8, 1]
    color = rgb[keys == np.bincount(keys).argmax()].mean(axis=0) / 255
    h, s, v = colorsys.rgb_to_hsv(*color)
    return -1 if s < 0.18 or v < 0.12 else int(h * 360 + 0.5) % 360


class Capture:
    def __init__(self, engine, host, pool, collars):
        self.engine = engine
        self.host = host
        self.pool = pool
        self.collars = collars
        self.native = {}
        self.cache = {}

    def begin(self, slot, plan):
        part = plan["parts"][slot]
        owner = plan["parents"][part["donor"]]["id"]
        head = plan["parts"]["head"]
        depends = slot in ("H", "A", "L1") or (slot.startswith("L") and
            self.host["pieces"]["thorax"]["file"] == self.host["pieces"]["head"]["file"])
        head_id = plan["parents"][head["donor"]]["id"] if depends else ""
        key = (slot, owner, compact(part), head_id, compact(head) if depends else "")
        cache = self.native if not part["donor"] and (not depends or not head["donor"]) else self.cache
        self.pending = cache, key, part, owner
        if key in cache:
            record, surface = cache[key]
            self.options[slot] = record
            return surface
        return None

    def finish(self, layers, rows, checks, gaps, extent, right, uncovered_sq, surface):
        cache, key, part, owner = self.pending
        slot = key[0]
        species = self.engine.catalog[owner]
        plug = species["plugs"][part["source"]]
        # Keep the corrected piece positions and actual collar tiles for the existing Godot rig.
        joints, seams = [], []
        orders = {id(tile):z for z,tile,_ in layers}
        for _, name, src, at, _, _ in rows:
            if name == "collar":
                seams.append([self.collars.add(png(src)), *at, orders[id(src)]])
            else:
                joint = [*(round(v, 7) for v in at), src["dorsal_z"]]
                if slot in ("W1", "W2"):
                    joint.append([round(v, 7) for v in src["pivot"]])
                joints.append(joint)
        packed = [part, joints, seams, round(max(gaps, default=0), 3), round(extent*10000),
                  sorted({c["kind"] for c in checks}), uncovered_sq]
        # Layer masks are transient. Only disjoint area totals enter the runtime table.
        channels = []
        source_layers = iter(layers)
        if not plug["hidden_rest"] or part.get("exposed"):
            for _, name, src, _, _, paired in rows:
                if name == "collar":
                    next(source_layers)
                    continue
                tiles = [next(source_layers) for _ in range(2 if paired else 1)]
                z = tiles[0][0]
                x = min(at[0] for _, _, at in tiles)
                y = min(at[1] for _, _, at in tiles)
                r = max(at[0]+im.width for _, im, at in tiles)
                b = max(at[1]+im.height for _, im, at in tiles)
                mask = Image.new("L", (r-x, b-y))
                for _, im, at in tiles:
                    mask.paste(255, (at[0]-x, at[1]-y), solid(im))
                m = small_mask(mask)
                if m:
                    (l,t,r,b), crop = m
                    hue = dominant(name, compact(species["pieces"][name]))
                    channels.append((z, (l+x,t+y,r+x,b+y), crop, hue, name))
        right = small_mask(right) if right is not None else None
        record = (self.pool.add(packed), channels, right)
        cache[key] = record, surface
        self.options[slot] = record


def visibility(options):
    # The number of slots is <= 23. Encode which foreign/native choices expose
    # a region, instead of storing pixels or enumerating 2**slots possible insects.
    n = len(options)
    layers = []
    for index, pair in enumerate(options):
        for donor, (_, channels, _) in enumerate(pair):
            if pair[0][0] == pair[1][0] and donor:
                continue
            fixed = pair[0][0] == pair[1][0]
            for order, (z, bounds, mask, hue, name) in enumerate(channels):
                layers.append((z, index, order, donor, fixed, bounds, mask, hue, name))
    xmax = max(layer[5][2] for layer in layers)
    ymax = max(layer[5][3] for layer in layers)
    xmin = min(layer[5][0] for layer in layers)
    ymin = min(layer[5][1] for layer in layers)
    blocked = np.zeros((ymax-ymin, xmax-xmin), dtype=np.uint64)
    invisible = np.uint64(1 << (2*n))
    low = (1 << n)-1
    terms = []
    raw = []
    for _, i, _, d, fixed, (x,y,r,b), mask, hue, name in sorted(layers, key=lambda x:x[:4], reverse=True):
        region = blocked[y-ymin:b-ymin, x-xmin:r-xmin]
        solid_pixels = np.asarray(mask) != 0
        bit = 1 << i
        # To see this component, all upper elements must be absent and this one present.
        require = 0 if fixed else bit << (n if d else 0)
        values = region[solid_pixels] | np.uint64(require)
        filtered = values[((values & invisible) == 0) & (((values >> np.uint64(n)) & values & np.uint64(low)) == 0)]
        counts, areas = np.unique(filtered, return_counts=True)
        oral = int(name.startswith(("mandible", "mouth")) and i == 1)
        for cond, area in zip(counts.tolist(), areas.tolist()):
            terms.append([i, cond & low, cond >> n, hue, area, oral])
        raw.append([i, -1 if fixed else d, int(solid_pixels.sum())])
        # For a lower layer to survive, this one must be absent.
        region[solid_pixels] |= invisible if fixed else np.uint64(bit << (0 if d else n))
    return terms, raw


def context(options, slots):
    legs = [(i,pair) for i,pair in enumerate(options) if slots[i].startswith("L")]
    conflicts = []
    for (i, first), (j, second) in itertools.combinations(legs, 2):
        for a,b in itertools.product(range(2), repeat=2):
            left, right = first[a][2], second[b][2]
            if not left or not right:
                continue
            area = min(left[1].histogram()[255], right[1].histogram()[255])
            if overlap(left, right) * 5 > area * 4:
                conflicts.append([i,a,j,b])
    terms, raw = visibility(options)
    return {"p":[[v[0] for v in pair] for pair in options], "clash":conflicts, "visible":terms, "raw":raw}


def bake_body(engine, idx, start, stop):
    for species in engine.catalog.values():
        catalog_layers(species, engine.rules)
    t = time.monotonic()
    keys = list(engine.catalog)
    host_id = keys[idx-1]
    host = engine.catalog[host_id]
    slots = sorted(host["slots"], key=slot_order)
    pool, collars = Pool(), Pool()
    capture = Capture(engine, host, pool, collars)
    empty = [(pool.add([{"donor":d,"source":None},[],[],0,0,[],0]), [], None) for d in (0,1)]
    data = {}
    for other_idx in range(start, stop+1):
        other_id = keys[other_idx-1]
        parents = [engine.parent(host_id), engine.parent(other_id)]
        capture.cache.clear()
        profiles = []
        for ratio in engine.rules["harmony"]["scale_profiles"]:
            heads = []
            for head in range(2):
                variants = []
                for side in range(2):
                    locks = {s:side for s in slots if not s.startswith("L") or
                             engine._candidate(host,s,host["slots"][s],engine.catalog[parents[side]["id"]])}
                    # An incompatible foreign leg always falls back to its native leg.
                    locks.update({s:0 for s in slots if s.startswith("L") and s not in locks})
                    for dependent in engine.rules["organ_owner"]:
                        locks.pop(dependent, None)
                    locks.update(body=0,head=head)
                    plan = engine.assemble(parents, 0, locks=locks, version=3, profile=ratio)
                    capture.options = {}
                    render(plan, engine.catalog, engine.rules, [], capture)
                    variants.append([capture.options.get(s,empty[plan["parts"][s]["donor"]]) for s in slots])
                heads.append(context(list(zip(*variants)), slots))
            profiles.append(heads)
        data[str(other_idx)] = profiles
    out = dict(slots=slots,recipes=pool.rows,collars=collars.rows,pairs=data)
    path = WORK / "shards" / f"body{idx:03d}_{start:03d}_{stop:03d}.json"
    path.parent.mkdir(parents=True,exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_text(compact(out),encoding="utf8")
    temp.replace(path)
    return round(time.monotonic()-t,1)


def rescue_masks(data, heads, rng, threshold, gap_px):
    slots = data["slots"]
    bits = [i for i,s in enumerate(slots) if s not in ("body","W2","A","H","C") and
            (s == "head" or any(ctx["p"][i][0] != ctx["p"][i][1] for ctx in heads))]
    def certify(mask):
        for slot in ("A","H"):
            mask |= ((mask >> 1) & 1) << slots.index(slot)
        if "W1" in slots and mask & (1 << slots.index("W1")):
            mask |= 1 << slots.index("W2")
        ctx = heads[(mask>>1)&1]
        rows = [data["recipes"][p[(mask>>i)&1]] for i,p in enumerate(ctx["p"])]
        if any(row[5] or row[6] * max(SCALES)**2 > gap_px**2 for row in rows):
            return
        if any((mask>>i)&1 == a and (mask>>j)&1 == b for i,a,j,b in ctx["clash"]):
            return
        areas = [0,0]
        for i,n,f,_,area,_ in ctx["visible"]:
            if not mask & n and mask & f == f:
                areas[rows[i][0]["donor"]] += area
        if max(areas) < threshold*sum(areas):
            return mask
    all_bits = sum(1<<i for i in bits)
    initial = [1<<i for i in bits] + [all_bits ^ (1<<i) for i in bits]
    initial.extend(rng.getrandbits(len(slots)) & all_bits for _ in range(120))
    found = []
    for mask in initial:
        safe = certify(mask)
        if safe is not None and safe not in found:
            found.append(safe)
            if len(found) == 4:
                break
    # For large millipedes, reverse-body certificates also guarantee termination.
    # The all-pair sweep verifies coverage across both bodies and all scale profiles.
    if not found and len(bits) <= 13:
        for choices in itertools.product((0,1),repeat=len(bits)):
            safe = certify(sum(v<<i for v,i in zip(choices,bits)))
            if safe is not None:
                found.append(safe)
                break
    return found


def skin_patches(species):
    patches = {}
    for name,spec in species["pieces"].items():
        entry = {}
        if "cut" in spec or "dorsal_repair" in spec:
            entry["png"] = png(texture(spec))
        if "knee" in spec and "tip" in spec:
            # Same bisector and two-pixel overlap as InsectRig._cut.
            image = texture(spec)
            root,knee,tip = [np.array(spec[k],dtype=float) for k in ("pivot","knee","tip")]
            def normalized(vector):
                return vector / (np.linalg.norm(vector) or 1.)
            normal = normalized(normalized(knee-root) + normalized(tip-knee))
            if not normal.any(): normal = normalized(tip-root)
            y,x = np.ogrid[:image.height,:image.width]
            distance = (x+0.5-knee[0])*normal[0] + (y+0.5-knee[1])*normal[1]
            entry["halves"] = []
            for invisible in (distance > 2, distance < -2):
                rgba = np.array(image)
                rgba[:,:,3][invisible] = 0
                entry["halves"].append(png(Image.fromarray(rgba)))
        if entry: patches[name] = entry
    return patches


def native_layout(engine, key, registration=None):
    """Keep the native action bones and belly skins in their original rig units."""
    row = engine.catalog[key]
    original = read(PARTS / (key + "_rig.json"))
    parent = engine.parent(key)
    plan = engine.assemble([parent, parent], 0, locks=dict.fromkeys(row["slots"], 0), version=3, profile=1.)
    rows, stack = [], []
    render(plan, engine.catalog, engine.rules, rows, layer_stack=stack)
    orders = {id(tile): z for _, z, tile, _ in stack}
    unit = row["body"] / plan["body_px"]
    rest = trim_rig(original, int(key[-3:]), [])
    parts = {k: v for k,v in original["parts"].items() if "belly" in k or k in ("abdomen_tucked", "abdomen_2_up")}
    extras = []
    # Keep native limb numbering and proportions, including the eye stalks and long snouts.
    stations = {round(i*20/9)+1: name for i,name in enumerate(original["legs"])} if key.endswith("_088") else {}
    shared_head = not original["parts"]["head"].get("file")
    replacement = row["pieces"]["head"]["file"].endswith("_rig_head_dorsal.png")
    for slot, name, spec, at, factor, paired in rows:
        node = name
        attached = None
        if name == "collar":
            if slot not in ("W1", "W2") and not (replacement and slot == "head"):
                continue
            node = "seam_" + str(len(extras))
            part = {"file":"", "png":png(spec), "scale":unit, "pivot":[0,0], "dorsal_z":orders[id(spec)]}
            at = times(at, unit)
            attached = "thorax"
        elif slot in ("W1", "W2") or (replacement and slot in ("head","A","H")):
            part = dict(spec, scale=spec["scale"]*factor*unit)
            at = times(at, unit)
        else:
            if slot.startswith("L") and stations:
                if int(slot[1:]) not in stations:
                    continue
                node = stations[int(slot[1:])]
            raw_name = node.replace("foreclaw", "mandible")
            updated = (key.endswith("_001") and slot in ("head","H","A")) or (key.endswith("_002") and slot == "H")
            corrected = row["pieces"][name] if updated else rest[raw_name]
            part = dict(corrected, dorsal_z=spec["dorsal_z"])
            if slot == "C" and name == "mandible":
                node, attached = "native_chest_horn", "thorax"
            if key.endswith("_002") and slot == "H":
                node, attached = "native_head_horn", "head"
            at = part["at"]
            if name == "head" and shared_head:
                # A cephalothoracic plate is continuous with its original shell. Moving
                # its upper half at idle would tear the native horseshoe crab in two.
                node, attached = "native_face", "thorax"
                parts["head"] = original["parts"]["head"].copy()
        if name != "collar":
            if "cut" in part or "dorsal_repair" in part:
                part["skin_patch"] = name
            if slot in ("C","D","H","A","T") and name not in ("antenna","mandible","abdomen_2","abdomen_3"):
                attached = "head" if slot in ("A","H") else ("abdomen" if slot == "T" else "thorax")
            if node in ("antenna","mouth","mandible") and not (slot.startswith("L") and original.get("horn") == "claw"):
                at = minus(at, parts["head"]["at"])
        if attached:
            extras.append({"key":node,"parent":attached,"paired":paired,"z":0})
        part["at"] = at
        parts[node] = part
    if "abdomen" not in parts:
        parts["abdomen"] = original["parts"]["abdomen"]
    layout = {"parts":parts, "extras":extras, "leg_base":[0]*len(original["legs"]), "dorsal_order":True}
    # A newly accepted dorsal head has its own registration. Refit from that artwork.
    corrections = {} if replacement else (registration or {}).get(key[-3:], {})
    for name, correction in corrections.items():
        skin = parts[name]
        if "file" in correction:
            for field in ("skin_patch","cut","complement","dorsal_repair"):
                skin.pop(field,None)
        skin.update(correction)
    return layout


def pack():
    engine = Fusion()
    target = TABLE.with_suffix(".tmp")
    def put(archive, name, payload):
        item = ZipInfo(name)
        item.compress_type = ZIP_DEFLATED
        archive.writestr(item, payload)
    skins_target = SKINS.with_suffix(".tmp")
    with ZipFile(skins_target,"w") as skins:
        for key,row in engine.catalog.items():
            put(skins,"skin"+key[-3:]+".json",compact(skin_patches(row)))
    with ZipFile(target,"w") as archive:
        meta = {"version":3, "atlas":engine.catalog_hash, "grade_mm":engine.grade_mm,
                "parents":{k:engine.parent(k) for k in engine.catalog}, "unique":sorted(engine.unique)}
        meta["skins_sha256"] = hashlib.sha256(skins_target.read_bytes()).hexdigest()
        put(archive,"meta.json", compact(meta))
        certified = set()
        registration = read(ROOT/"config/insect_native_registration.json")
        for i in range(1,101):
            put(archive, f"native{i:03d}.json", compact(native_layout(engine, f"insect_v3_{i:03d}", registration)))
            coverage = set()
            for path in sorted((WORK / "shards").glob(f"body{i:03d}_*.json")):
                data = read(path)
                ids = set(map(int,data["pairs"]))
                if coverage & ids:
                    raise ValueError("overlapping shards")
                coverage |= ids
                data["rescue"] = {k:[rescue_masks(data,heads,random.Random(i*100+int(k)),engine.rules["harmony"]["one_sided_threshold"],engine.rules["review"]["gap_px"])
                                     for heads in profiles] for k,profiles in data["pairs"].items()}
                certified.update(tuple(sorted((i,int(k)))) for k,profiles in data["rescue"].items() if any(profiles))
                put(archive,path.name,compact(data))
            if coverage != set(range(1,101)):
                raise ValueError(f"incomplete body {i}")
        if len(certified) != 5050:
            raise ValueError("missing safe recovery for at least one possible parent pair")
        put(archive,"index.json",compact([n for n in archive.namelist() if n.startswith("body")]))
    for path in (target, skins_target):
        if path.stat().st_size >= 50_000_000:
            raise ValueError(f"{path.name} exceeds the 50 MB limit")
        with ZipFile(path) as archive:
            if bad := archive.testzip():
                raise ValueError(f"{path.name} failed CRC for {bad}")
    skins_target.replace(SKINS)
    target.replace(TABLE)
    rebuild_flight(TABLE, TABLE.with_name("insect_fusion_flight.json"))


def bake_all(jobs):
    def batch(i):
        args = [sys.executable, __file__, "--body", str(i)]
        result = subprocess.run(args, capture_output=True, timeout=305)
        if result.returncode:
            raise ValueError((i, result.stderr.decode(errors="replace")))
        print(f"{i:03d} {result.stdout.decode().strip()} s", flush=True)
    with ThreadPoolExecutor(jobs) as workers:
        list(workers.map(batch, range(1,101)))
    pack()


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--body", type=int)
    cli.add_argument("--start", type=int, default=1)
    cli.add_argument("--stop", type=int, default=100)
    cli.add_argument("--pack",action="store_true")
    cli.add_argument("--all",type=int,metavar="JOBS")
    args=cli.parse_args()
    if args.all:
        bake_all(args.all)
    elif args.pack:
        limit_batch()
        pack()
    else:
        limit_batch()
        print(bake_body(Fusion(), args.body,args.start,args.stop))
