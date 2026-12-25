"""对白改前/改后可复核统计；只读配置，写 reports/codex_dialogue_20261109。"""
import argparse
from collections import Counter, defaultdict
from difflib import SequenceMatcher
import hashlib
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
REPORT = ROOT / "reports/codex_dialogue_20261109"  # --out 可另写一处（2026-11-22 新稿复演写 reports/villager_rewrite_20261121/台词复演）
BASELINE = "2c3b2e809eb40eed776303bbca0c4fc93a85cd2a"
WEIGHTS = {"base": 30, "season": 25, "weather": 25, "relationship": 20}
WEATHER = {"sun": "sunny", "rain": "rain", "storm": "rain", "snow": "snow", "hail": "snow", "fog": "cloudy", "wind": "cloudy"}
TEMPLATES = [r"我最近把.+重新核对了一遍", r"关于.+经验有用", r"做.+相关的事", r"你若对.+有意见",
             r"关于.+我今天只想", r"你最近过得怎么样.*刚才还在想", r"这几天我又留意起", r"我最近换了个角度看",
             r"还有.+这件事.*补充一句", r"的安排还得再确认", r"有时候小地方最要紧", r"春天一到.*又开始留意",
             r"天气慢慢转暖.*想法也多", r"夏天白天长.*相关的小事", r"天气热了.*安排得从容", r"秋天静下来.*想起",
             r"适合慢慢琢磨", r"冬天的晚上很安静.*慢慢想想", r"天气冷了.*不必太赶", r"雨声一响.*不知道为什么",
             r"上次「.+」那件事.*后来又想", r"刚才说到哪儿了.*想起来了"]


def norm(s):
    return re.sub(r"[\W_]", "", s)


def original(path):
    return json.loads(subprocess.check_output(["git", "show", f"{BASELINE}:{path}"], cwd=ROOT).decode("utf-8"))


def statistics(doc):
    per_person, phrases = {}, defaultdict(list)
    template_hits = []
    enabled_count = 0
    for npc, rows in doc["npcs"].items():
        enabled = [r for r in rows if r.get("enabled", True)]
        enabled_count += len(enabled)
        dimensions = {k: Counter() for k in ("category", "season", "weather", "heart_min", "location", "time_band", "festival_phase", "relationship")}
        for r in enabled:
            dimensions["category"][r["category"]] += 1
            c = r["conditions"]
            for key, dest in (("season", "season"), ("weather", "weather"), ("game_weather", "weather"), ("heart_min", "heart_min"),
                              ("required_context_tags", "location"), ("time_band", "time_band"), ("festival_phase", "festival_phase"), ("relationship_status", "relationship")):
                if key in c:
                    for value in c[key] if isinstance(c[key], list) else [c[key]]:
                        dimensions[dest][str(value)] += 1
            for line in r["text"]:
                phrases[norm(line)].append({"npc": npc, "id": r["id"], "text": line})
                if any(re.search(pattern, line) for pattern in TEMPLATES):
                    template_hits.append({"npc": npc, "id": r["id"], "text": line})
        per_person[npc] = {"all": len(rows), "enabled": len(enabled), "frames": sum(len(r["text"]) for r in enabled),
                           "disabled": len(rows) - len(enabled), **{k: dict(v) for k, v in dimensions.items()}}
    duplicate = [v for v in phrases.values() if len(v) > 1]
    cross = [v for v in duplicate if len({r["npc"] for r in v}) > 1]
    # 三字片段倒排缩小候选；完整归一化字符串以 SequenceMatcher >= .82 判近似，至少12字。
    keys = list(phrases)
    index = defaultdict(list)
    near = []
    for i, text in enumerate(keys):
        if len(text) < 12:
            continue
        grams = {text[k:k+3] for k in range(len(text) - 2)}
        counts = Counter(j for gram in grams for j in index[gram])
        for j, common in counts.items():
            other = keys[j]
            if common < 3 or min(len(text), len(other)) / max(len(text), len(other)) < .69:
                continue
            if not any(a["npc"] != b["npc"] for a in phrases[text] for b in phrases[other]):
                continue
            matcher = SequenceMatcher(None, text, other, autojunk=False)
            if matcher.quick_ratio() >= .82 and matcher.ratio() >= .82:
                near.append({"similarity": round(matcher.ratio(), 3), "a": phrases[other][0]["id"], "b": phrases[text][0]["id"]})
        for gram in grams:
            index[gram].append(i)
    return {"entries": sum(len(r) for r in doc["npcs"].values()), "enabled": enabled_count, "frames": sum(len(v) for v in phrases.values()),
            "unique_texts": len(phrases), "duplicate_groups": len(duplicate), "duplicate_excess": sum(len(v)-1 for v in duplicate),
            "cross_person_groups": len(cross), "near_cross_person_groups": len(near), "template_frames": len(template_hits),
            "per_person": per_person, "duplicates": duplicate, "near_duplicates": near, "templates": template_hits,
            "text_index": {r["id"]: r for group in phrases.values() for r in group}}


def allowed(e, ctx):
    if not e.get("enabled", True):
        return False
    for key, value in e["conditions"].items():
        if value is None:
            continue
        values = value if isinstance(value, list) else [value]
        if key == "season": ok = ctx["season"] in values
        elif key == "weather": ok = WEATHER[ctx["weather"]] in values
        elif key == "game_weather": ok = ctx["weather"] in values
        elif key == "heart_min": ok = ctx["hearts"] >= value
        elif key == "relationship_status": ok = ctx["relationship"] in values
        elif key == "spouse_must_match_npc": ok = not value or ctx["relationship"] == "married"
        elif key == "spouse_npc_id": ok = value == ctx["npc"] and ctx["relationship"] == "married"
        elif key == "required_events": ok = not values
        elif key == "forbidden_events": ok = True
        elif key == "festival_active": ok = not value
        elif key in ("npc_birthday", "birthday_today"): ok = not value
        elif key in ("story_flags_required", "required_context_tags"): ok = not values
        elif key == "time_band": ok = "afternoon" in values
        elif key == "festival_phase": ok = ctx["festival_phase"] in values
        elif key == "romance_route": ok = value != "available" or ctx["romance"]
        else: ok = False
        if not ok: return False
    return True


def roll(ctx, salt):
    s = f"{ctx['seed']}|talk|{ctx['npc']}|{ctx['day']}|{salt}"
    return int(hashlib.sha256(s.encode()).hexdigest()[:8], 16) / 4294967296


def weighted(pool, ctx, salt):
    if not pool: return None
    weights = [.25 if e.get("priority") == "low_frequency" else 1 for e in pool]
    pick = roll(ctx, salt) * sum(weights)
    for e, w in zip(pool, weights):
        pick -= w
        if pick < 0: return e
    return pool[-1]


def pick(rows, slot, ctx, today, recent, revised):
    if revised and slot == 3:
        previous = next((e for e in rows if e["category"] == "closure" and e["id"] in today and allowed(e, ctx)), None)
        if previous: return previous
    pool = [e for e in rows if e["kind"] == "ambient" and slot in e["slots"] and allowed(e, ctx) and e["id"] not in today
            and (e["category"] == "closure") == (slot == 3)]
    if not revised and slot == 3: return weighted(pool, ctx, "slot3")
    fresh = [e for e in pool if e["id"] not in recent]
    if fresh: pool = fresh
    elif revised and pool:
        last = {v: i for i, v in enumerate(recent)}
        oldest = min(last[e["id"]] for e in pool)
        pool = [e for e in pool if last[e["id"]] == oldest]
    if slot == 3: return weighted(pool, ctx, "slot3")
    followups = [e for e in pool if e["category"] == "event_followup"]
    if followups and roll(ctx, f"followup{slot}") < .25: return weighted(followups, ctx, f"fu{slot}")
    weights = {k: w for k, w in WEIGHTS.items() if any(e["category"] == k for e in pool)}
    if not weights: return weighted(pool, ctx, f"any{slot}")
    value = roll(ctx, f"cat{slot}") * sum(weights.values())
    for k, weight in weights.items():
        value -= weight
        if value < 0: return weighted([e for e in pool if e["category"] == k], ctx, f"line{slot}")


def simulate(doc, revised, villagers):
    outputs = {}
    for hearts in (0, 8):
        for season_index, season in enumerate(("spring", "summer", "autumn", "winter")):
            repeats = []
            closures = []
            single_day = []
            ten_talk_repeats = []
            digest = hashlib.sha256()
            for npc, rows in doc["npcs"].items():
                history = []; heard = []; closing = []; first_day = []
                for date in range(1, 29):
                    day = season_index * 28 + date
                    before = any(f["season"] == season and f["day"] == date+1 for f in villagers["festivals"].values())
                    after = any(f["season"] == season and f["day"] == date-1 for f in villagers["festivals"].values())
                    ctx = {"npc": npc, "day": day, "season": season, "weather": "sun", "hearts": hearts, "relationship": "unpartnered",
                           "seed": "dialogue-audit-20261109", "festival_phase": "before" if before else "after" if after else "", "romance": villagers["people"][npc]["spouse"] is not None}
                    recent = [eid for date_said, ids in history if date_said > day - (28 if revised else 3) for eid in ids]
                    today = []
                    for slot in (1, 2, 3):
                        line = pick(rows, slot, ctx, today, recent, revised)
                        text = norm("".join(line["text"])) if line else "点头退路"
                        digest.update((npc + "|" + str(day) + "|" + str(slot) + "|" + (line["id"] if line else "fallback") + "\n").encode())
                        (heard if slot < 3 else closing).append(text)
                        if line: today.append(line["id"])
                        if date == 1: first_day.append(text)
                    if date == 1:
                        extra_today = today[:]
                        all_ten = first_day[:]
                        for _ in range(7):
                            line = pick(rows, 3, ctx, extra_today, recent, revised)
                            all_ten.append(norm("".join(line["text"])) if line else "点头退路")
                            if line: extra_today.append(line["id"])
                        ten_talk_repeats.append(len(all_ten)-len(set(all_ten)))
                    history.append((day, today))
                repeats.append(len(heard)-len(set(heard)))
                closures.append(len(closing)-len(set(closing)))
                single_day.append(len(first_day)-len(set(first_day)))
            outputs[f"{season}/{hearts}心"] = {"main_total": 56*56, "main_repeats": sum(repeats), "main_min": min(repeats), "main_max": max(repeats),
                                              "closure_total": 56*28, "closure_repeats": sum(closures), "day1_repeats": sum(single_day),
                                              "ten_talks_total": 560, "ten_talks_repeats": sum(ten_talk_repeats), "trace_sha256": digest.hexdigest()}
    return outputs


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--before-only", action="store_true")
    parser.add_argument("--out", type=Path, help="报告目录，默认 reports/codex_dialogue_20261109")
    args = parser.parse_args()
    global REPORT
    if args.out: REPORT = args.out if args.out.is_absolute() else ROOT / args.out
    REPORT.mkdir(parents=True, exist_ok=True)
    names = {p["id"]: p["name"] for p in json.loads((ROOT/"config/npc_roster.json").read_text(encoding="utf-8"))["people"]}
    villagers = original("config/villagers.json")
    states = {"改前": original("config/npc_dialogues.json")}
    if not args.before_only: states["改后"] = json.loads((ROOT/"config/npc_dialogues.json").read_text(encoding="utf-8"))
    results = {}
    for label, doc in states.items():
        result = statistics(doc)
        result["simulation"] = simulate(doc, label == "改后", villagers)
        results[label] = result
        (REPORT/f"{label}统计.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
        print(label, {k: v for k, v in result.items() if not isinstance(v, (list, dict))}, flush=True)
    lines = ["# 村民对白重复统计（2026-11-09）", "", f"改前基线：`{BASELINE}`。命令：`python -X utf8 tools/data/audit_dialogues.py`。", "",
             "原件、已禁用条目与实际可选句分开统计；条目可以包含多句。撞句忽略标点空白；跨人近似为不同完整句共享至少三个三字片段且 SequenceMatcher ≥ 0.82（至少 12 字），是需人工复核的候选，不等于语义重复。模板数用脚本中公开的 22 种旧骨架匹配，只作可复现下界。", "",
             "|指标|改前|改后|", "|---|---:|---:|"]
    labels = {"entries": "总条目", "enabled": "启用条目", "frames": "启用句数", "unique_texts": "不同句子", "duplicate_groups": "相同句组", "duplicate_excess": "重复多余句数", "cross_person_groups": "跨人物相同句组", "near_cross_person_groups": "跨人物近似句组", "template_frames": "旧模板匹配句数"}
    for key, title in labels.items(): lines.append(f"|{title}|{results['改前'][key]}|{results.get('改后', {}).get(key, '待生成')}|")
    lines += ["", "## 一天与一季的听句复演", "", "固定存档种子、已认识全员、未恋爱且未看个人剧情、晴天午后、无地点标签。每人每天连续聊两句正文和一句收尾，连续 28 天；各季节/0 心及 8 心分开起算，节日只计普通池，不混入首次见面、节日专场与事后对白。按运行时 SHA256 抽签及候选过滤复演，不把它说成自然游玩日志；天气、地点及触发剧情变化会改变实际结果。正文重复是本季第 2 次及以后听到同一完整句的次数。收尾本就表示结束谈话，单列以免掩盖正文指标。", "", "|情境|版本|正文次数|重复次数|每人重复最少～最多|收尾重复/总次数|首日三句重复|", "|---|---|---:|---:|---:|---:|---:|"]
    for label, result in results.items():
        for scenario, s in result["simulation"].items(): lines.append(f"|{scenario}|{label}|{s['main_total']}|{s['main_repeats']}|{s['main_min']}～{s['main_max']}|{s['closure_repeats']}/{s['closure_total']}|{s['day1_repeats']}|")
    lines += ["", "第 4 次起：新版锁定当天收尾，继续按交谈会重复它；不会假称无限对话不重复。旧版则不断抽新的收尾直到耗尽，随后反复点头。", ""]
    for label, result in results.items():
        s = result["simulation"]["spring/0心"]
        lines.append(f"- {label}同一天对全员各点 10 次（总计 {s['ten_talks_total']} 次）：重复 {s['ten_talks_repeats']} 次。新版后 7 次属于明确收尾，不计为新增正文；继续按键不会刷新话题或增加好感。")
    lines += ["", "## 每人条数与情境分布", "", "下表为启用条目的条件数，不同维度会重叠；`—` 表示没有该条件的专句，不代表没有可说的通用句。启用不保证存在触发入口，例如旧 special/festival 和生日条目并不进入普通 pick；实际正文池通过复演另测。原件 weather 的 cloudy/snow 等与新增 game_weather 分列保留原键。心级写的是最低解锁级；既有剧情、关系硬门槛另保留在数据。"]
    for dimension, title in (("category", "类别"), ("season", "季节"), ("weather", "天气"), ("heart_min", "心级"), ("location", "地点"), ("time_band", "时段"), ("festival_phase", "节日前后"), ("relationship", "关系")):
        lines += ["", f"### {title}", "", "|村民|改前启用/总条目；分布|改后启用/总条目；分布|", "|---|---|---|"]
        for npc, name in names.items():
            cells = []
            for label in ("改前", "改后"):
                p = results.get(label, {}).get("per_person", {}).get(npc)
                cells.append("待生成" if p is None else f"{p['enabled']}/{p['all']}；" + ("、".join(f"{k}:{v}" for k, v in p[dimension].items()) or "—"))
            lines.append(f"|{name}|{cells[0]}|{cells[1]}|")
    for label, result in results.items():
        lines += ["", f"## {label}撞句与模板样本", "", f"完整逐条明细见 `{label}统计.json`（含 ID、姓名编号、全文）。", ""]
        for group in sorted(result["duplicates"], key=len, reverse=True)[:12]: lines.append(f"- {len(group)} 处：{group[0]['text']}（{'、'.join(names[r['npc']] for r in group[:5])}等）")
        for pair in result["near_duplicates"][:8]: lines.append(f"- 近似 {pair['similarity']:.3f}：{result['text_index'][pair['a']]['text']} ／ {result['text_index'][pair['b']]['text']}")
        for row in result["templates"][:5]: lines.append(f"- 旧模板：{names[row['npc']]}：{row['text']}")
    (REPORT/"重复统计.md").write_text("\n".join(lines).rstrip()+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()
