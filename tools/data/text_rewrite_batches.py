"""全游戏中文“活人感”改写（2026-11-19）：分批打包给 Gemini、按编号写回。

用法：
  python -X utf8 tools/data/text_rewrite_batches.py plan                 # 写批次表
  python -X utf8 tools/data/text_rewrite_batches.py pack D01             # 生成给 Gemini 的包
  python -X utf8 tools/data/text_rewrite_batches.py apply D01 回复.txt    # 按编号写回中文
批次：D=日常台词（按人，每包 2 人）、H=好感剧情（同一组人）、L=文本表。
写回只改中文：日常改 data/dialogue_polish/daily_dialogues.json（场合句改 npc_life.json）、
剧情在 data/dialogue_polish/heart_events.json 追加/更新逐句覆盖；文本表改 zh，并把 en/ja 状态标成 missing（待重译）。
写回后自行运行 build_npc_dialogues.py / build_heart_events.py 重新生成 config。
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = Path("F:/gg_api/gemini_work/text_rewrite_20261119")
REPORT = ROOT / "reports/text_rewrite_20261119"
DAILY = ROOT / "data/dialogue_polish/daily_dialogues.json"
HEART_POLISH = ROOT / "data/dialogue_polish/heart_events.json"
HEART_CFG = ROOT / "config/heart_events.json"
LOC = ROOT / "config/localization"
CHARS = ROOT / "docs/design_source/npc_v4_1/source_v3_3/farm_npc_characters_v3_3.json"
CONTEXT_DOCS = [
    ("世界观与主线剧情（设定原件）", ROOT / "docs/design_source/世界观与主线剧情.md"),
    ("世界地图规划（地名以此为准）", ROOT / "docs/gameplay/世界地图规划.md"),
    ("最新设定对照表（旧名→新名）", ROOT / "docs/最新设定对照表.md"),
]
STYLE = Path("F:/gg_api/gemini_work/story_pilot/台词样本_活人感_v2.md")
PH = re.compile(r"\{[^{}]+\}|%[sd]")
NOTE = "（2026-11-19 中文活人感改写，英日待重译）"
LOC_BATCHES = {
    "L01": ["guide", "hint", "mail"], "L02": ["tv", "errors"], "L03": ["battle", "battle_effects"],
    "L04": ["codex:0"], "L05": ["codex:1"], "L06": ["ui:0"], "L07": ["ui:1"], "L08": ["ui:2"],
}


def load(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def save(p: Path, doc, compact=False):
    indent = 1 if p.parent == LOC else 2  # 文本表原格式缩进 1，别的数据缩进 2
    text = json.dumps(doc, ensure_ascii=False, separators=(",", ":")) if compact else json.dumps(doc, ensure_ascii=False, indent=indent)
    p.write_text(text + "\n", encoding="utf-8", newline="\n")


def pairs() -> list[list[str]]:
    ids = [p["id"] for p in load(ROOT / "config/npc_roster.json")["people"]]
    first = ["npc.asakura_chinatsu", "npc.kuze_moriichi"]
    rest = [i for i in ids if i not in first]
    return [first] + [rest[i:i + 2] for i in range(0, len(rest), 2)]


def names() -> dict:
    return {p["id"]: p["name"] for p in load(ROOT / "config/npc_roster.json")["people"]}


def batches() -> dict:
    out = {}
    for n, group in enumerate(pairs(), 1):
        out["D%02d" % n] = ("daily", group)
        out["H%02d" % n] = ("heart", group)
    for k, v in LOC_BATCHES.items():
        out[k] = ("loc", v)
    return out


def short(full: str) -> str:
    return full.replace("npc.", "", 1).replace(".dialogue.", ".")


def loc_entries(spec: str) -> list[tuple[str, str, dict]]:
    """文本表里要改的条目：(表名, 键, 条目)；8 字以下短标签不改。"""
    name, _, part = spec.partition(":")
    entries = load(LOC / f"{name}.json")["entries"]
    rows = [(name, k, e) for k, e in entries.items() if len(e.get("zh", "")) > 8]
    if part:
        size = -(-len(rows) // (3 if name == "ui" else 2))
        rows = rows[int(part) * size:(int(part) + 1) * size]
    return rows


def char_block(npc: str, with_events: bool = True) -> str:
    people = {p["id"]: p for p in load(CHARS)["people"]}
    person = dict(people.get(npc, {"说明": "人物资料缺"}))
    person.pop("events", None)  # 旧大纲已被游戏里修订后的剧情取代，见下方“游戏里实际的好感剧情”
    return json.dumps(person, ensure_ascii=False, indent=1) + ("\n\n" + events_block(npc) if with_events else "")


def events_block(npc: str) -> str:
    """游戏里实际的好感剧情全文（2026-11-19 修订后），剧情事实以此为准。"""
    events = load(HEART_CFG)["events"]
    out = [f"## 游戏里实际的好感剧情（剧情事实以这里为准，人物资料里的旧大纲已作废）"]
    for eid, ev in events.items():
        if ev["npc"] != npc:
            continue
        out.append(f"### {eid}《{ev['title']}》{ev['heart']}心｜{ev['trigger'].get('text', '')}")
        buf = []

        def walk(lines):
            for line in lines:
                if isinstance(line.get("text"), str):
                    buf.append((line.get("name") or "旁白") + "：" + line["text"])
                for opt in line.get("options", []) or []:
                    buf.append("［选项］" + opt["text"])
                    walk(opt.get("lines", []))

        walk(ev["lines"])
        out.append(" / ".join(buf))
        if ev.get("after"):
            out.append("事后句：" + ev["after"])
    return "\n".join(out)


def heart_rows(npc: str) -> list[tuple[str, str, list, str, str]]:
    """(编号, 事件ID, 路径, 说话人, 原文)；只收台词、旁白、选项、事后句、节日反应。"""
    events = load(HEART_CFG)["events"]
    out = []
    for eid, ev in events.items():
        if ev["npc"] != npc:
            continue
        tag = eid.split(".")[-1]
        n = 0

        def walk(lines, path):
            nonlocal n
            for i, line in enumerate(lines):
                p = path + [i]
                if "text" in line and isinstance(line["text"], str) and line["text"].strip():
                    n += 1
                    who = line.get("name") or ("旁白" if line.get("t") in ("narr", "scene") else line.get("t", ""))
                    out.append((f"{short(npc)}.{tag}.{n:02d}", eid, p + ["text"], who, line["text"]))
                for j, opt in enumerate(line.get("options", []) or []):
                    n += 1
                    out.append((f"{short(npc)}.{tag}.{n:02d}", eid, p + ["options", j, "text"], "玩家选项", opt["text"]))
                    walk(opt.get("lines", []), p + ["options", j, "lines"])

        walk(ev["lines"], ["lines"])
        if ev.get("after"):
            out.append((f"{short(npc)}.{tag}.after", eid, ["after"], "事后日常句", ev["after"]))
        for fest, text in (ev.get("reactions") or {}).items():
            out.append((f"{short(npc)}.{tag}.{fest.split('.')[-1]}", eid, ["reactions", fest], "节日当天反应", text))
    return out


def pack(batch: str) -> Path:
    kind, arg = batches()[batch]
    parts = [(WORK / "改写规则.md").read_text(encoding="utf-8"),
             "\n\n# ===== 风格样本（用户认可的方向，学说话方式，不要照抄句子）=====\n", STYLE.read_text(encoding="utf-8")]
    for title, path in CONTEXT_DOCS:
        parts.append(f"\n\n# ===== {title} =====\n" + path.read_text(encoding="utf-8"))
    nm = names()
    if kind in ("daily", "heart"):
        for npc in arg:
            parts.append(f"\n\n# ===== 人物资料：{nm[npc]}（{npc}）=====\n" + char_block(npc, kind == "daily"))
    if kind == "daily":
        life = load(LOC / "npc_life.json")["entries"]
        for npc in arg:
            rows = load(DAILY)["npcs"][npc]
            parts.append(f"\n\n# ===== 本批原文：{nm[npc]} 的日常台词（编号｜类别｜条件｜原文）=====\n")
            for r in rows:
                text = life[r["text_key"]]["zh"] if "text_key" in r else r["text"][0]
                cond = json.dumps(r.get("conditions") or {}, ensure_ascii=False, separators=(",", ":"))
                parts.append(f"{short(r['id'])}｜{r['category']}｜{cond}｜{text}\n")
    elif kind == "heart":
        events = load(HEART_CFG)["events"]
        for npc in arg:
            parts.append(f"\n\n# ===== 本批原文：{nm[npc]} 的好感剧情（编号｜说话人｜原文）=====\n"
                         "说明：同一事件的句子是连着演的，要前后连贯；旁白用第三人称、现在时、简短；“你”指玩家；玩家选项要短。\n")
            last = None
            for code, eid, _path, who, text in heart_rows(npc):
                if eid != last:
                    ev = events[eid]
                    parts.append(f"\n## {eid}《{ev['title']}》 {ev['heart']}心｜地点：{ev['trigger'].get('text','')}｜{ev['trigger'].get('when','')}\n")
                    last = eid
                parts.append(f"{code}｜{who}｜{text}\n")
    else:
        parts.append("\n\n# ===== 本批原文：游戏文本表（编号｜说明｜原文）=====\n"
                     "这些是界面提示、教程、电视节目、图鉴说明、错误提示、斗虫说明。说明列是给你看的用途。\n")
        for spec in arg:
            for table, key, e in loc_entries(spec):
                ctx = e.get("context", "").replace("\n", " ")[:80]
                parts.append(f"{key}｜{ctx}｜{e['zh']}\n")
    out = WORK / "packs" / f"{batch}.txt"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("".join(parts), encoding="utf-8")
    return out


def pack_missing(name: str, batch_ids: list[str]) -> Path:
    """把几批里 Gemini 漏掉或校验没过的条目合成一个补漏包；回复用 apply <批次> <回复> miss 逐批写回。"""
    parts = [(WORK / "改写规则.md").read_text(encoding="utf-8"),
             "\n\n# ===== 风格样本 =====\n", STYLE.read_text(encoding="utf-8")]
    nm = names()
    rows_out = []
    for b in batch_ids:
        kind, arg = batches()[b]
        rec = load(REPORT / "changes" / f"{b}.json")
        want = {p.split(" ")[0] for p in rec["problems"]}
        if not want:
            continue
        if kind == "daily":
            life = load(LOC / "npc_life.json")["entries"]
            for npc in arg:
                parts.append(f"\n\n# ===== 人物资料：{nm[npc]} =====\n" + char_block(npc))
                for r in load(DAILY)["npcs"][npc]:
                    if short(r["id"]) in want:
                        text = life[r["text_key"]]["zh"] if "text_key" in r else r["text"][0]
                        cond = json.dumps(r.get("conditions") or {}, ensure_ascii=False, separators=(",", ":"))
                        rows_out.append(f"{short(r['id'])}｜{r['category']}｜{cond}｜{text}")
        elif kind == "heart":
            for npc in arg:
                hit = [f"{code}｜{eid}｜{who}｜{text}" for code, eid, _p, who, text in heart_rows(npc) if code in want]
                if hit:
                    parts.append(f"\n\n# ===== 人物资料：{nm[npc]} =====\n" + char_block(npc, False))
                    rows_out += hit
        else:
            for spec in arg:
                for _t, key, e in loc_entries(spec):
                    if key in want:
                        rows_out.append(f"{key}｜{e.get('context', '')[:80]}｜{e['zh']}")
    parts.append("\n\n# ===== 本批原文（上次漏掉或没改好的条目）=====\n" + "\n".join(rows_out) + "\n")
    out = WORK / "packs" / f"{name}.txt"
    out.write_text("".join(parts), encoding="utf-8")
    print(len(rows_out), "条")
    return out


def parse_reply(path: Path) -> dict:
    """两种网页表格都认：一行一条（格子用 | 或制表符分）；或者卡片式（编号、原文、改写后各占一行）。"""
    got = {}
    idre = re.compile(r"^[a-z][a-z0-9_]*\.[\w.]+$")
    tokens = []
    pending = None
    for line in path.read_text(encoding="utf-8").splitlines():
        if "冲突点" in line or line.strip().startswith("冲突清单"):
            break  # 后面是冲突清单，不是改写
        line = line.strip().strip("|")
        cells = [c.strip() for c in re.split(r"\s*\|\s*|\t", line)]
        cells = [c for c in cells if c != ""] if "\t" in line else cells
        if cells and "｜" in cells[0]:  # 把包里的“编号｜说话人｜原文”整段抄进了第一格
            head = cells[0].split("｜")
            cells = [head[0], "｜".join(head[1:])] + cells[1:]
        if len(cells) >= 3 and idre.match(cells[0]):
            got[cells[0]] = cells[-1].strip().strip("`")
            pending = None
        elif len(cells) == 2 and idre.match(cells[0]):  # “编号 原文”一行，改写后另起一行
            pending = cells[0]
        elif pending and line.strip() and not line.strip().endswith(".txt"):
            got[pending] = line.strip().strip("`")
            pending = None
        elif line.strip():
            tokens.append(line.strip())
    for i, tok in enumerate(tokens):
        if idre.match(tok) and tok not in got and i + 2 < len(tokens) and not idre.match(tokens[i + 1]) and not idre.match(tokens[i + 2]):
            got[tok] = tokens[i + 2].strip("`")
    # 有时会把“说话人｜”带进改写后的句子
    return got


def strip_speaker(old: str, new: str) -> str:
    """回复有时把“说话人｜”带进改写后的句子；原句本身没有“｜”时才去掉。"""
    if "｜" in new and "｜" not in old:
        return new.split("｜")[-1].strip()
    if "｜" in old and "｜" not in new:  # 原文自带“标题｜正文”，包里看不出分界，回复只改了最后一段
        return old.rsplit("｜", 1)[0] + "｜" + new
    return new


# 用户定过、测试核对的剧情原话（斗虫规则、约定时间地点等），原句有的新句必须原样保留
PROTECT = ["血量占原来多少", "认输或收虫，都算输", "引草帮它翻回来", "周日下午去下棋", "下午两点到四点", "下午四点",
           "樱坂公园", "每个星期天下午，两点到四点", "重新试演", "接吻"]


def protect_lost(old: str, new: str) -> list:
    return [p for p in PROTECT if p in old and p not in new]


def restore_protected() -> None:
    """把已写回剧情里丢了保护短语的句子退回原句。"""
    import subprocess
    base = json.loads(subprocess.run(["git", "show", "29782e6d7:config/heart_events.json"], capture_output=True, cwd=ROOT).stdout.decode("utf-8"))["events"]
    cur = load(HEART_CFG)["events"]
    polish = load(HEART_POLISH)
    n = 0

    def walk(b, c, path, eid):
        nonlocal n
        if isinstance(b, dict):
            for k in b:
                if k in c:
                    walk(b[k], c[k], path + [k], eid)
        elif isinstance(b, list):
            for i in range(min(len(b), len(c))):
                walk(b[i], c[i], path + [i], eid)
        elif isinstance(b, str) and path[-1] in ("text", "after") or (isinstance(b, str) and len(path) == 2 and path[0] == "reactions"):
            if protect_lost(b, c):
                rev = polish["events"][eid]
                script = rev.get("script")
                if script and path[0] in script:
                    owner = script
                    for part in path[:-1]:
                        owner = owner[part]
                    owner[path[-1]] = b
                rev["edits"] = [e for e in rev.get("edits", []) if e["path"] != path]
                if not rev["edits"] and not rev.get("script"):
                    rev["edits"] = [{"path": path, "before": b, "after": b}]
                n += 1
                print("退回", eid, path, b[:30])

    for eid, ev in base.items():
        walk({k: ev[k] for k in ("lines", "after", "reactions") if k in ev}, cur[eid], [], eid)
    save(HEART_POLISH, polish)
    print("退回", n, "句")


def acts_of(text: str, cast: list, npc: str):
    """旁白里的动作词决定剧情里角色摆什么动作（build_heart_events.line_acts），改写不能改变它。"""
    sys.path.insert(0, str(ROOT / "tools/data"))
    import build_heart_events
    return json.dumps(build_heart_events.line_acts(text, cast, npc), sort_keys=True, ensure_ascii=False)


def conflicts(path: Path) -> list[str]:
    lines = path.read_text(encoding="utf-8").splitlines()
    start = next((i for i, l in enumerate(lines) if "冲突点" in l), None)
    if start is None:
        return []
    out = []
    for l in lines[start + 1:]:
        cells = [c.strip() for c in re.split(r"\s*\|\s*|\t", l.strip().strip("|")) if c.strip()]
        if len(cells) >= 2 and not set(cells[0]) <= set("-: "):
            out.append(" ｜ ".join(cells))
    return out


def check(old: str, new: str) -> str:
    if not new:
        return "空"
    if sorted(PH.findall(old)) != sorted(PH.findall(new)):
        return "占位符变了"
    if "\n" in new:
        return "有换行"
    return ""


def apply(batch: str, reply: Path, tag: str = "") -> None:
    """tag 非空时是补改轮：只写回回复里有的条目，记录另存 changes/<批次>_<tag>.json。"""
    kind, arg = batches()[batch]
    got = parse_reply(reply)
    changes, problems = [], []
    if kind == "daily":
        doc = load(DAILY)
        life_doc = load(LOC / "npc_life.json")
        life = life_doc["entries"]
        expected = 0
        for npc in arg:
            for r in doc["npcs"][npc]:
                expected += 1
                code = short(r["id"])
                old = life[r["text_key"]]["zh"] if "text_key" in r else r["text"][0]
                new = got.get(code)
                if new is None:
                    if not tag:
                        problems.append(f"{code} 回复里没有")
                    continue
                new = strip_speaker(old, new)
                bad = check(old, new)
                if not bad and r["category"] in ("event_followup", "relationship"):
                    keys = lost_keywords(old, new, npc, loose=bool(tag))
                    if keys:
                        bad = f"事件词丢了（{'、'.join(keys[:6])}）"
                if bad:
                    problems.append(f"{code} {bad}：{new}")
                    continue
                if new == old:
                    continue
                if "text_key" in r:
                    e = life[r["text_key"]]
                    e["zh"] = new
                    for lang in ("en", "ja"):
                        e.setdefault("status", {})[lang] = "missing"
                    if NOTE not in e.get("context", ""):
                        e["context"] = e.get("context", "") + NOTE
                else:
                    r["text"] = [new]
                changes.append({"id": r["id"], "category": r["category"], "before": old, "after": new})
        save(DAILY, doc)
        save(LOC / "npc_life.json", life_doc)
    elif kind == "heart":
        polish = load(HEART_POLISH)
        events = load(HEART_CFG)["events"]
        expected = 0
        for npc in arg:
            for code, eid, path, who, old in heart_rows(npc):
                expected += 1
                new = got.get(code)
                if new is None:
                    if not tag:
                        problems.append(f"{code} 回复里没有")
                    continue
                new = strip_speaker(old, new)
                bad = check(old, new)
                if not bad and protect_lost(old, new):
                    bad = "定稿原话丢了（" + "、".join(protect_lost(old, new)) + "）"
                if not bad and who == "旁白":
                    cast, owner_npc = events[eid].get("cast", []), events[eid]["npc"]
                    if acts_of(old, cast, owner_npc) != acts_of(new, cast, owner_npc):
                        bad = "动作词变了"
                if bad:
                    problems.append(f"{code} {bad}：{new}")
                    continue
                if new == old:
                    continue
                rev = polish["events"].setdefault(eid, {"title": events[eid]["title"], "edits": []})
                script = rev.get("script")
                if script and path[0] in script:  # 用户定过的整段剧本：直接改剧本里的句子
                    owner = script
                    for part in path[:-1]:
                        owner = owner[part]
                    if owner[path[-1]] != old:
                        problems.append(f"{code} 剧本原句对不上")
                        continue
                    owner[path[-1]] = new
                    changes.append({"id": code, "event": eid, "who": who, "before": old, "after": new})
                    continue
                hit = next((e for e in rev.setdefault("edits", []) if e["path"] == path), None)
                if hit:
                    hit["after"] = new
                else:
                    rev["edits"].append({"path": path, "before": old, "after": new})
                changes.append({"id": code, "event": eid, "who": who, "before": old, "after": new})
        save(HEART_POLISH, polish)
    else:
        expected = 0
        docs = {}
        for spec in arg:
            for table, key, e in loc_entries(spec):
                expected += 1
                doc = docs.setdefault(table, load(LOC / f"{table}.json"))
                entry = doc["entries"][key]
                new = got.get(key)
                if new is None:
                    if not tag:
                        problems.append(f"{key} 回复里没有")
                    continue
                new = strip_speaker(entry["zh"], new)
                bad = check(entry["zh"], new)
                if bad:
                    problems.append(f"{key} {bad}：{new}")
                    continue
                if new == entry["zh"]:
                    continue
                changes.append({"id": key, "before": entry["zh"], "after": new})
                entry["zh"] = new
                for lang in ("en", "ja"):
                    if lang in entry:
                        entry.setdefault("status", {})[lang] = "missing"
                if NOTE not in entry.get("context", ""):
                    entry["context"] = entry.get("context", "") + NOTE
        for table, doc in docs.items():
            save(LOC / f"{table}.json", doc)
    out = REPORT / "changes" / (f"{batch}_{tag}.json" if tag else f"{batch}.json")
    out.parent.mkdir(parents=True, exist_ok=True)
    found = conflicts(reply)
    save(out, {"batch": batch, "expected": expected, "changed": len(changes), "problems": problems, "conflicts": found, "changes": changes})
    if found:
        with (REPORT / "冲突清单.md").open("a", encoding="utf-8") as f:
            f.write(f"\n## {batch}\n" + "\n".join(f"- {c}" for c in found) + "\n")
    print(f"{batch}：应有 {expected} 条，回复 {len(got)} 条，改动 {len(changes)} 条，问题 {len(problems)} 条")
    for p in problems[:20]:
        print("  ", p)


def plan() -> None:
    nm = names()
    life = load(LOC / "npc_life.json")["entries"]
    daily = load(DAILY)["npcs"]
    lines = ["# 中文活人感改写批次表（2026-11-19）", "",
             "工具：`tools/data/text_rewrite_batches.py`；包和 Gemini 回复存 `F:/gg_api/gemini_work/text_rewrite_20261119/`；每批改动记录在 `changes/<批次>.json`。", "",
             "| 批次 | 内容 | 条数 | 字数 | 状态 |", "|---|---|---|---|---|"]
    for b, (kind, arg) in batches().items():
        if kind == "daily":
            texts = [life[r["text_key"]]["zh"] if "text_key" in r else r["text"][0] for n in arg for r in daily[n]]
            what = "日常台词：" + "、".join(nm[n] for n in arg)
        elif kind == "heart":
            texts = [x[4] for n in arg for x in heart_rows(n)]
            what = "好感剧情：" + "、".join(nm[n] for n in arg)
        else:
            texts = [e["zh"] for s in arg for _t, _k, e in loc_entries(s)]
            what = "文本表：" + "、".join(arg)
        lines.append(f"| {b} | {what} | {len(texts)} | {sum(len(t) for t in texts)} | 待做 |")
    lines += ["| F01～ | 节日对白（config/festival_dialogues.json，原件生成） | — | 约 7.9 万 | 待方案确认（覆盖层） |",
              "| M01～ | 村民来信（config/npc_mail.json，原件 V1.4 生成，1601 封） | — | 约 13 万 | 待方案确认（覆盖层） |", "",
              "顺序：D01、H01 先做（千夏、守一）→ 其余 D/H 按组交替 → L 文本表 → 节日、邮件（方案确认后）。",
              "npc_life.json 的场合句随日常台词批次一起改，不单列。"]
    REPORT.mkdir(parents=True, exist_ok=True)
    (REPORT / "批次.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines[-40:]))


# ===== 节日对白、村民来信：原件生成，改写写进覆盖层（主管 2026-11-19 批准）=====
FEST_CFG = ROOT / "config/festival_dialogues.json"
MAIL_CFG = ROOT / "config/npc_mail.json"
FEST_OVERLAY = ROOT / "data/dialogue_polish/festival_text.json"
MAIL_OVERLAY = ROOT / "data/dialogue_polish/mail_text.json"
CJK_RE = re.compile(r"[一-鿿]")
LEAF_SKIP = {"name", "host", "source", "sender", "phase", "id", "ids", "content_notice", "dev_status", "cycle",
             "signoff", "npc", "kind", "attachments", "after"}
NL = "⏎"


def _leaves(node, path, out):
    if isinstance(node, dict):
        for k, v in node.items():
            if k in LEAF_SKIP and not isinstance(v, (dict, list)):
                continue
            _leaves(v, path + [k], out)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            _leaves(v, path + [{"id": v["id"]} if isinstance(v, dict) and "id" in v else i], out)
    elif isinstance(node, str) and len(node) > 8 and CJK_RE.search(node):
        out.append((path, node))


def overlay_batches() -> dict:
    fest = load(FEST_CFG)
    out = {}
    for n, fid in enumerate(fest["festivals"], 1):
        # 盖章赛主持词 extra_host_lines 是用户定的原样板，不改
        out["F%02d" % n] = ("fest", [fid] + (["dev_lines"] if n == 1 else []))
    ids = [p["id"] for p in load(ROOT / "config/npc_roster.json")["people"]]
    for n, i in enumerate(range(0, len(ids), 4), 1):
        out["E%02d" % n] = ("mail", ids[i:i + 4])
    return out


def overlay_rows(kind: str, arg: list) -> list:
    """(编号前缀内序号用) [(路径, 原句, 说明)]，原句取覆盖层套用前的生成结果。"""
    nm = names()
    rows = []
    if kind == "fest":
        sys.path.insert(0, str(ROOT / "tools/data"))
        import build_festival_dialogues as bf
        data = bf.build()
        for key in arg:
            out = []
            if key in ("dev_lines", "extra_host_lines"):
                _leaves(data[key], [key], out)
            else:
                _leaves(data["festivals"][key], ["festivals", key], out)
            for path, text in out:
                who = next((nm[p] for p in path if isinstance(p, str) and p in nm), "")
                rows.append((path, text, f"{data['festivals'].get(path[1], {}).get('name', path[0])}｜{who or '主持/告示'}｜{'/'.join(str(p) for p in path[2:] if not (isinstance(p, str) and p in nm))}"))
    else:
        sys.path.insert(0, str(ROOT / "tools/data"))
        import build_npc_mail as bm
        for letter in bm.build():
            if letter["npc"] not in arg:
                continue
            for field in ("subject", "body"):
                text = letter.get(field, "")
                if isinstance(text, str) and CJK_RE.search(text) and (field == "body" or len(text) > 8):
                    rows.append((["letters", {"id": letter["id"]}, field], text, f"{nm[letter['npc']]}｜{letter['kind']}｜{'标题' if field == 'subject' else '正文'}"))
    return rows


def pack_overlay(batch: str) -> Path:
    kind, arg = overlay_batches()[batch]
    parts = [(WORK / "改写规则.md").read_text(encoding="utf-8"),
             "\n\n# ===== 风格样本 =====\n", STYLE.read_text(encoding="utf-8")]
    for title, path in CONTEXT_DOCS:
        parts.append(f"\n\n# ===== {title} =====\n" + path.read_text(encoding="utf-8"))
    nm = names()
    people = {p["id"]: p for p in load(CHARS)["people"]}
    if kind == "fest":
        parts.append("\n\n# ===== 全村人物速查（名字｜身份｜说话样子）=====\n" + "\n".join(
            f"{nm[i]}｜{people.get(i, {}).get('role', '')}｜{people.get(i, {}).get('voice_sample', '')}" for i in nm))
        parts.append("\n\n# ===== 本批原文：节日对白（编号｜节日｜说话人｜场合｜原文）=====\n"
                     "pre=开场前，post=结束后，B/C=当年轮换版本，dating/married=恋人/配偶，host_lines=主持词，programs=小节目，mail=节日预告信。"
                     "节日规则、时间、地点、得分方法照原文不改。原文里的 ⏎ 是换行，改写后照样用 ⏎。\n")
    else:
        for npc in arg:
            parts.append(f"\n\n# ===== 人物资料：{nm[npc]}（{npc}）=====\n" + char_block(npc))
        parts.append("\n\n# ===== 本批原文：村民来信（编号｜写信人｜信的种类｜标题或正文｜原文）=====\n"
                     "信是村民写给玩家的，比当面说话可以稍长、稍完整，但仍要像这个人随手写的，不要书信腔。"
                     "wish_offer/progress/thanks 是心愿委托的发出、进展、感谢，要求的东西和数量不改。原文里的 ⏎ 是换行，改写后照样用 ⏎。\n")
    rows = overlay_rows(kind, arg)
    mapping = {}
    for n, (path, text, ctx) in enumerate(rows, 1):
        code = f"{batch.lower()}.{n:04d}"
        mapping[code] = {"path": path, "before": text}
        parts.append(f"{code}｜{ctx}｜{text.replace(chr(10), NL)}\n")
    out = WORK / "packs" / f"{batch}.txt"
    out.write_text("".join(parts), encoding="utf-8")
    (WORK / "packs" / f"{batch}.map.json").write_text(json.dumps(mapping, ensure_ascii=False), encoding="utf-8")
    print(out, len(rows), "条", sum(len(t) for _p, t, _c in rows), "字")
    return out


def apply_overlay(batch: str, reply: Path, tag: str = "") -> None:
    kind, _arg = overlay_batches()[batch]
    overlay_path = FEST_OVERLAY if kind == "fest" else MAIL_OVERLAY
    doc = load(overlay_path) if overlay_path.exists() else {"version": 1, "edits": []}
    index = {json.dumps(e["path"], ensure_ascii=False): e for e in doc["edits"]}
    mapping = json.loads((WORK / "packs" / f"{batch}.map.json").read_text(encoding="utf-8"))
    got = parse_reply(reply)
    changes, problems = [], []
    for code, m in mapping.items():
        new = got.get(code)
        if new is None:
            if not tag:
                problems.append(f"{code} 回复里没有")
            continue
        old = m["before"]
        new = strip_speaker(old, new.replace(NL, "\n"))
        bad = check(old, new.replace("\n", ""))
        if bad:
            problems.append(f"{code} {bad}：{new}")
            continue
        if new == old:
            continue
        key = json.dumps(m["path"], ensure_ascii=False)
        if key in index:
            index[key]["after"] = new
        else:
            index[key] = {"path": m["path"], "before": old, "after": new}
            doc["edits"].append(index[key])
        changes.append({"id": code, "path": m["path"], "before": old, "after": new})
    save(overlay_path, doc)
    out = REPORT / "changes" / (f"{batch}_{tag}.json" if tag else f"{batch}.json")
    found = conflicts(reply)
    save(out, {"batch": batch, "expected": len(mapping), "changed": len(changes), "problems": problems, "conflicts": found, "changes": changes})
    if found:
        with (REPORT / "冲突清单.md").open("a", encoding="utf-8") as f:
            f.write(f"\n## {batch}\n" + "\n".join(f"- {c}" for c in found) + "\n")
    print(f"{batch}：应有 {len(mapping)} 条，回复 {len(got)} 条，改动 {len(changes)} 条，问题 {len(problems)} 条")
    for p in problems[:10]:
        print("  ", p)


BASE_COMMIT = "29782e6d7"  # 改写开始前的版本，取原句和原剧情做关键词对照
STOP = set("我你他她它们的了是在不就也都还这那个一有么吗呢吧啊着过和把说要会去来到看得地很又再才让给被对从跟里上下中么呀嘛啦哦么，。？！、…—“”‘’：；（）《》 ")
_kw_cache: dict = {}


def _git_json(path: str):
    import subprocess
    if path not in _kw_cache:
        out = subprocess.run(["git", "show", f"{BASE_COMMIT}:{path}"], capture_output=True, cwd=ROOT).stdout
        _kw_cache[path] = json.loads(out.decode("utf-8"))
    return _kw_cache[path]


def _bigrams(text: str) -> set:
    return {text[i:i + 2] for i in range(len(text) - 1) if not (set(text[i:i + 2]) & STOP)}


def event_words(npc: str) -> set:
    """该村民原剧情全文和全村人名里出现过的词（两字一组），用来认出句子里的“具体的人、物、事”。"""
    key = "words:" + npc
    if key not in _kw_cache:
        text = []
        for eid, ev in _git_json("config/heart_events.json")["events"].items():
            if ev["npc"] == npc or npc in ev.get("cast", []):
                text.append(ev["title"])
                text.append(json.dumps(ev["lines"], ensure_ascii=False))
                text.append(ev.get("after", ""))
        names = "".join(p["name"] + "／" + p["name"][-2:] for p in load(ROOT / "config/npc_roster.json")["people"])
        _kw_cache[key] = _bigrams("".join(text)) | _bigrams(names)
    return _kw_cache[key]


def common_count(bigram: str) -> int:
    """这个词在改写前全村日常台词里出现在几句中；常用词（今天、理由、位置）不算具体事件词。"""
    if "df" not in _kw_cache:
        from collections import Counter
        df = Counter()
        for rows in _git_json("data/dialogue_polish/daily_dialogues.json")["npcs"].values():
            for r in rows:
                df.update(_bigrams("".join(r.get("text", []))))
        _kw_cache["df"] = df
    return _kw_cache["df"][bigram]


def lost_keywords(old: str, new: str, npc: str, loose: bool = False) -> list:
    """原句里的具体词（剧情和人名里出现过的）新句至少要留一半；不够就返回原句关键词，交人工重写。"""
    keys = {k for k in _bigrams(old) & event_words(npc) if common_count(k) <= 12}  # 只看少见的具体词
    if not keys:
        return []
    kept = {k for k in keys if k in new}
    if loose:  # 补漏轮：保留至少一个具体词就算过
        return [] if kept else sorted(keys)
    return [] if len(kept) * 2 >= len(keys) else sorted(keys)


def audit_keywords() -> None:
    """核查已写回的剧情后续句、关系句：事件词丢了的改回原句，记进该批 problems，等补漏轮重写。"""
    base = _git_json("data/dialogue_polish/daily_dialogues.json")["npcs"]
    base_life = _git_json("config/localization/npc_life.json")["entries"]
    doc = load(DAILY)
    life_doc = load(LOC / "npc_life.json")
    life = life_doc["entries"]
    owner = {npc: b for b, (kind, arg) in batches().items() if kind == "daily" for npc in arg}
    flagged = []
    for npc, rows in doc["npcs"].items():
        old_rows = {r["id"]: r for r in base[npc]}
        for r in rows:
            if r["category"] not in ("event_followup", "relationship") or r["id"] not in old_rows:
                continue
            o = old_rows[r["id"]]
            old = base_life[o["text_key"]]["zh"] if "text_key" in o else o["text"][0]
            new = life[r["text_key"]]["zh"] if "text_key" in r else r["text"][0]
            if old == new:
                continue
            keys = lost_keywords(old, new, npc)
            if not keys:
                continue
            flagged.append((owner[npc], short(r["id"]), old, new, keys))
            if "text_key" in r:
                life[r["text_key"]]["zh"] = old
            else:
                r["text"] = [old]
    save(DAILY, doc)
    save(LOC / "npc_life.json", life_doc)
    by_batch: dict = {}
    for b, code, old, new, keys in flagged:
        by_batch.setdefault(b, []).append(f"{code} 事件词丢了（{'、'.join(keys[:6])}）：{new}")
    for b, probs in by_batch.items():
        path = REPORT / "changes" / f"{b}.json"
        if path.exists():
            rec = load(path)
            rec["problems"] = sorted(set(rec["problems"]) | set(probs))
            save(path, rec)
    lines = ["# 剧情后续句、关系句事件词核查（2026-11-19）", "",
             "原句里出现在剧情或人名中的词，新句保留不到一半的，已改回原句，等补漏轮重写。", "",
             "| 批次 | 编号 | 原句 | 被退回的改写 | 原句关键词 |", "|---|---|---|---|---|"]
    lines += [f"| {b} | {c} | {o} | {n} | {'、'.join(k[:6])} |" for b, c, o, n, k in flagged]
    (REPORT / "事件词核查.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"核查完：退回 {len(flagged)} 条", {b: len(v) for b, v in by_batch.items()})


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "plan":
        plan()
    elif cmd == "pack" and sys.argv[2][0] in "FE":
        pack_overlay(sys.argv[2])
    elif cmd == "apply" and sys.argv[2][0] in "FE":
        apply_overlay(sys.argv[2], Path(sys.argv[3]), sys.argv[4] if len(sys.argv) > 4 else "")
    elif cmd == "pack":
        p = pack(sys.argv[2])
        print(p, len(p.read_text(encoding="utf-8")), "字符")
    elif cmd == "protect":
        restore_protected()
    elif cmd == "audit":
        audit_keywords()
    elif cmd == "packmiss":
        print(pack_missing(sys.argv[2], sys.argv[3:]))
    elif cmd == "apply":
        apply(sys.argv[2], Path(sys.argv[3]), sys.argv[4] if len(sys.argv) > 4 else "")
