"""活人感改写（2026-11-19）辅助：测试里写死的中文句子（原件原话、规则说明）改写后不能丢。
扫 tests/ 下所有 .gd 的中文字面量（3 字以上、不含格式符），凡是改写前原文含有、改写后不含的，退回原句：
文本表退回 zh 与状态，节日/邮件覆盖层删掉那条，好感剧情退回逐句覆盖，日常台词退回原句。
用法：python -X utf8 tools/data/text_rewrite_test_pins.py"""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = "29782e6d7"
CJK = re.compile(r"[一-鿿]")
LIT = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def git_json(path):
    return json.loads(subprocess.run(["git", "show", f"{BASE}:{path}"], capture_output=True, cwd=ROOT).stdout.decode("utf-8"))


def load(p):
    return json.loads(p.read_text(encoding="utf-8"))


def save(p, doc, indent):
    p.write_text(json.dumps(doc, ensure_ascii=False, indent=indent) + "\n", encoding="utf-8", newline="\n")


pins = set()
for f in (ROOT / "tests").rglob("*.gd"):
    for lit in LIT.findall(f.read_text(encoding="utf-8")):
        lit = lit.replace("\\n", "\n")
        parts = [p.strip() for p in re.split(r"%[sd]|\{[^}]*\}", lit)]
        for part in parts:
            # 4 字以上的片段都算；3 字的只认测试里整句就是这 3 个字的关键词（如“选斧头”）
            if CJK.search(part) and (len(part) >= 4 or (len(part) == 3 and part == lit.strip())):
                pins.add(part)


def lost(old, new):
    return [p for p in pins if p in old and p not in new]


log = []
# 文本表
index = load(ROOT / "config/localization/index.json")
for name in index["tables"]:
    path = ROOT / "config/localization" / name
    doc = load(path)
    base = git_json(f"config/localization/{name}")["entries"]
    hit = False
    for k, e in doc["entries"].items():
        if k in base and base[k]["zh"] != e["zh"] and lost(base[k]["zh"], e["zh"]):
            doc["entries"][k] = base[k]
            log.append(f"文本表 {k}：{lost(base[k]['zh'], e['zh'])[:2]}")
            hit = True
    if hit:
        save(path, doc, 1)
# 村民邮件旧覆盖层。节日新稿由 check_festival_text.py 按结构核对。
for name in ("mail_text.json",):
    path = ROOT / "data/dialogue_polish" / name
    doc = load(path)
    keep = []
    for e in doc["edits"]:
        if lost(e["before"], e["after"]):
            log.append(f"{name} {e['path']}：{lost(e['before'], e['after'])[:2]}")
        else:
            keep.append(e)
    doc["edits"] = keep
    save(path, doc, 2)
# 日常台词
daily_path = ROOT / "data/dialogue_polish/daily_dialogues.json"
daily = load(daily_path)
base_daily = {r["id"]: r for rows in git_json("data/dialogue_polish/daily_dialogues.json")["npcs"].values() for r in rows}
for rows in daily["npcs"].values():
    for r in rows:
        b = base_daily.get(r["id"])
        if b and "text" in b and "text_key" not in r and lost(b["text"][0], r["text"][0]):
            log.append(f"日常 {r['id']}：{lost(b['text'][0], r['text'][0])[:2]}")
            r["text"] = b["text"]
save(daily_path, daily, 2)
# 好感剧情：逐句覆盖 / 整段剧本
polish_path = ROOT / "data/dialogue_polish/heart_events.json"
polish = load(polish_path)
base_polish = git_json("data/dialogue_polish/heart_events.json")["events"]
for eid, rev in polish["events"].items():
    for e in rev.get("edits", []):
        old = next((x["after"] for x in base_polish.get(eid, {}).get("edits", []) if x["path"] == e["path"]), e["before"])
        if lost(old, e["after"]):  # 和改写前游戏里实际的句子比
            log.append(f"剧情 {eid} {e['path']}：{lost(old, e['after'])[:2]}")
            e["after"] = old
    if "script" in rev and "script" in base_polish.get(eid, {}):
        def walk(cur, old, path):
            if isinstance(cur, dict):
                for k in cur:
                    if k in old:
                        cur[k] = walk(cur[k], old[k], path + [k])
            elif isinstance(cur, list):
                for i in range(min(len(cur), len(old))):
                    cur[i] = walk(cur[i], old[i], path + [i])
            elif isinstance(cur, str) and isinstance(old, str) and lost(old, cur):
                log.append(f"剧情剧本 {eid} {path}：{lost(old, cur)[:2]}")
                return old
            return cur
        walk(rev["script"], base_polish[eid]["script"], [])
save(polish_path, polish, 2)
print(f"测试固定句 {len(pins)} 条，退回 {len(log)} 处")
for line in log:
    print(" ", line[:160])
