"""复跑所有 4,950 对 × 200 个固定种子。仅向指定的验收目录写统计。"""
import argparse
import itertools
import json
import sys
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/art/insect_fusion"))
from harmony import Lookup, component_scores


def start():
    global engine
    engine = Lookup()


def batch(pairs):
    counts = Counter()
    scores = Counter()
    errors = []
    for a,b in pairs:
        parents = [engine.parent(f"{n:03d}") for n in (a,b)]
        for i in range(200):
            seed = (20261119 + a*198491317 + b*6542989 + i*2654435761) % 2147483646
            try:
                plan, trial, stats = engine.draw(parents, seed)
                counts[plan["flight_tier"]] += 1
                counts["first_pass"] += stats["retries"] == 0
                counts["fallback"] += stats["fallback"]
                scores[component_scores(trial["values"], engine.settings)["total"]] += 1
            except ValueError as exc:
                errors.append([a,b,seed,str(exc)])
    return counts, scores, errors


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path)
    cli.add_argument("--jobs", type=int, default=4)
    args = cli.parse_args()
    pairs = list(itertools.combinations(range(1,101),2))
    counts, scores, failures = Counter(), Counter(), []
    with ProcessPoolExecutor(args.jobs, initializer=start) as pool:
        for c,s,e in pool.map(batch, (pairs[i:i+50] for i in range(0,len(pairs),50))):
            counts.update(c)
            scores.update(s)
            failures.extend(e)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(dict(pairs=len(pairs), draws=200, counts=counts,
        scores=scores, failures=failures), indent=2), encoding="utf8")
    if failures or sum(scores.values()) != 990000:
        sys.exit(1)
