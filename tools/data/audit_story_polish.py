"""核对剧情润色仅改显示文本，输出逐事件改动清单和保护路径证据。"""
from collections import Counter
from copy import deepcopy
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BASELINE = "2c3b2e809eb40eed776303bbca0c4fc93a85cd2a"
REPORT = ROOT / "reports/codex_dialogue_20261109"


def read_json(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def structural(event):
    value = deepcopy(event)
    value["after"] = ""
    value["reactions"] = {k: "" for k in value["reactions"]}

    def walk(lines):
        for line in lines:
            if line["t"] in ("say", "narr"):
                line["text"] = ""
            if line["t"] == "choice":
                for option in line["options"]:
                    option["text"] = ""
                    walk(option["lines"])
    walk(value["lines"])
    return value


def changed(a, b, path=""):
    if isinstance(a, dict):
        assert set(a) == set(b), path
        return sum((changed(a[k], b[k], f"{path}/{k}") for k in a), [])
    if isinstance(a, list):
        assert len(a) == len(b), path
        return sum((changed(x, y, f"{path}/{i}") for i, (x, y) in enumerate(zip(a, b))), [])
    return [] if a == b else [{"path": path, "before": a, "after": b}]


def main():
    before = json.loads(subprocess.check_output(["git", "show", f"{BASELINE}:config/heart_events.json"], cwd=ROOT).decode("utf-8"))["events"]
    after = read_json("config/heart_events.json")["events"]
    assert set(before) == set(after) and len(after) == 370
    per_event = {}
    for eid in before:
        assert structural(before[eid]) == structural(after[eid]), f"非文本剧情字段变化：{eid}"
        edits = changed(before[eid], after[eid])
        per_event[eid] = {"title": before[eid]["title"], "changes": edits, "change_count": len(edits)}
    story = read_json("data/dialogue_polish/story_text.json")
    source_set = set()
    for row in story["entries"]:
        assert row["source"] not in source_set, row["id"]
        source_set.add(row["source"])
        assert re.findall(r"%[sd]", row["source"]) == re.findall(r"%[sd]", row["text"]), row["id"]
        code = (ROOT / row["file"]).read_text(encoding="utf-8")
        assert row["source"].replace("\n", "\\n") in code, "润色表原句已不在对应源文件：" + row["id"]
    protected = subprocess.check_output(["git", "diff", "--name-only", BASELINE, "--", "docs/design_source", "*mail*", "*邮件*"], cwd=ROOT).decode("utf-8").strip()
    assert not protected, "保护路径有变化：" + protected
    result = {"baseline": BASELINE, "heart_events": len(after), "changed_events": sum(bool(p["changes"]) for p in per_event.values()),
              "heart_text_edits": sum(p["change_count"] for p in per_event.values()), "structure_unchanged": True,
              "protected_source_and_mail_diff": [], "story_edits": len(story["entries"]),
              "story_by_file": dict(Counter(r["file"] for r in story["entries"])), "story_format_parameters_unchanged": True,
              "per_event": per_event}
    REPORT.mkdir(parents=True, exist_ok=True)
    (REPORT / "剧情文本复核.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in result.items() if k != "per_event"}, ensure_ascii=False))


if __name__ == "__main__":
    main()
