"""Reproducible calibration, all-pair sweep and independent full-resolution pixel audit."""
import argparse
import hashlib
import itertools
import json
import random
import subprocess
import sys
import time
import platform
from importlib.metadata import version
from pathlib import Path
from collections import Counter
from copy import deepcopy
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageChops, ImageDraw
from assemble import Fusion
from bake_lookup import SKINS, WORK
from fusion_data import REPORT38 as REPORT
from fusion_data import ATLAS, PARTS, ROOT, RULES, limit_batch, read, save
from harmony import Lookup, component_scores
from layer_report import TITLES
from render import render
from study import file_hash, font, padded

PAIRS = list(itertools.combinations(range(1,101),2))
SEED = 20261119


def sample_parents(engine, a, b):
    return [engine.parent(f"{i:03d}") for i in (a,b)]


def calibration(engine):
    rng = random.Random(SEED)
    rows = []
    for _ in range(10000):
        a,b = rng.sample(range(1,101),2)
        seed = rng.randrange(1<<31)
        record, result, _ = engine.draw(sample_parents(engine,a,b),seed)
        rows.append([a,b,seed,result["values"],result["area"]])
    save(WORK/"calibration.json", rows)


def pixel_controls(engine):
    def native(key):
        parent = engine.parent(key)
        slots = engine.catalog[parent["id"]]["slots"]
        return engine.assemble([parent,parent],0,locks=dict.fromkeys(slots,0),version=3,profile=1.0)
    base = native("076")
    gap, overlap, displaced = (deepcopy(base) for _ in range(3))
    gap = native("036")  # Complementary antenna pixels share the original head cut.
    gap["parts"]["A"]["at"][1] -= 90
    overlap["parts"]["L2"] = overlap["parts"]["L1"].copy()
    displaced["parts"]["L1"]["at"][0] += 90
    wide = engine.assemble([engine.parent("076"),engine.parent("028")],42,
                           body=0,locks={"W1":1},version=3,profile=1.0)
    wide["parts"]["W1"]["factor"] *= 2.0
    thin = deepcopy(base)
    thin["parts"]["head"]["factor"] *= 0.4
    buried = deepcopy(engine.catalog)
    buried[base["parents"][0]["id"]]["slots"]["head"]["front_y"] += 80
    scorpion = native("087")
    frontal = deepcopy(engine.catalog)
    claw = frontal[scorpion["parents"][0]["id"]]["pieces"]["foreclaw"]
    claw.update(at=[0,-50],rot=-90)
    checks = {}
    for expected,plan,atlas in [("gap",gap,engine.catalog),("leg_overlap",overlap,engine.catalog),
        ("socket_displacement",displaced,engine.catalog),("extreme",wide,engine.catalog),("span",wide,engine.catalog),
        ("neck_width",thin,engine.catalog),("head_overlap",base,buried),("forelimb_head",scorpion,frontal)]:
        _,qa = render(plan,atlas,engine.rules)
        assert any(issue["kind"] == expected for issue in qa["issues"]), (expected,qa)
        checks[expected] = [issue for issue in qa["issues"] if issue["kind"] == expected]
    for h in (0,1):
        p = engine.assemble([engine.parent("001"),engine.parent("028")],27,body=0,
                            locks={"head":h},version=3,profile=1.)
        assert p["parts"]["H"]["source"] == ("H" if h == 0 else None)
        assert p["parts"]["A"]["donor"] == h and p["parts"]["C"]["donor"] == 0
    for key in engine.rules["native_neck_registration"]:
        _,qa = render(native(key),engine.catalog,engine.rules)
        assert not any(issue["kind"]=="head_overlap" for issue in qa["issues"]), (key,qa)
    stack = []
    plan = native("028")
    _, qa = render(plan, engine.catalog, engine.rules, layer_stack=stack)
    center = min(at[0]+tile.getbbox()[0] for _,_,tile,at in stack)+qa["origin"][0]
    required = plan["body_px"]*engine.rules["wing_root"]["clear_per_side"]
    check_wing_pixels(stack, center, required)
    index = next(i for i,row in enumerate(stack) if row[0] == "spread_fore")
    role, z, tile, (x,y) = stack[index]
    stack[index] = role, z, tile, (center-tile.width//2, y)
    try:
        check_wing_pixels(stack, center, required)
    except ValueError:
        checks["wing_midline"] = {"species":"028", "required_per_side_px":required}
    else:
        raise AssertionError("a spread wing across the axis was accepted")
    return checks


def layer_plate(fusion, record, image, stack, label, destination=None):
    """Isolated RGBA groups retain the exact crop, scale and orientation of the finished insect."""
    groups = fusion.rules["dorsal_layers"]
    left = min(at[0]+tile.getbbox()[0] for _,_,tile,at in stack)
    top = min(at[1]+tile.getbbox()[1] for _,_,tile,at in stack)
    plate = Image.new("RGB",(1500,920),"#f7f5ef")
    d = ImageDraw.Draw(plate)
    d.text((35,20),f"背面图层   {label}",font=font(32,True),fill="#203b34")
    clearance = fusion.rules["wing_root"]["clear_per_side"]
    d.text((35,70),f"种子 {record['seed']}   ·   从底层到顶层   ·   展开翅内缘每侧至少留 {clearance:.0%} 身长   ·   拆层分图保持同一比例",font=font(19),fill="#48665c")
    detail = [(at[0]+box[0]-left,at[1]+box[1]-top,at[0]+box[2]-left,at[1]+box[3]-top)
              for role,_,tile,at in stack if role in ("head","neck","wing_base") and (box := tile.getbbox())]
    for i,title in enumerate([*TITLES,"合成静姿","头颈与翅基放大"]):
        x = 25+(i%4)*370
        y = 116+(i//4)*264
        d.rounded_rectangle((x,y,x+350,y+248),12,fill="white",outline="#d9e0d9")
        isolated = Image.new("RGBA",image.size)
        if i > len(groups):
            isolated = image.crop((min(b[0] for b in detail)-8,min(b[1] for b in detail)-7,
                                   max(b[2] for b in detail)+8,max(b[3] for b in detail)+7))
        elif i == len(groups):
            isolated = image
        else:
            for role,_,tile,at in sorted(stack,key=lambda row:row[1]):
                if role in groups[i]:
                    isolated.alpha_composite(tile,(at[0]-left,at[1]-top))
        thumb,_ = padded(isolated,(320,198))
        plate.paste(thumb,(x+(350-thumb.width)//2,y+8+(198-thumb.height)//2),thumb)
        if not isolated.getbbox():
            d.text((x+175,y+100),"此构型无该层",anchor="mm",font=font(17),fill="#75867c")
        d.text((x+14,y+209),f"{i+1:02d}  {title}" if i<len(groups) else title,font=font(19,True),fill="#203b34")
    plate.save(destination or REPORT/"图层示意图.png")


FIXED_PAIRS = [(1,28),(1,36),(2,60),(3,28),(1,87),(15,72)]
RANDOM_SEED = 381120


def review_pairs(fusion):
    """Stratify the extra ten pairs before drawing any insects."""
    rng = random.Random(RANDOM_SEED)
    pools = [[], [], []]
    fixed = {tuple(sorted(pair)) for pair in FIXED_PAIRS}
    for a,b in PAIRS:
        if (a,b) in fixed:
            continue
        insects = sum(fusion.catalog[f"insect_v3_{n:03d}"]["insect"] for n in (a,b))
        pools[insects].append((a,b))
    return [(a,b,rng.randrange(1,2**30)) for pool,n in zip(pools,(3,4,3))
            for a,b in rng.sample(pool,n)]


def check_wing_pixels(stack, origin_x, required):
    """Measure both visible wings against the torso, independent of the socket test."""
    def mask(tile):
        return tile.getchannel("A").point(lambda alpha: 255 if alpha >= 48 else 0)
    trunk = [(z, mask(tile), at) for role,z,tile,at in stack if role in ("thorax","abdomen")]
    roots = [z for role,z,_,_ in stack if role == "wing_base"]
    wings = []
    for role,z,tile,(x,y) in stack:
        if role.split("_")[-1] not in ("hind","fore"):
            continue
        wing = mask(tile)
        l,_,r,_ = wing.getbbox()
        clearance = max(x+l-origin_x, origin_x-(x+r))
        flared = role.startswith(("borrowed_", "spread_"))
        if flared and clearance < required:
            raise ValueError((role, z, clearance, required))
        underneath = Image.new("L", wing.size)
        for depth,body,(tx,ty) in trunk:
            assert depth < z
            stamp = body.crop((x-tx,y-ty,x-tx+tile.width,y-ty+tile.height))
            underneath = ImageChops.lighter(underneath,stamp)
        assert roots and min(roots) > z
        wings.append({"role":role,"order":z,"midline_px":clearance if flared else None,
                      "torso_overlap_px":ImageChops.multiply(wing,underneath).histogram()[255]})
    assert len(roots) == len(wings)
    return wings


def borrowed_plates(engine, fusion):
    evidence = []
    for a,b,start in [(a,b,1) for a,b in FIXED_PAIRS] + review_pairs(fusion):
        fixed = (a,b) in FIXED_PAIRS
        count = 8 if fixed else 4
        parents = sample_parents(engine,a,b)
        host, donor = [fusion.catalog[p["id"]] for p in parents]
        bounds = [fusion.life["LENGTHS_MM"][row["name"]] for row in (host, donor)]
        label = f"{host['name']}×{donor['name']}"
        sheet = Image.new("RGB",(1600,820 if fixed else 476),"#f7f5ef")
        draw = ImageDraw.Draw(sheet)
        draw.text((36,20),label,font=font(32,True),fill="#203b34")
        draw.text((38,68),"背面静姿   ·   普通融合抽取   ·   下方标记头与翅的来源",font=font(20),fill="#48665c")
        seen = set()
        seeds = range(start,start+10000)
        for seed in ([27,*seeds] if a==87 else seeds):
            # Show normal individual lengths from the species ranges, including the
            # smallest donor on the largest body and the reverse. No slot locks.
            t = (seed % 5) / 4
            for parent,(lo,hi),position in zip(parents,bounds,(1-t,t)):
                parent["length_mm"] = lo + (hi-lo)*position
            record,result,_ = engine.draw(parents,seed)
            wings = [record["parts"][s] for s in ("W1","W2")]
            wing_source = wings[0]["donor"]
            if fixed and (record["body"] != len(seen)//4 or record["parts"]["head"]["donor"] != len(seen)%2):
                continue
            assert all(w["donor"] == wing_source for w in wings)
            actual_host = (host,donor)[record["body"]]
            if not actual_host["insect"]:
                assert all((host,donor)[wing_source]["plugs"][w["source"]]["can_fly"] for w in wings if w["source"])
            assert sum(s.startswith("L") and bool(p["source"]) for s,p in record["parts"].items()) == actual_host["leg_pairs"]
            stack = []
            image,audit = render(record,fusion.catalog,fusion.rules,audit_area=True,layer_stack=stack)
            digest = hashlib.sha256(image.tobytes()).hexdigest()
            if digest in seen:
                continue
            score = engine.restore(record)
            assert not audit["issues"] and result["area"] == audit["area"], (label,seed,audit)
            left = min(at[0]+tile.getbbox()[0] for _,_,tile,at in stack)
            wing_pixels = check_wing_pixels(stack, left+audit["origin"][0],
                                             record["body_px"]*fusion.rules["wing_root"]["clear_per_side"])
            replay,_ = render(json.loads(json.dumps(record,sort_keys=True)),fusion.catalog,fusion.rules)
            assert replay.size == image.size and replay.tobytes() == image.tobytes()
            if a==1 and wing_source == 1 and not any(r.get("diagram") for r in evidence):
                layer_plate(fusion,record,image,stack,label)
                diagram = True
            else:
                diagram = False
            i = len(seen)
            x,y = 24+(i%4)*390,110+(i//4)*344
            draw.rounded_rectangle((x,y,x+378,y+326),12,fill="white",outline="#d9e0d9")
            thumb,_ = padded(image,(354,260))
            sheet.paste(thumb,(x+(378-thumb.width)//2,y+12+(260-thumb.height)//2),thumb)
            draw.text((x+14,y+279),f"种子 {seed}    协调度 {score['total']}",font=font(17),fill="#203b34")
            names = [host["name"],donor["name"]]
            wing_label = names[wing_source]+"翅" if any(w["source"] for w in wings) else "无翅"
            draw.text((x+14,y+303),f"{actual_host['name']}身 · {names[record['parts']['head']['donor']]}头 · {wing_label}",
                      font=font(14),fill="#48665c")
            seen.add(digest)
            evidence.append({"plate":label,"cell":i+1,"plan":deepcopy(record),"score":score,"area":audit["area"],
                             "wing_pixels":wing_pixels,
                             "rgba_sha256":digest,"size":image.size,"diagram":diagram,
                             "visible_orders":sorted(order for _,order,tile,_ in stack if tile.getbbox())})
            if len(seen)==count: break
        assert len(seen)==count, label
        dest = REPORT if fixed else REPORT/"随机抽查"
        dest.mkdir(parents=True,exist_ok=True)
        sheet.save(dest/f"{label}.png")
    return evidence


def score_report(engine, borrowed=False):
    rows = read(WORK/"calibration.json")
    bins = Counter()
    examples = []
    fixtures = []
    for a,b,seed,values,area in rows:
        score = component_scores(values,engine.settings)
        bins[score["total"]] += 1
        examples.append([score["total"],a,b,seed,score["items"]])
    counts = [bins[s] for s in range(101)]
    report = {"seed":SEED,"sample":sum(counts),"mean":sum(s*n for s,n in bins.items())/len(rows),
              "bands":[sum(counts[a:b]) for a,b in [(0,40),(40,60),(60,80),(80,90),(90,101)]],
              "histogram":counts,"constants":engine.settings}
    save(REPORT/"校准.json",report)
    plate = Image.new("RGB",(1152,600),"#f7f5ef")
    d = ImageDraw.Draw(plate)
    d.text((46,30),"随机融合协调度分布",font=font(32,True),fill="#203b34")
    d.text((47,86),f"10,000 次   ·   均值 {report['mean']:.2f}   ·   90 分及以上 {report['bands'][-1]/100:.2f}%",
           font=font(20),fill="#385b50")
    grouped = [sum(counts[i:i+5]) for i in range(0,100,5)]
    grouped[-1] += counts[100]
    colors = ["#97685b","#998956","#598675","#397767","#245c52"]
    ceiling = max(grouped)
    for i,n in enumerate(grouped):
        x = 50+i*53
        y = 485-round(300*n/ceiling)
        d.rectangle((x,y,x+44,485),fill=colors[sum(i*5>=cut for cut in (40,60,80,90))])
        d.text((x+21,y-20),str(n),anchor="mt",font=font(13),fill="#293e38")
        d.text((x+21,495),str(i*5),anchor="mt",font=font(15),fill="#385b50")
    d.text((48,545),"横轴为每 5 分一组的起点，最后一组含 100 分。柱上为融合次数。",font=font(17),fill="#385b50")
    plate.save(REPORT/"协调度分布.png")
    fusion = Fusion()
    evidence = []
    for target in (() if borrowed else (20,50,80,95)):
        sheet = Image.new("RGB",(1400,790),"#f7f5ef")
        draw = ImageDraw.Draw(sheet)
        draw.text((36,20),f"{target} 分附近的随机融合",font=font(32,True),fill="#203b34")
        draw.text((38,70),"比例 / 轮廓 / 色彩 / 来源 / 特征      ·      图中数字为各项实得分",font=font(18),fill="#48665c")
        seen = set()
        for score,a,b,seed,items in sorted(examples,key=lambda row:abs(row[0]-target)):
            pair = tuple(sorted((a,b)))
            if pair in seen: continue
            i = len(seen)
            seen.add(pair)
            record,_,_ = engine.draw(sample_parents(engine,a,b),seed)
            image,qa = render(record,fusion.catalog,fusion.rules)
            assert not qa["issues"], (a,b,seed,qa)
            thumb,_ = padded(image,(306,224))
            x = 28+(i%4)*342
            y = 104+(i//4)*330
            draw.rounded_rectangle((x,y,x+322,y+311),10,fill="#ffffff",outline="#d9e0d9")
            sheet.paste(thumb,(x+(322-thumb.width)//2,y+12+(224-thumb.height)//2),thumb)
            names = [fusion.catalog[p["id"]]["name"] for p in record["parents"]]
            draw.text((x+12,y+244),f"{score} 分   {' × '.join(names)}",font=font(17,True),fill="#203b34")
            draw.text((x+12,y+279)," / ".join("—" if v is None else str(v) for v in items),font=font(16),fill="#48665c")
            evidence.append({"target":target,"plan":record,"points":items,"total":score,
                             "rgba_sha256":hashlib.sha256(image.tobytes()).hexdigest(),"size":image.size})
            if len(seen)==8: break
        sheet.save(REPORT/f"协调度_{target}分.png")
    if borrowed:
        evidence = borrowed_plates(engine,fusion)
    save(REPORT/"核对图收据.json",evidence)
    fixture_seeds = [(r[0],r[1],r[2]) for r in rows[:96]]
    fixture_seeds.extend([(28,29,1),(29,30,8),(83,100,13),(89,100,42),(84,84,19),(8,13,27),(29,29,1)])
    for a,b,seed in fixture_seeds:
        parents = sample_parents(engine,a,b)
        record,result,stats = engine.draw(parents,seed)
        image,audit = render(record,fusion.catalog,fusion.rules,audit_area=True)
        restored,again = render(json.loads(json.dumps(record,sort_keys=True)),fusion.catalog,fusion.rules)
        assert result["area"] == audit["area"] and not audit["issues"], (a,b,seed,result["area"],audit)
        assert image.size == restored.size and image.tobytes() == restored.tobytes() and not again["issues"]
        fixtures.append({"parents":[a,b],"seed":seed,"grade":record["grade"],"owner":record["body"],
                         "mask":record["mask"],"score":component_scores(result["values"],engine.settings),
                         "area":result["area"],"retries":stats["retries"]})
        if len(fixtures)<=4 or stats["fallback"]:
            fixtures[-1]["plan"] = record
    save(ROOT/"tests/fixtures/insect_fusion_harmony_v3.json",fixtures)
    sources = {ATLAS,RULES,SKINS,ROOT/"config/insect_fusion_signatures.json", ROOT/"config/insect_fusion_lookup.zip"}
    sources.update(Path(__file__).parent.glob("*.py"))
    sources.update([Path(__file__).with_name("capture_native.gd"), ROOT/"reports/insect_fusion37_20261120/头部朝向清单.md"])
    sources.add(Path(__file__).with_name("native_limb_traces.json"))
    sources.update(PARTS.glob("*_rig.json"))
    sources.update(PARTS.glob("*_rig_whole.png"))
    sources.update(PARTS.glob("*_native_contours.png"))
    sources.update(ROOT/"config"/n for n in ("insect_native_registration.json","insect_native_landmarks.json"))
    sources.update(PARTS.glob("*_rig_head.png"))
    sources.update(ROOT/p for p in ("runtime/insect_fusion.gd","runtime/insect_fusion_demo.gd",
                   "ui/components/insect_rig.gd","ui/components/insect_motion.gd"))
    sources.update(ROOT/"config"/name for name in ["items_v2.json","battle_rules.json","insect_rules.json"])
    sources.add(ROOT/"docs/gameplay/虫子名单_v3.json")
    sources.update((ROOT/"docs/art/references").glob("*.png"))
    sources.update(PARTS/p["file"] for row in fusion.catalog.values() for p in row["pieces"].values())
    save(REPORT/"生成记录.json",{"python":platform.python_version(),"pillow":version("Pillow"),"numpy":np.__version__,
        "calibration_seed":SEED,"sources_sha256":{p.relative_to(ROOT).as_posix():file_hash(p) for p in sorted(sources)},
        "extra_pair_seed": RANDOM_SEED, "sample_replays":len(evidence),
        "plates_sha256":{p.relative_to(REPORT).as_posix():file_hash(p) for p in sorted(REPORT.rglob("*")) if p.suffix in (".png",".jpg")},
        "pixel_area_and_serialized_rgba_replays":len(fixtures),"negative_controls":pixel_controls(fusion)})


def sweep(engine, seeds):
    started = time.monotonic()
    attempts = Counter()
    failures = []
    first = Counter()
    fallback = 0
    missing_rescue = []
    for a,b in PAIRS:
        parents = sample_parents(engine,a,b)
        for n in range(seeds):
            seed = sweep_seed(a,b,n)
            try:
                _,_,stats = engine.draw(parents,seed)
            except ValueError as err:
                failures.append([a,b,seed,str(err)])
                continue
            attempts[stats["retries"]] += 1
            fallback += stats["fallback"]
            reason = stats["first"]
            first[("pass","hard_only","sided_only","both")[int(reason["hard"])+2*int(reason["sided"])]] += 1
        # Either body can supply a certificate. Exhaustion may select another legal scale profile.
        forward = engine.body(parents[0]["id"])["rescue"][str(b)]
        reverse = engine.body(parents[1]["id"])["rescue"][str(a)]
        if not any(forward) and not any(reverse):
            missing_rescue.append([a,b])
    total = seeds*len(PAIRS)
    result = {"pairs":len(PAIRS),"draws_per_pair":seeds,"total":total,"first_pass":attempts[0],
              "mean_retries":sum(n*c for n,c in attempts.items())/total,"fallback":fallback,
              "final_failures":failures,"retry_histogram":dict(sorted(attempts.items())),
              "first_outcomes":first,"missing_rescue_pairs":missing_rescue,"seconds":round(time.monotonic()-started,2)}
    save(REPORT/"全配对.json",result)
    assert not failures and not missing_rescue, result


def sweep_seed(a,b,n):
    return (SEED + a*198491317 + b*6542989 + n*2654435761) % 2147483646


def pixel_inputs(engine):
    for offset in range(0,len(PAIRS),50):
        batch = []
        for a,b in PAIRS[offset:offset+50]:
            parents = sample_parents(engine,a,b)
            for n in range(3):
                seed = sweep_seed(a,b,n)
                plan,trial,stats = engine.draw(parents,seed)
                batch.append([False,plan,trial["area"]])
                first = stats["first"]
                if first["hard"]:
                    body,grade = first["body"],plan["grade"]
                    raw = engine.candidate(parents,body,grade,first["mask"])
                    batch.append([True,engine.receipt(parents,body,grade,seed,raw),raw["area"]])
        save(WORK/"pixel_inputs"/f"{offset:04d}.json",batch)


def verify_pixels(path):
    t = time.monotonic()
    engine = Fusion()
    records = read(path)
    failures, false_rejects = [], []
    accepted = rejected = 0
    for expected_bad,plan,expected_area in records:
        _,audit = render(plan,engine.catalog,engine.rules,audit_area=True)
        if audit["area"] != expected_area:
            failures.append([plan["seed"],"visible_area",expected_area,audit["area"]])
        if expected_bad:
            rejected += 1
            if not audit["issues"]:
                false_rejects.append([plan["parents"][0]["id"],plan["parents"][1]["id"],plan["seed"]])
        else:
            accepted += 1
        if not expected_bad and audit["issues"]:
            failures.append([plan["parents"][0]["id"],plan["parents"][1]["id"],plan["seed"],audit["issues"]])
    out = {"records":accepted,"rejects":rejected,"failures":failures,"false_rejects":false_rejects,
           "seconds":round(time.monotonic()-t,3)}
    save(WORK/"pixel_results"/path.name, out)


def pixel_batches(jobs):
    t = time.monotonic()
    files = [WORK/"pixel_inputs"/f"{i:04d}.json" for i in range(0,len(PAIRS),50)]
    def batch(path):
        subprocess.run([sys.executable,__file__,"--pixel",str(path)],check=True,timeout=305)
    with ThreadPoolExecutor(jobs) as pool:
        list(pool.map(batch,files))
    rows = [read(WORK/"pixel_results"/path.name) for path in files]
    result = {"jobs":jobs,"pairs":len(PAIRS),"seeds_per_pair":3,"checked":sum(r["records"] for r in rows),
              "checked_first_hard_rejects":sum(r["rejects"] for r in rows),
              "false_rejects":[f for r in rows for f in r["false_rejects"]],
              "false_accepts":[f for r in rows for f in r["failures"]],"seconds":round(time.monotonic()-t,2)}
    save(REPORT/"像素复核.json",result)
    assert result["checked"] == 14850 and not result["false_accepts"] and not result["false_rejects"], result


def neck_body(body_id):
    """Reassemble each ordered head with fresh masks independent of the baked recipe."""
    fusion = Fusion()
    lookup = Lookup()
    parent = fusion.parent(f"{body_id:03d}")
    table = lookup.body(parent["id"])
    slots = table["slots"]
    head_ix = slots.index("head")
    failures, rejected = [], Counter()
    profiles = fusion.rules["harmony"]["scale_profiles"]
    kinds = {"neck_width","head_overlap","forelimb_head"}
    for n in range(1,101):
        parents = [parent, fusion.parent(f"{n:03d}")]
        for profile, ratio in enumerate(profiles):
            locks = {"body":0,"head":1}
            if "L1" in slots:
                host, donor = [fusion.catalog[p["id"]] for p in parents]
                can_swap = fusion._candidate(host,"L1",host["slots"]["L1"],donor)
                locks["L1"] = int(bool(can_swap) and (n+profile)%2 == 1)
            plan = fusion.assemble(parents,0,locks=locks,version=3,profile=ratio)
            plan["parts"] = {s:p for s,p in plan["parts"].items() if s in locks}
            _,audit = render(plan,fusion.catalog,fusion.rules)
            actual = {(issue["slot"],issue["kind"]) for issue in audit["issues"] if issue["kind"] in kinds}
            ctx = table["pairs"][str(n)][profile][1]
            expected = set()
            for slot in locks:
                packed = table["recipes"][ctx["p"][slots.index(slot)][locks[slot]]]
                assert packed[0]["source"] == plan["parts"][slot]["source"] and packed[0]["donor"] == locks[slot]
                expected.update((slot,kind) for kind in packed[5] if kind in kinds)
            if (not table["recipes"][ctx["p"][head_ix][1]][2] or actual != expected):
                failures.append([body_id,n,ratio,sorted(actual),sorted(expected)])
            rejected.update(kind for _,kind in actual)
    lookup.body.cache_clear()
    lookup.archive.close()
    return rejected,failures


def verify_necks(jobs):
    rejected, failures = Counter(), []
    with ProcessPoolExecutor(jobs) as pool:
        for counts, errors in pool.map(neck_body,range(1,101)):
            rejected.update(counts)
            failures.extend(errors)
    save(REPORT/"有序头颈复核.json", {"bodies":100,"heads":100,"profiles":[0.65,1.0,1.32],
         "pixel_combinations":30000,"rejected_reasons":dict(rejected),"mismatches":failures})
    assert not failures, failures[:10]


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--calibrate",action="store_true")
    p.add_argument("--plates",action="store_true")
    p.add_argument("--borrowed",action="store_true",help="Score calibration and render the six dorsal review plates")
    p.add_argument("--sweep",type=int)
    p.add_argument("--prepare-pixels",action="store_true")
    p.add_argument("--pixels",type=int)
    p.add_argument("--necks",type=int,help="Independently rasterize 100 bodies × 100 heads × 3 scales")
    p.add_argument("--pixel",type=Path)
    args=p.parse_args()
    if args.necks:
        verify_necks(args.necks)
    elif args.pixels:
        pixel_batches(args.pixels)
    else:
        limit_batch()
        if args.pixel: verify_pixels(args.pixel)
        elif args.prepare_pixels: pixel_inputs(Lookup())
        elif args.calibrate: calibration(Lookup())
        elif args.plates or args.borrowed: score_report(Lookup(),borrowed=args.borrowed)
        elif args.sweep: sweep(Lookup(),args.sweep)
