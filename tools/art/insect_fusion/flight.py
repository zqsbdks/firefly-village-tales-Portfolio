"""从已装配的配方计算翼载，重建独立飞行查表，保留外观包指纹。"""
import json
import hashlib
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[3]
CONFIG = ROOT / "config"
TABLE = CONFIG / "insect_fusion_flight.json"
TIERS = ("none", "weak", "full")


def measure(species, rules):
    from fusion_data import texture
    measurements = {}
    for key, row in species.items():
        areas = {}
        for slot in ("body", "W1", "W2"):
            plug = row["plugs"].get(slot, {})
            pieces = [row["pieces"][name] for name in plug.get("pieces", [])]
            areas[slot] = sum(sum(texture(p).getchannel("A").histogram()[rules["alpha_min"]:])
                              * p["scale"]**2 for p in pieces) * (2 if plug.get("paired") else 1)
        measurements[key] = areas
    return measurements


def native_reference(key, grade, parts, species, areas, rules):
    wings = sum(areas[key][s] * parts[s]["factor"]**2 for s in ("W1","W2")
                if parts.get(s,{}).get("source") and species[key]["plugs"][s]["can_fly"])
    load = rules["grade_load"][grade-1]
    return areas[key]["body"] * parts["body"]["factor"]**2 * load / wings if wings else 0


def tier_for(parts, ids, grade, species, measure, references, rules):
    host = ids[parts["body"]["donor"]]
    body_area = measure[host]["body"] * parts["body"]["factor"]**2
    support = 0.0
    for slot in ("W1", "W2"):
        part = parts.get(slot, {})
        source = part.get("source")
        if not source:
            continue
        donor = ids[part["donor"]]
        plug = species[donor]["plugs"][source]
        if not plug["can_fly"]:
            continue
        wing = measure[donor][source] * part["factor"]**2
        support += wing * rules["lift"].get(plug["type"], 0) * references[donor]
    if not species[host]["insect"]:
        support *= rules["borrowed_efficiency"]
    ratio = support / (body_area * rules["grade_load"][grade-1])
    return sum(ratio >= rules["thresholds"][t] for t in TIERS[1:])


def wing_parts(body, ctx, wing):
    slots = body["slots"]
    return {s: body["recipes"][ctx["p"][slots.index(s)][0 if s == "body" else wing]][0]
            for s in ("body", "W1", "W2") if s in slots}


def rebuild(geometry=CONFIG / "insect_fusion_lookup.zip", output=TABLE):
    from fusion_data import read
    rules = read(CONFIG / "insect_fusion_rules.json")["flight"]
    species = read(CONFIG / "insect_fusion_parts.json")["species"]
    areas = measure(species, rules)
    result = {"version": 1, "geometry_sha256": hashlib.sha256(geometry.read_bytes()).hexdigest(),
              "tiers": TIERS, "species": {}}
    with ZipFile(geometry) as lookup:
        parents = json.loads(lookup.read("meta.json"))["parents"]
        references = {}
        def body_for(key):
            return json.loads(lookup.read(f"body{key[-3:]}_001_100.json"))
        for key in species:
            body = body_for(key)
            native = wing_parts(body, body["pairs"][str(int(key[-3:]))][0][0], 0)
            # 每种翅用其原生躯干、体型档校准。折叠后翅仍按整片实色面积计。
            references[key] = native_reference(key, parents[key]["grade"], native, species, areas, rules)
        for key in species:
            body = body_for(key)
            rows = []
            for other in sorted(species):
                profiles = body["pairs"][str(int(other[-3:]))]
                codes = []
                for heads in profiles:
                    for wing in (0, 1):
                        parts = wing_parts(body, heads[0], wing)
                        assert parts == wing_parts(body, heads[1], wing), "翅膀配方受头部影响"
                        codes.extend(str(tier_for(parts, [key,other], g, species, areas, references, rules))
                                     for g in range(1, 6))
                rows.append("".join(codes))
            wing_bit = body["slots"].index("W1") if "W1" in body["slots"] else -1
            native = int(rows[int(key[-3:])-1][parents[key]["grade"]-1])
            result["species"][key] = {"native": TIERS[native], "wing_bit": wing_bit, "pairs": rows}
    staged = output.with_suffix(".tmp")
    staged.write_text(json.dumps(result, ensure_ascii=False, separators=(",", ":"))+"\n", encoding="utf8")
    staged.replace(output)


def lookup_tier(table, parents, owner, mask, profile, grade):
    row = table["species"][parents[owner]["id"]]
    wing = (mask >> row["wing_bit"]) & 1 if row["wing_bit"] >= 0 else 0
    pair = row["pairs"][int(parents[1-owner]["id"][-3:])-1]
    return table["tiers"][int(pair[(2*profile + wing)*5 + grade-1])]


if __name__ == "__main__":
    rebuild()
