"""Deterministic offline assembly. A frozen plan contains everything needed to draw it again."""

import argparse
import hashlib
import math
import random
from statistics import mean, median
from flight import TIERS, measure, native_reference, tier_for

from fusion_data import (
    ATLAS,
    ROOT,
    RULES,
    limit_batch,
    local,
    minus,
    plus,
    read,
    save,
    slot_order,
    texture,
    times,
)

GRADES = ["tiny", "small", "medium", "large", "huge"]
SCALES = [0.55, 0.75, 1.0, 1.25, 1.5]


class Fusion:
    def _flight_tier(self, parts, parents, grade):
        rules = self.rules["flight"]
        if not self.flight_areas:
            self.flight_areas = measure(self.catalog,rules)
        ids = [p["id"] for p in parents]
        for key in ids:
            if key not in self.flight_references:
                p = self.parent(key)
                native = self.assemble([p,p],0,locks=dict.fromkeys(self.catalog[key]["slots"],0),
                                       profile=1.0,version=3,parts_only=True)
                self.flight_references[key] = native_reference(key,p["grade"],native,self.catalog,self.flight_areas,rules)
        return TIERS[tier_for(parts,ids,grade,self.catalog,self.flight_areas,self.flight_references,rules)]

    @classmethod
    def legacy(cls):
        """Reconstruct the original atlas for explicit first/second-round replays."""
        from pathlib import Path
        from tempfile import TemporaryDirectory
        from annotate import build

        with TemporaryDirectory() as folder:
            path = Path(folder) / "parts.json"
            build(legacy=True, destination=path)
            return cls(path, default_version=2)

    def __init__(self, atlas_path=ATLAS, default_version=3):
        self.default_version = default_version
        self.flight_areas = {}
        self.flight_references = {}
        self.catalog = read(atlas_path)["species"]
        self.catalog_hash = hashlib.sha256(atlas_path.read_text("utf8").encode("utf8")).hexdigest()
        self.rules = read(RULES)
        self.items = read(ROOT / "config/items_v2.json")["items"]
        self.life = read(ROOT / "config/insect_rules.json")
        self.battle = read(ROOT / "config/battle_rules.json")
        moves = self.battle["skills"]
        old = self.life["SKILLS"]
        self.unique = set(moves["UNIQUE"].values()) | {k for k, v in old.items() if v.get("exclusive")}
        if (set(old) | set(moves["SKILLS"])) - self.rules["skills"].keys():
            raise ValueError("Active move catalogue changed. Review part requirements.")
        self.grade_mm = [
            median(
                mean(self.life["LENGTHS_MM"][s["name"]])
                for key, s in self.catalog.items()
                if self.items[key]["insect"]["size"] == grade
            )
            for grade in GRADES
        ]

    def parent(self, key, **individual):
        if key not in self.catalog:
            ids = [k for k, s in self.catalog.items() if s["name"] == key or k[-3:] == key]
            if len(ids) != 1:
                raise ValueError(f"unknown species {key}")
            key = ids[0]
        item = self.items[key]
        name = item["name"]
        ancient = [m for m, s in self.life["SKILLS"].items() if s.get("exclusive") and name in s["species"]]
        learned = self.battle["skills"]["SPECIES"][name][:6]
        result = {
            "id": key,
            "grade": GRADES.index(item["insect"]["size"]) + 1,
            "element": item["insect"]["element"],
            "length_mm": mean(self.life["LENGTHS_MM"][name]),
            "skills": ancient + learned[-(4 - len(ancient)) :],
            "passive": self.battle["passives"]["species"][name]["name"],
        }
        if individual.keys() - {"grade", "length_mm", "skills", "passive"}:
            raise ValueError("unknown parent field")
        result.update(individual)
        if (
            result["grade"] not in range(1, 6)
            or not math.isfinite(result["length_mm"])
            or result["length_mm"] <= 0
        ):
            raise ValueError("invalid size or length")
        return result

    def eligible(self, name, tags, table="skills"):
        # Conjunction of alternatives. Unknown entries are errors, never unrestricted.
        return all(any(t in tags for t in alternatives) for alternatives in self.rules[table][name])

    def _candidate(self, host, slot, socket, data):
        if socket.get("borrowed"):
            plug = data["plugs"].get(slot)
            return slot if data["insect"] and plug and plug["can_fly"] else None
        if not slot.startswith("L"):
            return slot if slot in data["plugs"] else None
        keys = [
            k
            for k, v in data["plugs"].items()
            if k.startswith("L") and v["type"] in self.rules["socket_accepts"][socket["type"]]
        ]
        pos = (int(slot[1:]) - 1) / max(1, host["leg_pairs"] - 1)
        return min(
            keys,
            key=lambda k: abs((int(k[1:]) - 1) / max(1, data["leg_pairs"] - 1) - pos),
            default=None,
        )

    def assemble(self, parents, seed, body=None, locks=None, skills=None, passive=None, version=None, profile=None, parts_only=False):
        version = self.default_version if version is None else version
        if version not in (1, 2, 3):
            raise ValueError("unsupported assembly revision")
        if version == 3 and profile is not None and profile not in self.rules["harmony"]["scale_profiles"]:
            raise ValueError("missing baked scale profile")
        if len(parents) != 2:
            raise ValueError("two parents required")
        locks = dict(locks or {})
        if body is not None:
            if "body" in locks and locks["body"] != body:
                raise ValueError("conflicting body locks")
            locks["body"] = body
        if any(v not in (0, 1) for v in locks.values()):
            raise ValueError("donors are indexed 0/1")

        def stream(slot):
            raw = f"fusion/1/{parents[0]['id']}/{parents[1]['id']}/{seed}/{slot}".encode()
            return random.Random(int.from_bytes(hashlib.sha256(raw).digest(), "big"))

        def pick(slot):
            return locks.get(slot, stream(slot).randrange(2))

        owner = pick("body")
        species = [self.catalog[p["id"]] for p in parents]
        host = species[owner]
        if locks.keys() - host["slots"].keys():
            raise ValueError(f"body lacks slots {locks.keys() - host['slots'].keys()}")
        inherited = self.rules["organ_owner"] if version == 3 else {}
        head_owner = pick("head")
        for slot, parent_slot in inherited.items():
            linked = owner if parent_slot == "body" else head_owner
            if locks.get(slot, linked) != linked:
                raise ValueError(f"{slot} must follow {parent_slot}")
        wing_locks = {locks[k] for k in ("W1", "W2") if k in locks}
        if len(wing_locks) > 1:
            raise ValueError("split wing set")
        wing_donor = next(iter(wing_locks), pick("wings"))
        wings = species[wing_donor]["plugs"]
        if (
            [wings.get(k, {}).get("type") for k in ("W1", "W2")] not in self.rules["wing_sets"]
        ):
            raise ValueError("unregistered wing set")
        grade_sum = sum(p["grade"] for p in parents)
        grade = grade_sum // 2 + (stream("size").randrange(2) if grade_sum % 2 else 0)
        # Within-grade place is the mean of the two parents' relative lengths.
        mm = self.grade_mm[grade - 1] * mean(p["length_mm"] / self.grade_mm[p["grade"] - 1] for p in parents)
        if version == 3 and profile is None:
            ratio = parents[1-owner]["length_mm"] / mm
            profile = min(self.rules["harmony"]["scale_profiles"],key=lambda scale: abs(scale-ratio))
        length = self.rules["harmony"]["canvas_body_px"] if version == 3 else 200 * SCALES[grade - 1]
        base_scale = length / host["body"]
        # Keep the full leg count. Redistribute reversed neighbouring sockets between
        # their two measured neighbours (the ancient millipede L10/L11 are crossed).
        leg_y = [host["slots"][f"L{i+1}"]["at"][1] for i in range(host["leg_pairs"])]
        for i in range(1, len(leg_y) - 2):
            if version >= 2 and leg_y[i] >= leg_y[i + 1]:
                step = (leg_y[i + 2] - leg_y[i - 1]) / 3
                leg_y[i], leg_y[i + 1] = leg_y[i - 1] + step, leg_y[i - 1] + 2 * step
        parts = {}
        for slot in sorted(host["slots"], key=slot_order):
            socket = host["slots"][slot]
            donor = owner if slot == "body" else wing_donor if slot in ("W1", "W2") else pick(slot)

            if slot in inherited:
                donor = owner if inherited[slot] == "body" else head_owner
            source = self._candidate(host, slot, socket, species[donor])
            if source is None and slot.startswith("L"):
                if slot in locks:
                    raise ValueError(f"no compatible leg for locked {slot}")
                donor = owner
                source = self._candidate(host, slot, socket, species[donor])
            if source is None:
                parts[slot] = {"donor": donor, "source": None}
                continue
            data = species[donor]
            plug = data["plugs"][source]
            if plug["type"] not in self.rules["socket_accepts"][socket["type"]]:
                raise ValueError((slot, plug["type"]))
            factor = length / data["body"]
            if donor != owner:
                lo, hi = self.rules["length_ratio_bounds"][socket["type"]]
                ratio = profile if version == 3 else parents[donor]["length_mm"] / mm
                factor *= max(lo, min(hi, ratio))
            limits = self.rules["length_limits"].get("head" if slot == "head" else socket["type"])
            primary = data["pieces"][plug["pieces"][0]]
            box = texture(primary).getbbox()
            unit_extent = max(box[2] - box[0], box[3] - box[1]) * primary["scale"]
            if limits and donor != owner:
                factor = max(limits[0] * length / unit_extent, min(factor, limits[1] * length / unit_extent))
            at = times(socket["at"], base_scale)
            width = socket["width"] * base_scale
            if version == 3 and slot == "head":
                # Preserve the donor's face/thorax proportion on the receiving thorax.
                lo, hi = self.rules["native_face_ratio"]
                target = base_scale * host["slots"]["body"]["thorax_width"] / data["slots"]["body"]["thorax_width"]
                factor = max(lo * target, min(factor, hi * target)) if donor != owner else base_scale
                if donor != owner:
                    factor = min(factor, limits[1] * length / unit_extent)
            if slot in ("A", "H"):
                head = parts["head"]
                receiver = species[head["donor"]]
                native = receiver["slots"][slot]
                at = plus(
                    head["at"], times(minus(native["at"], receiver["slots"]["head"]["at"]), head["factor"])
                )
                width = native["width"] * head["factor"]
                # A merged pair has a centre-line anchor; single-side donors use a lateral socket.
                if plug["paired"] and not receiver["plugs"].get(slot, {}).get("paired", True):
                    at[0] = max(at[0], length * 0.045)
                if not plug["paired"]:
                    at[0] = 0
                if version == 3:
                    factor = min(head["factor"], limits[1] * length / unit_extent)
                if version == 2 and slot == "H" and "大颚" in receiver["plugs"]["head"]["tags"]:
                    # Place the horn over the face plate, behind the moving jaw bases.
                    face = receiver["pieces"]["head"]
                    face_box = texture(face).getbbox()
                    corners = [local(face, (x, y)) for x in face_box[::2] for y in face_box[1::2]]
                    left, right = min(v[0] for v in corners), max(v[0] for v in corners)
                    top, bottom = min(v[1] for v in corners), max(v[1] for v in corners)
                    head_width = (right - left) * head["factor"]
                    bounds = [local(primary, (x, y)) for x in box[::2] for y in box[1::2]]
                    fit = self.rules["forehead_horn"]
                    for axis, cap in enumerate((fit["width_per_head"], fit["height_per_head_width"])):
                        extent = max(v[axis] for v in bounds) - min(v[axis] for v in bounds)
                        factor = min(factor, head_width * cap / max(extent, 1))
                    at = [0, head["at"][1] + (top + (bottom - top) * fit["root_depth"]) * head["factor"]]
            flared = version == 3 and slot in ("W1", "W2") and (plug["pose"] == "spread" or socket.get("borrowed"))
            if flared:
                at = times(socket["shoulder"], base_scale)
            if slot in ("W1", "W2") and donor != owner:
                # Covers close down the midline. A spread wing instead hinges at the shoulder.
                if not flared:
                    if plug["type"] in ("鞘翅", "革翅", "半鞘翅"):
                        at[0] = min(at[0], length * 0.026)
                    elif not socket.get("borrowed"):
                        at[0] = max(at[0], length * 0.04)
                contact_x = local(primary, primary["contact"])[0]
                reach = max(
                    abs(local(primary, (x, y))[0] - contact_x)
                    for x in (box[0], box[2])
                    for y in (box[1], box[3])
                )
                cap = "borrowed_wing_span_max" if version == 3 and socket.get("borrowed") else "wing_span_max"
                max_reach = max(1, length * self.rules[cap] / 2 - abs(at[0]) - length * 0.02)
                factor = min(factor, max_reach / max(1, reach))
            registration = {}
            if version >= 2 and slot.startswith("L"):
                index = int(slot[1:]) - 1
                at[1] = leg_y[index] * base_scale
                pair = parents[owner]["id"][-3:] + "/" + parents[1-owner]["id"][-3:]
                registration = self.rules["leg_registration"].get(pair, {}).get(slot, {})
                if "at" in registration:
                    at = times(registration["at"], length)
                at[1] += registration.get("dy", 0) * length
                crowd = self.rules["crowded_legs"]
                if donor != owner and host["leg_pairs"] >= crowd["min_pairs"]:
                    pitch = min(abs(leg_y[index] - y) * base_scale for i, y in enumerate(leg_y) if i != index)
                    if plug["width"] * factor > pitch * crowd["root_per_pitch"]:
                        factor = min(factor, pitch * crowd["root_per_pitch"] / plug["width"],
                                     pitch * crowd["reach_per_pitch"] / unit_extent)
            plug_width = max(0.1, plug["width"] * factor)
            ratio = max(width / plug_width, plug_width / max(width, 0.1))
            parts[slot] = {
                "donor": donor,
                "source": source,
                "at": [round(v, 4) for v in at],
                "factor": round(factor, 7),
                "socket_width": round(width, 2),
                "plug_width": round(plug_width, 2),
                "collar": (slot == "head" if version == 3 else ratio > self.rules["collar_width_ratio"] and slot != "body"),
            }
            if version == 3 and slot == "head":
                # Keep the oral insertion fixed; cap only unusually long mouthparts.
                for key in plug["pieces"][1:]:
                    oral = data["pieces"][key]
                    l,t,r,b = texture(oral).getbbox()
                    size = max(r-l,b-t)*oral["scale"]*factor
                    if size > length*self.rules["oral_length_max"]:
                        parts[slot].setdefault("piece_scale", {})[key] = length*self.rules["oral_length_max"]/size
            if registration.get("rotation") and donor != owner:
                parts[slot]["rotation"] = registration["rotation"]
            if socket.get("borrowed") and plug["hidden_rest"]:
                # A membrane normally folded under its donor's cover is exposed here.
                parts[slot]["exposed"] = True
        if parts_only:
            return parts
        tier = self._flight_tier(parts,parents,grade) if version == 3 else None
        tags = {"能飞"} if tier in ("weak","full") else set()
        for entry in parts.values():
            if entry["source"] is None:
                continue
            plug = species[entry["donor"]]["plugs"][entry["source"]]
            tags.update(plug["tags"])
            if version < 3 and plug["can_fly"]:
                tags.add("能飞")
        a, b = (p["element"] for p in parents)
        elements = [a] if a == b else stream("elements").choice([[a], [b], [a, b]])
        pool = list(dict.fromkeys(s for p in parents for s in p["skills"]))
        allowed = [s for s in pool if self.eligible(s, tags)]
        excluded = {
            s: [clause for clause in self.rules["skills"][s] if not tags.intersection(clause)]
            for s in pool
            if s not in allowed
        }
        order = allowed[:]
        stream("skills").shuffle(order)
        chosen = [] if skills is None else list(skills)
        if (
            len(chosen) > 4
            or len(set(chosen)) != len(chosen)
            or set(chosen) - set(allowed)
            or len(set(chosen) & self.unique) > 1
        ):
            raise ValueError("invalid inherited move selection")
        fillers = []
        for s in order + self.rules["default_skills"][host["action_shape"]]:
            if len(chosen) == 4:
                break
            if (
                s in chosen
                or (s in self.unique and self.unique.intersection(chosen))
                or not self.eligible(s, tags)
            ):
                continue
            chosen.append(s)
            if s not in pool:
                fillers.append(s)
        if len(chosen) != 4:
            raise ValueError("missing four legal moves")
        options = [p["passive"] for p in parents if self.eligible(p["passive"], tags, "passives")]
        if passive is not None and passive not in options:
            raise ValueError("illegal passive")
        trait = passive or (
            stream("passive").choice(options)
            if options
            else self.rules["default_passives"][host["action_shape"]]
        )
        return {
            "version": version,
            "catalog_sha256": self.catalog_hash,
            "seed": seed,
            "parents": parents,
            "locks": locks,
            "body": owner,
            "grade": grade,
            "length_mm": round(mm, 3),
            "body_px": length,
            "motion": host["motion"],
            "action_shape": host["action_shape"],
            "parts": parts,
            "tags": sorted(tags),
            "elements": elements,
            "allowed": allowed,
            "excluded": excluded,
            "skills": chosen,
            "fillers": fillers,
            "passive": trait,
            "passive_fallback": not options,
            "can_fly": "能飞" in tags,
            **({"flight_tier": tier} if version == 3 else {}),
        }


def main():
    from pathlib import Path

    from render import render

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("a")
    parser.add_argument("b")
    parser.add_argument("seed", type=int)
    parser.add_argument("out", type=Path)
    parser.add_argument("--body", type=int, choices=[0, 1])
    parser.add_argument("--lock", action="append", default=[], metavar="SLOT=0|1")
    parser.add_argument("--raw-v2", action="store_true", help="Inspect an unfiltered second-round assembly")
    args = parser.parse_args()
    engine = Fusion.legacy() if args.raw_v2 else Fusion()
    locks = {k: int(v) for k, v in (s.split("=") for s in args.lock)}
    parents = [engine.parent(args.a), engine.parent(args.b)]
    if args.raw_v2 or args.body is not None or locks:
        plan = engine.assemble(parents,args.seed,args.body,locks) if args.raw_v2 else engine.assemble(parents,args.seed,args.body,locks,version=3,profile=1.)
    else:
        from harmony import Lookup
        lookup = Lookup()
        plan, _, _ = lookup.draw(parents,args.seed)
    save(args.out.with_suffix(".json"), plan)
    render(plan, engine.catalog, engine.rules)[0].save(args.out.with_suffix(".png"))


if __name__ == "__main__":
    limit_batch()
    main()
