"""把 tools/data/battle_translations.py 的英日初译写进 config/localization/battle.json。

只填 en、ja 和 status（draft），不动简中、说明和占位符；没写译文的条目照旧缺译。
--check：只检查有没有没对上的条目、译文要不要更新，不写文件。
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from battle_translations import BODY_SKILLS, BY_KEY, INSECTS, PASSIVES, SKILLS  # noqa: E402
from build_battle_text import body_key, parse_body_names  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TABLE = ROOT / "config/localization/battle.json"
INSIGHT = ROOT / "core/battle_insight.gd"


def passive_entries() -> dict:
    """被动名的条目：简中和 core/battle_insight.gd 的 PASSIVES 核对，对不上就报错（被动改名后要同步这里）。"""
    code = INSIGHT.read_text(encoding="utf-8")
    out = {}
    for pid, (zh, en, ja) in PASSIVES.items():
        if f'"{pid}": ["{zh}", ' not in code:
            raise SystemExit(f"被动 {pid} 的简中在 core/battle_insight.gd 里对不上：{zh}")
        out[f"battle.passive.{pid}.name"] = {"zh": zh, "en": en, "ja": ja,
            "context": "习性被动的名字（斗虫提示条、虫的被动说明）",
            "source": "ui/battle/battle_text.gd:passive_name（简中在 core/battle_insight.gd 的 PASSIVES）",
            "placeholders": [], "status": {"en": "draft", "ja": "draft"}}
    return out


def body_skill_entries() -> dict:
    """按体形和虫名的招名条目：从 ui/battle/battle_text.gd 的 BODY_NAMES 自动生成。"""
    out = {}
    for body_or_sp, mapping in parse_body_names().items():
        for skill_id, zh in mapping.items():
            key = body_key(body_or_sp, skill_id)
            got = BODY_SKILLS.get(zh) or SKILLS.get(zh)
            en, ja = got if got else ("", "")
            out[key] = {
                "zh": zh, "en": en, "ja": ja,
                "context": f"按体形显示的招名：{body_or_sp}的「{skill_id}」（斗虫画面的飘字、虫的详情、虫箱技能栏）",
                "source": "ui/battle/battle_text.gd:BODY_NAMES",
                "placeholders": [],
                "status": {"en": "draft" if en else "missing", "ja": "draft" if ja else "missing"},
            }
    return out


def wanted(key: str, entry: dict):
    if key in BY_KEY:
        return BY_KEY[key]
    if key.startswith("battle.passive.") and key.endswith(".name"):
        got = PASSIVES.get(key.split(".")[2])
        return got[1:] if got else None
    if key.startswith("battle.insect."):
        return INSECTS.get(entry["zh"])
    if key.startswith("battle.skill."):
        return SKILLS.get(entry["zh"])
    if key.startswith("battle.skill_body."):
        return BODY_SKILLS.get(entry["zh"]) or SKILLS.get(entry["zh"])
    return None


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="填斗虫文本表的英日初译")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    text = TABLE.read_text(encoding="utf-8")
    table = json.loads(text)
    entries = table["entries"]
    missing, changed = [], 0
    for key, entry in {**passive_entries(), **body_skill_entries()}.items():
        if key not in entries:
            entries[key] = entry
            changed += 1
        elif entries[key]["zh"] != entry["zh"]:
            entries[key]["zh"] = entry["zh"]
            changed += 1
    used_insects, used_skills, used_body_skills = set(), set(), set()
    for key, entry in entries.items():
        if entry.get("retired"):
            continue
        got = wanted(key, entry)
        if got is None:
            missing.append(f"{key}（{entry['zh']}）")
            continue
        if key.startswith("battle.insect."):
            used_insects.add(entry["zh"])
        if key.startswith("battle.skill."):
            used_skills.add(entry["zh"])
        if key.startswith("battle.skill_body."):
            used_body_skills.add(entry["zh"])
        en, ja = got
        status = dict(entry.get("status", {}))
        if entry.get("en") != en or entry.get("ja") != ja:
            changed += 1
            entry["en"], entry["ja"] = en, ja
            for lang in ("en", "ja"):
                if status.get(lang) in (None, "", "missing"):
                    status[lang] = "draft"
            entry["status"] = status
    unused = (
        [k for k in BY_KEY if k not in entries]
        + sorted(set(INSECTS) - used_insects)
        + sorted(set(SKILLS) - used_skills)
        + sorted(set(BODY_SKILLS) - used_body_skills)
    )
    if missing:
        print("没写译文的条目：", "、".join(missing))
    if unused:
        print("译文表里有、文本表里没有的（可能改名或删了）：", "、".join(unused))
    if args.check:
        print("译文要更新" if changed else "译文最新", f"（{changed} 条不同）")
        return 1 if changed or missing else 0
    if changed:
        TABLE.write_text(json.dumps(table, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"写了 {changed} 条；没写译文的 {len(missing)} 条")
    return 0


if __name__ == "__main__":
    sys.exit(main())
