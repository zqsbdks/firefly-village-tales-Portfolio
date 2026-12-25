"""Render an ordered body × head morphology grid with deterministic representative organs."""

import argparse
from itertools import chain, islice
from PIL import Image, ImageDraw
from assemble import Fusion
from fusion_data import ROOT, save
from harmony import Lookup
from render import render
from study import font

REPORT = ROOT / "reports/insect_fusion38_20261120"
MOTIONS = "horn stag beetle butterfly cicada dragonfly waterbug strider hopper mantis stick wasp ant spider roller".split()


def matrix(label):
    lookup, fusion = Lookup(), Fusion()
    reps = {
        m: next(k for k, row in fusion.catalog.items() if row["motion"] == m)
        for m in MOTIONS
    }
    sheet = Image.new("RGB", (160 + 15 * 170, 62 + 15 * 170), "#f4f2e9")
    d = ImageDraw.Draw(sheet)
    rows = []
    for i, m in enumerate(MOTIONS):
        body = reps[m]
        for j, other in enumerate(MOTIONS):
            head = reps[other]
            parents = [lookup.parent(k) for k in (body, head)]
            grade = sum(p["grade"] for p in parents) // 2
            slots = lookup.body(body)["slots"]
            # Always show the column parent's head. Prefer its wings and mixed legs.
            mask = sum(
                1 << slots.index(s)
                for s in ("head", "H", "A", "W1", "L2")
                if s in slots
            )
            best = None
            for delta in chain([0], islice(range(1, 1 << len(slots), 2), 64)):
                trial = lookup.candidate(parents, 0, grade, (mask ^ delta) | 2)
                if best is None or len(trial["bad"]) < len(best["bad"]):
                    best = trial
                if not trial["bad"]:
                    break
            record = lookup.receipt(parents, 0, grade, 0, best)
            img, audit = render(record, fusion.catalog, fusion.rules, audit_area=True)
            assert audit["area"] == best["area"]
            rows.append(
                dict(body=body, head=head, mask=best["mask"], issues=audit["issues"])
            )
            x, y = 160 + j * 170, 62 + i * 170
            d.rectangle((x, y, x + 169, y + 169), fill="white", outline="#c9c6be")
            img.thumbnail((164, 158))
            sheet.paste(
                img, (x + (170 - img.width) // 2, y + (170 - img.height) // 2), img
            )
            if i == 0:
                d.text(
                    (x + 84, 28),
                    fusion.catalog[head]["name"] + "头",
                    font=font(16),
                    anchor="mm",
                    fill="black",
                )
        d.text(
            (78, y + 82),
            fusion.catalog[body]["name"] + "身",
            font=font(16),
            anchor="mm",
            fill="black",
        )
    REPORT.mkdir(exist_ok=True)
    sheet.save(REPORT / f"体型225格_{label}.jpg", quality=94)
    save(REPORT / f"体型225格_{label}.json", rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label")
    matrix(parser.parse_args().label)
