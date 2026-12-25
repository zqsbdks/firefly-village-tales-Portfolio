"""Inspect a plan, or regenerate the plates' pixels and compare with the frozen evidence."""

import argparse
import hashlib
import json
import random
from collections import Counter
from copy import deepcopy
from pathlib import Path

from assemble import Fusion
from dorsal import catalog_layers, torso_gap
from fusion_data import REPORT, REPORT38, limit_batch, read, save
from PIL import Image
from render import render
from study import GROUPS, native


def survey_100(engine):
    keys = list(engine.catalog)
    partners = keys.copy()
    random.Random(1911).shuffle(partners)
    survey = []
    for a_key, b_key in zip(keys, partners):
        mixed = engine.assemble([engine.parent(a_key), engine.parent(b_key)], 20261119, body=0)
        _, audit_row = render(mixed, engine.catalog, engine.rules)
        if audit_row["issues"]:
            survey.append({"body": a_key, "other": b_key, "issues": audit_row["issues"]})
    return survey


def grade_matrix(engine):
    """Measure actual assemblies for all ordered parent grades, including the body factor."""
    scales = [0.55, 0.75, 1, 1.25, 1.5]
    rows = []
    for first in range(1, 6):
        for second in range(1, 6):
            parents = [engine.parent("蚂蚁", grade=first), engine.parent("凤蝶", grade=second)]
            counts = Counter()
            for seed in range(32):
                plan = engine.assemble(parents, seed)
                grade = plan["grade"]
                counts[grade] += 1
                host = engine.catalog[parents[plan["body"]]["id"]]
                assert plan["body_px"] == engine.rules["harmony"]["canvas_body_px"]
                assert abs(plan["parts"]["body"]["factor"] * host["body"] - plan["body_px"]) < 0.001
            assert set(counts) == {(first + second) // 2, (first + second + 1) // 2}
            rows.append({"parents": [first, second], "grade_counts": dict(sorted(counts.items()))})
    return rows


def audit(engine):
    atlas = engine.catalog
    for species in atlas.values():
        catalog_layers(species, engine.rules)
        if "abdomen" in species["pieces"]:
            assert torso_gap(species["pieces"], 200/species["body"]) <= 0, species["name"]
    # Deliberately break each independent catalogue obligation.
    baseline = next(iter(atlas.values()))
    for field, invalid in [("layer",None), ("layer_role","antenna"), ("layer_order",baseline["pieces"]["abdomen"]["layer_order"])]:
        broken = deepcopy(baseline)
        piece = broken["pieces"]["thorax"]
        if invalid is None:
            del piece[field]
        else:
            piece[field] = invalid
        try:
            catalog_layers(broken, engine.rules)
        except ValueError:
            continue
        raise AssertionError(("invalid layer annotation accepted", field))
    # Independently read from the 100 whole silhouettes, layout notes and specialist part sheets.
    # 081 is the project's springtail; 099 is the actual flea with empty insect wing sockets.
    no_flight = {
        20,
        48,
        55,
        59,
        62,
        63,
        69,
        76,
        77,
        79,
        80,
        81,
        82,
        83,
        84,
        85,
        86,
        87,
        88,
        89,
        90,
        91,
        92,
        94,
        95,
        97,
        98,
        99,
        100,
    }
    non_insects = set(range(81, 93)) | {94, 95, 98, 100}
    leg_counts = {
        **dict.fromkeys(range(82, 88), 4),
        88: 21,
        89: 11,
        90: 13,
        91: 7,
        92: 4,
        94: 10,
        95: 5,
        98: 16,
        100: 0,
    }
    facts = Counter()
    for key, data in atlas.items():
        n = int(key[-3:])
        planned = native(engine, key)
        if n in non_insects:
            torso, audit_row = render(dict(planned, parts={"body": planned["parts"]["body"]}), atlas, engine.rules)
            scale = planned["body_px"] / data["body"]
            ox, oy = audit_row["origin"]
            for label in ("W1", "W2"):
                x,y = data["slots"][label]["at"]
                for side in (-1,1):
                    assert torso.getpixel((round(ox+side*x*scale), round(oy+y*scale)))[3] >= 48, (key,label,side)
                    facts["借用翅根实色锚点"] += 1
        tags = set(planned["tags"])
        assert ("能飞" in tags) == (n not in no_flight), key
        for slot in ("W1", "W2"):
            assert data["slots"][slot].get("borrowed", False) == (n in non_insects), key
            if n in non_insects:
                assert slot not in data["plugs"] and data["slots"][slot]["native"] is None
        assert data["leg_pairs"] == leg_counts.get(n, 3), key
        facts.update({"飞行": 1, "翅根有无": 1, "足对数": 1})
        for slot, plug in data["plugs"].items():
            assert plug["type"] in engine.rules["socket_accepts"][data["slots"][slot]["type"]], (key, slot)
            assert plug["width"] > 0 and plug["pieces"], (key, slot)
            for k in plug["pieces"]:
                assert data["pieces"][k]["width"] > 0
    check_rows = []
    legacy = Fusion.legacy()
    for record in read(REPORT / "试验/组装记录.json"):
        plan = record["plan"]
        rerun = legacy.assemble(plan["parents"], plan["seed"], locks=plan["locks"], version=plan["version"])
        assert plan == rerun, record["file"]
        img, qa = render(json.loads(json.dumps(rerun, sort_keys=True)), legacy.catalog, legacy.rules)
        path = REPORT / "试验" / record["file"]
        assert record["sha256"] == hashlib.sha256(path.read_bytes()).hexdigest(), path
        with Image.open(path) as src:
            assert img.size == src.size and img.tobytes() == src.convert("RGBA").tobytes(), path
        assert qa == record["quality"], record["file"]
        assert len(plan["skills"]) == len(set(plan["skills"])) == 4
        assert len(engine.unique.intersection(plan["skills"])) <= 1
        assert all(engine.eligible(s, plan["tags"]) for s in plan["skills"])
        assert engine.eligible(plan["passive"], plan["tags"], "passives")
        assert (
            len([k for k, v in plan["parts"].items() if k.startswith("L") and v["source"]])
            == legacy.catalog[plan["parents"][plan["body"]]["id"]]["leg_pairs"]
        )
        check_rows.append({"file": record["file"], "issues": qa["issues"], "collars": qa["collars"]})
    assert len(check_rows) == 3 * len(GROUPS) == 27
    # Golden boundary cases and rejection of invalid user locks/skills.
    a, b = engine.parent("蚂蚁"), engine.parent("凤蝶")
    tags = engine.assemble([a, b], 10, body=0, locks={"W2": 1})["tags"]
    assert "鳞翅" in tags and "能飞" in tags
    tags = engine.assemble([a, b], 10, body=0, locks={"W1": 0})["tags"]
    for skill in ("毒针", "角顶", "镰刀斩", "蹬腿跃击", "远古俯冲", "撒鳞粉"):
        assert not engine.eligible(skill, tags), skill
    p = engine.assemble([engine.parent("独角仙"), b], 8, body=0, locks={"W1": 0})
    assert "鳞翅" not in p["tags"] and p["can_fly"]  # The underlying membrane, not the cover.
    grade_matrix(engine)
    elements = Counter()
    bodies = Counter()
    for seed in range(300):
        sample = engine.assemble([a, b], seed)
        elements["+".join(sample["elements"])] += 1
        bodies[sample["body"]] += 1
    assert len(elements) == 3 and len(bodies) == 2
    for parents, kwargs in [
        ([a, b], {"locks": {"W1": 1, "W2": 0}}),
        ([a, b], {"body": 0, "locks": {"W1": 0}, "skills": ["远古俯冲"]}),
    ]:
        try:
            engine.assemble(parents, 1, **kwargs)
        except ValueError:
            pass
        else:
            raise ValueError(f"illegal override accepted {kwargs}")
    # Both parents know only organ-bound moves and carry an ineligible passive.
    q = dict(a, skills=["毒针"], passive="毒刺")
    fallback = engine.assemble([q, q], 7)
    assert fallback["passive_fallback"] and len(fallback["fillers"]) == 4
    # Positive controls: create real bad geometry; the checker must see it in alpha space.
    base = native(engine, "蚂蚁")
    gap = deepcopy(native(engine,"红蜻蜓"))
    gap["parts"]["A"]["at"][1] -= 80
    assert any(x["kind"] == "gap" for x in render(gap, atlas, engine.rules)[1]["issues"])
    overlap = deepcopy(base)
    overlap["parts"]["L2"] = overlap["parts"]["L1"].copy()
    assert any(x["kind"] == "leg_overlap" for x in render(overlap, atlas, engine.rules)[1]["issues"])
    giant = engine.assemble([a, b], 42, body=0, locks={"W1": 1})
    giant["parts"]["W1"]["factor"] *= 2
    assert any(x["kind"] == "span" for x in render(giant, atlas, engine.rules)[1]["issues"])
    # One independently shuffled partner per body. These are review signals, not a
    # claim that all 4,950 pairs have been visually approved.
    survey = survey_100(engine)
    # Two individuals of the same species must still use their actual millimetres.
    small = engine.parent("锹形虫", length_mm=25)
    big = engine.parent("锹形虫", length_mm=75)

    def leg_factor(parents):
        return engine.assemble(parents, 3, body=0, locks={"L2": 1})["parts"]["L2"]["factor"]

    assert leg_factor([small, big]) > leg_factor([big, small])
    result = {
        "species_facts": dict(facts),
        "seed_replays": len(check_rows),
        "layer_catalog": {"species":len(atlas),"pieces":sum(len(r["pieces"]) for r in atlas.values())},
        "survey_100": {"version":3,"reroll":False,"seed": 20261119, "partner_shuffle": 1911, "flagged": survey},
        "elements_300": dict(elements),
        "bodies_300": dict(bodies),
        "issue_counts": dict(Counter(x["kind"] for row in check_rows for x in row["issues"])),
        "negative_controls": ["gap", "leg_overlap", "span", "missing_layer", "wrong_role", "ambiguous_order"],
        "images": check_rows,
    }
    save(REPORT38 / "静姿检查.json", result)
    return result


if __name__ == "__main__":
    limit_batch()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--plan", type=Path, help="Inspect one assemble.py JSON (nonzero exit for review flags)"
    )
    parser.add_argument("--survey", type=Path, help="保存全部 100 组的筛查结果")
    parser.add_argument("--grades", type=Path, help="保存 25 种档位配对的实测分布")
    opt = parser.parse_args()
    engine = Fusion()
    if opt.grades:
        save(opt.grades, grade_matrix(engine))
        raise SystemExit
    if opt.survey:
        flagged = survey_100(engine)
        save(opt.survey, {"seed": 20261119, "shuffle": 1911, "total": 100, "flagged": flagged})
        raise SystemExit(bool(flagged))
    if opt.plan:
        plan = read(opt.plan)
        if plan.get("version") in (1, 2) and plan.get("catalog_sha256") != engine.catalog_hash:
            engine = Fusion.legacy()
        if plan.get("version") not in (1, 2, 3) or plan.get("catalog_sha256") != engine.catalog_hash:
            raise SystemExit("请载入与组装记录匹配的历史部件表")
        img, qa = render(plan, engine.catalog, engine.rules)
        if plan["version"] == 3:
            from harmony import Lookup
            qa["score"] = Lookup().restore(plan)
        print(json.dumps(qa, ensure_ascii=False, indent=2))
        raise SystemExit(1 if qa["issues"] else 0)
    result = audit(engine)
    print(result["species_facts"], result["seed_replays"], result["issue_counts"])
