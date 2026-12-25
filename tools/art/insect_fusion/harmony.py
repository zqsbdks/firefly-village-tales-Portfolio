"""Table-only selection, replay and five-component scoring. No image dependencies."""
import json
import hashlib
import math
from functools import lru_cache
from pathlib import Path
from secrets import randbits
from zipfile import ZipFile
from flight import TABLE as FLIGHT_TABLE, lookup_tier

ROOT = Path(__file__).resolve().parents[3]
CONFIG = ROOT / "config"
TABLE = CONFIG / "insect_fusion_lookup.zip"
GRADES = [0.55, 0.75, 1, 1.25, 1.5]
BANDS = [40, 60, 80, 90]


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def rounded(value):
    return math.floor(value + 0.5)


def unit(value):
    return max(0., min(1., value))


def classify(score):
    return sum(score >= cut for cut in BANDS)


def component_scores(values, settings):
    scores = []
    for i, (weight, value) in enumerate(zip(settings["weights"], values)):
        if value is None:
            scores.append(None)
            continue
        if i < 3:
            lo, hi = settings["visual_range"][i]
            value = unit((value-lo)/(hi-lo))
        elif i == 3:
            value = 1-(1-value)**settings["balance_power"]
        scores.append(rounded(value * weight))
    total = sum(x or 0 for x in scores)
    if scores[-1] is None:
        total = rounded(total * 100 / (100-settings["weights"][-1]))
    return {"items":scores, "total":total, "band":classify(total)}


class Lookup:
    def __init__(self):
        self.archive = ZipFile(TABLE)
        self.meta = json.loads(self.archive.read("meta.json"))
        self.rules = read(CONFIG / "insect_fusion_rules.json")
        self.settings = self.rules["harmony"]
        self.atlas = read(CONFIG / "insect_fusion_parts.json")["species"]
        self.signatures = read(CONFIG / "insect_fusion_signatures.json")["species"]
        self.digest = self.meta["atlas"]
        self.table_hash = hashlib.sha256(TABLE.read_bytes()).hexdigest()
        coeffs = [*self.settings["weights"], self.settings["balance_power"]]
        limits = self.rules["length_limits"]
        for bounds in [*self.settings["visual_range"], *(limits[k] for k in sorted(limits))]:
            coeffs.extend(rounded(x*10000) for x in bounds)
        signatures = (CONFIG / "insect_fusion_signatures.json").read_text("utf8")
        self.scoring_hash = hashlib.sha256(("3/"+",".join(map(str,coeffs))+"/"+signatures).encode()).hexdigest()
        self.last_appearance = {}
        self.flight = read(FLIGHT_TABLE)

    @lru_cache(maxsize=100)
    def body(self, key):
        return json.loads(self.archive.read(f"body{int(key[-3:]):03d}_001_100.json"))

    def parent(self, key, **fields):
        if len(key) == 3 and key.isdigit():
            key = "insect_v3_" + key
        elif key not in self.atlas:
            key = next((k for k,row in self.atlas.items() if row["name"] == key),key)
        return {**self.meta["parents"][key], **fields}

    def geometry(self, parents, grade, owner, override=None):
        host, other = parents[owner], parents[1-owner]
        means = self.meta["grade_mm"]
        mm = means[grade-1] * sum(p["length_mm"]/means[p["grade"]-1] for p in parents)/2
        profiles = self.settings["scale_profiles"]
        index = min(range(len(profiles)), key=lambda i: abs(profiles[i]-other["length_mm"]/mm))
        if override is not None:
            index = override
        table = self.body(host["id"])
        heads = table["pairs"][str(int(other["id"][-3:]))][index]
        return table, heads, index, mm

    def evaluate(self, parents, owner, table, ctx, mask, grade):
        slots = table["slots"]
        host = self.atlas[parents[owner]["id"]]
        picks = [(mask >> i) & 1 for i in range(len(slots))]
        rows = [table["recipes"][choices[d]] for choices,d in zip(ctx["p"], picks)]
        issues = {i for i,row in enumerate(rows) if row[5] or
                  row[6]*GRADES[grade-1]**2 > self.rules["review"]["gap_px"]**2}
        for i,a,j,b in ctx["clash"]:
            if picks[i] == a and picks[j] == b:
                issues.update((i,j))
        area = [0]*len(slots)
        oral = [0]*len(slots)
        colors = {}
        for i,native,foreign,hue,count,mouth in ctx["visible"]:
            if mask & native or mask & foreign != foreign:
                continue
            area[i] += count
            if mouth:
                oral[i] += count
            if hue >= 0:
                family = ((hue+15)//30) % 12
                colors[family] = colors.get(family,0)+count
        contributions = [0,0]
        retained = [set(),set()]
        visible_mouth = [False,False]
        sizes = []
        for i,(part, _, _, _, extent, _, _) in enumerate(rows):
            donor = owner ^ part["donor"]
            contributions[donor] += area[i]
            if not area[i]:
                continue
            retained[donor].add(part["source"])
            if slots[i] == "head":
                visible_mouth[donor] = oral[i] > 0
            if part["donor"] and extent:
                kind = host["slots"][slots[i]]["type"]
                lo,hi = self.rules["length_limits"]["head" if kind == "neck" else kind]
                sizes.append(unit(1-abs(2*extent/10000-lo-hi)/(hi-lo)))
        raw = sum(n for i,d,n in ctx["raw"] if i and (d == -1 or picks[i] == d))
        clarity = sum(area[1:])/max(raw,1)
        ratios = []
        for donor,p in enumerate(parents):
            traits = []
            for feat in self.signatures[p["id"]]:
                refs = feat["slots"]
                if not refs:
                    continue
                kept = retained[donor].intersection(refs)
                desc = feat["说明"]
                if desc == "枯叶形合翅":
                    kept = set()
                if "head" in kept and any(ch in desc for ch in ("颚","钳","喙","口器")):
                    pieces = self.atlas[p["id"]]["plugs"]["head"]["pieces"]
                    if any(k.startswith(("mandible","mouth")) for k in pieces) and not visible_mouth[donor]:
                        kept.discard("head")
                traits.append(len(kept)/len(refs))
            if traits:
                ratios.append(sum(traits)/len(traits))
        features = sum(ratios)/len(ratios) if ratios else None
        if ratios and min(ratios) == 0:
            features = min(features,0.6)
        total_area = sum(contributions)
        colored = sum(colors.values())
        # Harmony on the hue wheel: neighbours and diametrically opposite hues agree.
        conflict = 0.
        active = 0
        for h,a in colors.items():
            if a >= 0.06 * colored:
                active += 1
            for k,b in colors.items():
                d = min(abs(k-h),12-abs(k-h))
                conflict += a*b*[0,0.08,0.35,1,0.8,0.25,0][d]
        color = unit(1-conflict/max(1,colored**2)-0.09*max(0,active-2))
        share = min(contributions)/total_area
        values = [sum(sizes)/len(sizes) if sizes else 1., clarity, color, unit((share-0.1)/0.4), features]
        return rows, sorted(issues), contributions, values, area

    def candidate(self, parents, owner, grade, mask, profile=None):
        table,heads,profile,mm = self.geometry(parents,grade,owner,profile)
        slots = table["slots"]
        mask &= (1 << len(slots))-2
        if "W2" in slots:
            w1,w2 = slots.index("W1"),slots.index("W2")
            mask = (mask & ~(1<<w2)) | (((mask>>w1)&1)<<w2)
        for slot, parent_slot in self.rules["organ_owner"].items():
            bit = 1 << slots.index(slot)
            mask = (mask & ~bit) | (((mask >> slots.index(parent_slot)) & 1) * bit)
        ctx = heads[(mask>>1)&1]
        rows,bad,area,values,visible = self.evaluate(parents,owner,table,ctx,mask,grade)
        sided = max(area) >= self.settings["one_sided_threshold"]*sum(area)
        return {"rows":rows,"bad":bad,"area":area,"values":values,"visible":visible,"sided":sided,"mask":mask,
                "profile":profile,"mm":mm,"slots":slots}

    def draw(self, parents, seed=None, one_sided=None):
        fresh = seed is None
        pair = tuple(sorted(p["id"] for p in parents))
        if fresh: seed = randbits(31)
        # Park-Miller keeps every intermediate exactly representable in both runtimes.
        state = seed % 2147483646 + 1
        def next_int():
            nonlocal state
            state = (48271*state) % 2147483647
            return state
        strict = self.settings["reroll_if_one_sided"] if one_sided is None else one_sided
        gs = sum(p["grade"] for p in parents)
        grade = gs//2 + ((next_int()>>8)&1 if gs%2 else 0)
        limit = self.settings["attempts"]
        locks = 0
        maximum = limit + self.settings["locked_attempts"]
        for attempt in range(maximum):
            profile = None
            if attempt < limit:
                owner = (next_int() >> 8) & 1
            elif strict:
                table,_,preferred,_ = self.geometry(parents,grade,owner)
                other = str(int(parents[1-owner]["id"][-3:]))
                usable = [i for i,masks in enumerate(table["rescue"][other]) if masks]
                if usable and preferred not in usable:
                    profile = min(usable,key=lambda i:abs(i-preferred))
            mask = next_int() & ~locks
            sample = self.candidate(parents,owner,grade,mask,profile)
            if attempt == 0:
                first = {"hard":bool(sample["bad"]), "sided":sample["sided"], "body":owner, "mask":sample["mask"]}
            if not sample["bad"] and not (strict and sample["sided"]):
                if not fresh or self.appearance(parents,owner,grade,sample) != self.last_appearance.get(pair):
                    break
            if attempt == limit-1:
                locks = sum(1<<i for i in sample["bad"])
                if "W1" in sample["slots"]:
                    wings = sum(1<<sample["slots"].index(w) for w in ("W1","W2"))
                    if locks & wings: locks |= wings
        else:
            # Certified masks only for exhaustion. Every option is rechecked with the current policy.
            options = []
            for body in (owner,1-owner):
                table, _, preferred, _ = self.geometry(parents,grade,body)
                other = str(int(parents[1-body]["id"][-3:]))
                for profile,masks in enumerate(table["rescue"][other]):
                    for mask in masks:
                        options.append((abs(preferred-profile),body!=owner,bool(mask & locks),next_int(),profile,mask,body))
            last_valid = None
            for _,_,_,_,profile,mask,body in sorted(options):
                trial = self.candidate(parents,body,grade,mask,profile)
                if not trial["bad"] and not (strict and trial["sided"]):
                    last_valid = trial,body
                    if not fresh or self.appearance(parents,body,grade,trial) != self.last_appearance.get(pair):
                        break
            else:
                if last_valid is None: raise ValueError("no certified geometry for this policy")
            sample,owner = last_valid
            attempt = maximum
        if fresh:
            self.last_appearance[pair] = self.appearance(parents,owner,grade,sample)
        record = self.receipt(parents,owner,grade,seed,sample)
        return record, sample, {"retries":attempt,"fallback":attempt>=limit,"locked_mask":locks,"first":first}

    def receipt(self, parents, owner, grade, seed, sample):
        parts = {s:{**row[0],"donor":owner ^ row[0]["donor"]} for s,row in zip(sample["slots"],sample["rows"])}
        return {"version":3,"catalog_sha256":self.digest,"lookup_sha256":self.table_hash,
                  "scoring_sha256":self.scoring_hash,"parents":parents,"seed":seed,"body":owner,
                  "grade":grade,"body_px":self.settings["canvas_body_px"], "length_mm":rounded(sample["mm"]*1000)/1000,
                  "scale_profile":sample["profile"],"mask":sample["mask"],"parts":parts,
                  "flight_tier":lookup_tier(self.flight,parents,owner,sample["mask"],sample["profile"],grade)}

    @staticmethod
    def appearance(parents, owner, grade, result):
        return (grade, tuple((slot,parents[row[0]["donor"] ^ owner]["id"],row[0]["source"],row[0]["factor"],
                    tuple(map(tuple,row[1]))) for slot,row,n in zip(result["slots"],result["rows"],result["visible"]) if n))

    def restore(self, record):
        if (record["version"],record["catalog_sha256"],record["lookup_sha256"],record["scoring_sha256"]) != (
                3,self.digest,self.table_hash,self.scoring_hash):
            raise ValueError("incompatible fusion record")
        owner = record["body"]
        if "flight_tier" in record and record["flight_tier"] != lookup_tier(
                self.flight, record["parents"], owner, record["mask"], record["scale_profile"], record["grade"]):
            raise ValueError("inconsistent flight tier")
        result = self.candidate(record["parents"],owner,record["grade"],record["mask"],record["scale_profile"])
        parts = {s:{**r[0],"donor":owner ^ r[0]["donor"]} for s,r in zip(result["slots"],result["rows"])}
        if (result["bad"] or parts != record["parts"] or record["body_px"] != self.settings["canvas_body_px"]
                or result["mask"] != record["mask"] or rounded(result["mm"]*1000)/1000 != record["length_mm"]):
            raise ValueError("inconsistent fusion record")
        return component_scores(result["values"],self.settings)


if __name__ == "__main__":
    # Used by the Godot parity suite. Keep CI on the standard library.
    from threading import Timer
    import os
    timer = Timer(300, lambda:os._exit(124))
    timer.daemon = True
    timer.start()
    engine = Lookup()
    fixtures = read(ROOT / "tests/fixtures/insect_fusion_harmony_v3.json")
    for f in fixtures:
        parents = [engine.parent(f"{n:03d}") for n in f["parents"]]
        plan,sample,stats = engine.draw(parents,f["seed"])
        assert (plan["mask"],plan["body"],plan["grade"]) == (f["mask"],f["owner"],f["grade"])
        assert sample["area"] == f["area"] and stats["retries"] == f["retries"]
        assert engine.restore(plan) == f["score"]
        if "plan" in f:
            assert engine.restore(f["plan"]) == f["score"]
            assert {k:v for k,v in plan.items() if k != "flight_tier"} == f["plan"]
    print(len(fixtures))
