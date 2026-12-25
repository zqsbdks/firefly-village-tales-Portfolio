"""按体形与飞行档分层抽样，通过 Godot 正式融合、出战及竞技场结算。"""
import argparse
import itertools
import json
import random
import subprocess
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/art/insect_fusion"))
from harmony import Lookup

LOW, HIGH = 0.25, 0.75
SAMPLES = 24


def candidates():
    engine = Lookup()
    rows = defaultdict(list)
    for a,b in itertools.combinations(sorted(engine.atlas),2):
        parents = [engine.parent(a),engine.parent(b)]
        seen = set()
        for i in range(12):
            seed = (20261120 + int(a[-3:])*198491317 + int(b[-3:])*6542989 + i*2654435761) % 2147483646
            plan,_,_ = engine.draw(parents,seed)
            group = (engine.atlas[parents[plan["body"]]["id"]]["motion"],plan["flight_tier"])
            if group not in seen:
                rows[group].append([a,b,seed])
                seen.add(group)
    rng = random.Random(20261120)
    for group in sorted(rows):
        rng.shuffle(rows[group])
    return rows


def main(args):
    work = ROOT / ".test_runs/fusion5/balance"
    work.mkdir(parents=True,exist_ok=True)
    manifest = work / "candidates.json"
    if not args.reuse or not manifest.is_file():
        manifest.write_text(json.dumps({"/".join(k):v[:200] for k,v in candidates().items()}),encoding="utf8")
    groups = args.groups or sorted(json.loads(manifest.read_text(encoding="utf8")))
    def run(group):
        target = work / (group.replace("/","-")+("-control" if args.control else "")+".json")
        log = target.with_suffix(".log")
        with log.open("w",encoding="utf8") as stream:
            subprocess.run([args.godot,"--headless","--path",str(ROOT),"--script",
                "res://tools/qa/fusion5/balance.gd","--",str(manifest),group,str(SAMPLES),str(target),
                *(["control"] if args.control else [])],
                stdout=stream,stderr=subprocess.STDOUT,check=True,timeout=1200)
        if "SCRIPT ERROR:" in log.read_text(encoding="utf8"):
            raise ValueError(log)
        result = json.loads(target.read_text(encoding="utf8"))
        print(group,result["games"],result["wins"],flush=True)
        return result
    with ThreadPoolExecutor(args.jobs) as pool:
        results = list(pool.map(run,groups))
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(results,ensure_ascii=False,indent=1),encoding="utf8")
    if args.control: return
    shapes = {row["group"].split("/")[0] for row in results}
    if not args.groups and (len(shapes) != 15 or set(groups) !=
                            {f"{shape}/{tier}" for shape in shapes for tier in ("none", "weak", "full")}):
        raise ValueError("未覆盖全部 15 类体形和三个飞行档")
    failures = [r["group"] for r in results if not r["games"] or
                not LOW <= (r["wins"] + r["draws"]/2) / r["games"] <= HIGH]
    if failures:
        raise SystemExit("胜率超出预定范围：" + "、".join(failures))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--godot",required=True)
    cli.add_argument("--jobs",type=int,default=4)
    cli.add_argument("--reuse",action="store_true",help="使用同一版查表已生成的抽样名单")
    cli.add_argument("--groups",nargs="+",help="只复查指定的体形/飞行档")
    cli.add_argument("--control",action="store_true",help="对照实验：同一融合虫禁用全部飞行收益")
    cli.add_argument("output",type=Path)
    main(cli.parse_args())
