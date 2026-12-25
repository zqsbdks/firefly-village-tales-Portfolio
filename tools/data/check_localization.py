"""文本表检查器（2026-11-10，路线图 M0-03）。

检查 config/localization/ 的中英日文本表和代码里的取文本调用：
  * 表结构：每条有简中原文、上下文、来源；译文状态合法。
  * 漏键：代码里 Loc.t / Loc.plural 用到的键都在表里（拼接的键检查前缀下至少有一条；"a.%s.b" % 值 格式化的键检查表里至少对上一条）。
  * 中文漂移：Loc.wrap("键", "中文") 的中文和表里的简中原文一致。
  * 占位符错配：各语言译文的 {名字} 和输入占位 {动作} / {key:动作} 与简中一致；命名参数不许和动作 ID 重名。
  * 残留硬编码：index.json 里登记为“已迁移”的函数中，不许再有不经 Loc 的中文字符串。
另外 --inventory 输出全游戏玩家可见文本的分布统计（含中文字符串数，作文本清单的底数）。

用法：python tools/data/check_localization.py [--root 目录] [--inventory] [--strict] [--json]
缺译（英文、日文为空）默认只计数不算错；--strict 时也算错。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CJK = re.compile(r"[぀-ヿ㐀-鿿！-～　-〿]")
STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
NAMED = re.compile(r"\{([a-z][a-z0-9_]*)\}")
INPUT = re.compile(r"\{key:([a-z][a-z0-9_]*)\}")
CALL_T = re.compile(r'Loc\.(t|plural)\(\s*"([^"]+)"(\s*[+%])?')
FORMAT_SPEC = re.compile(r"%(?:0?\d+)?[sd]")
CALL_WRAP = re.compile(r'Loc\.wrap\(\s*"([^"]+)"(\s*\+)?\s*(?:[^,]*?)?,\s*"((?:[^"\\]|\\.)*)"')
WRAP_ANY = re.compile(r'Loc\.wrap\(')
ACTION_ROW = re.compile(r'\["([a-z0-9_]+)", "[^"]*", "[^"]*", "(?:world|book|global)"\]')
STATUSES = {"missing", "draft", "machine", "reviewed", "final"}
BACKSLASH = chr(92)

# 文本清单的分类（路径前缀 -> 分类）；没列的 config/*.json 归“其他资料”，审计和原件引用表不算玩家可见。
INVENTORY_GROUPS = [
    ("界面与提示（ui/）", ["ui/"]),
    ("规则、错误与系统文字（runtime/、core/）", ["runtime/", "core/"]),
    ("物品", ["config/items_v2.json"]),
    ("日常对白", ["data/dialogue_polish/daily_dialogues.json", "config/npc_dialogues.json"]),
    ("节日对白", ["config/festival_dialogues.json"]),
    ("好感剧情", ["data/dialogue_polish/heart_events.json", "config/heart_events.json"]),
    ("主线剧情", ["data/dialogue_polish/story_text.json"]),
    ("邮件", ["config/npc_mail.json"]),
    ("斗虫解说", ["data/battle_commentary.json"]),
    ("村民资料", ["config/npc_roster.json", "config/villagers.json", "config/npc_places.json", "config/spouse_rooms.json"]),
]
NOT_PLAYER_VISIBLE = {"config/reference_catalog.json", "config/content_registry.json", "config/items_v1_ids.json", "config/art_variants.json", "config/balance.json", "config/dialogue_selection.json"}


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def action_ids(root: Path) -> set[str]:
    path = root / "ui/clear_farm/input_bindings.gd"
    return set(ACTION_ROW.findall(path.read_text(encoding="utf-8"))) if path.exists() else set()


def tokens(text: str, actions: set[str] = frozenset()) -> tuple[list[str], list[str]]:
    """(命名参数, 输入占位)；{动作ID} 和 {key:动作ID} 都算输入占位，由界面层换成键位。"""
    found = set(NAMED.findall(text))
    named = sorted(found - set(actions))
    inputs = sorted({"key:" + a for a in INPUT.findall(text)} | {a for a in found if a in actions})
    return named, inputs


def load_tables(root: Path, errors: list[str]) -> tuple[dict, dict]:
    base = root / "config/localization"
    index_path = base / "index.json"
    if not index_path.exists():
        errors.append("缺 config/localization/index.json")
        return {}, {}
    index = load_json(index_path)
    langs = [str(l.get("id")) for l in index.get("languages", [])]
    if not langs or langs[0] != "zh":
        errors.append("index.json 的 languages 第一项必须是 zh（简中是源语言）")
    entries: dict = {}
    for name in index.get("tables", []):
        path = base / name
        if not path.exists():
            errors.append(f"index.json 登记的表不存在：{name}")
            continue
        table = load_json(path)
        for key, entry in table.get("entries", {}).items():
            if key in entries:
                errors.append(f"文本键重复：{key}（{name}）")
            entry = dict(entry)
            entry["_table"] = name
            entries[key] = entry
    return index, entries


def check_entries(index: dict, entries: dict, actions: set[str], errors: list[str], stats: dict) -> None:
    langs = [str(l.get("id")) for l in index.get("languages", [])]
    key_shape = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+(@one)?$")
    for key, entry in entries.items():
        where = f"{key}（{entry['_table']}）"
        if not key_shape.match(key):
            errors.append(f"文本键不合规范（小写字母数字下划线、用点分段）：{where}")
        zh = str(entry.get("zh", ""))
        if not zh:
            errors.append(f"缺简中原文：{where}")
        for field in ("context", "source"):
            if not str(entry.get(field, "")).strip():
                errors.append(f"缺 {field}：{where}")
        named, inputs = tokens(zh, actions)
        declared = sorted(entry.get("placeholders", []))
        for name in declared:
            if name in actions:
                errors.append(f"命名参数和动作 ID 重名：{{{name}}}（{where}），动作 ID 留给输入占位，参数换个名字")
        if sorted(set(declared) - actions) != named:
            errors.append(f"placeholders 字段和简中原文的占位符不一致：{where} 写的 {declared}，原文里是 {named}")
        for lang in langs[1:]:
            text = str(entry.get(lang, ""))
            status = str(entry.get("status", {}).get(lang, "missing" if not text else ""))
            if status not in STATUSES:
                errors.append(f"{lang} 译文状态不认识：{status}（{where}）")
            if not text:
                stats.setdefault("untranslated", {}).setdefault(lang, []).append(key)
                continue
            got = tokens(text, actions)
            if got != (named, inputs):
                errors.append(f"{lang} 译文的占位符和简中不一致：{where} 简中 {named + inputs}，{lang} {got[0] + got[1]}")
    stats["entries"] = len(entries)


def code_files(root: Path) -> list[Path]:
    out = []
    for folder in ("ui", "runtime", "core"):
        out.extend(sorted((root / folder).rglob("*.gd")))
    return out


def strip_comment(line: str) -> str:
    # 去掉行尾注释（引号外的 #）
    quote = False
    for i, ch in enumerate(line):
        if ch == '"' and (i == 0 or line[i - 1] != "\\"):
            quote = not quote
        elif ch == "#" and not quote:
            return line[:i]
    return line


def check_calls(root: Path, entries: dict, errors: list[str], stats: dict) -> None:
    used = 0
    for path in code_files(root):
        rel = path.relative_to(root).as_posix()
        for no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            line = strip_comment(raw)
            for kind, key, concat in CALL_T.findall(line):
                used += 1
                if concat.strip() == "%":
                    # "tv.%s.title" % 变量 这样格式化出来的键：%s、%d 换成一段键名，表里至少对上一条
                    shape = re.compile("^" + "".join(re.escape(p) if i % 2 == 0 else ("[0-9]+" if p.endswith("d") else "[a-z0-9_]+")
                                                     for i, p in enumerate(re.split(r"(%(?:0?\d+)?[sd])", key))) + "$")
                    if not FORMAT_SPEC.search(key) or not any(shape.match(k) for k in entries):
                        errors.append(f"漏键：{rel}:{no} 格式化的键 {key} 表里一条也对不上")
                elif concat:
                    if not any(k.startswith(key) for k in entries):
                        errors.append(f"漏键：{rel}:{no} 拼接的键前缀 {key} 下表里一条也没有")
                elif key not in entries:
                    errors.append(f"漏键：{rel}:{no} 用到 {key}，表里没有")
            for key, concat, zh in CALL_WRAP.findall(line):
                used += 1
                if concat:
                    continue
                code_zh = zh.replace(BACKSLASH + '"', '"').replace(BACKSLASH + "n", chr(10))
                if key in entries and str(entries[key].get("zh", "")) != code_zh:
                    errors.append(f"中文漂移：{rel}:{no} {key} 代码里是“{zh}”，表里是“{entries[key].get('zh')}”")
    stats["calls"] = used


def function_body(lines: list[str], name: str) -> list[tuple[int, str]] | None:
    start = None
    for i, line in enumerate(lines):
        if re.match(rf"^(static\s+)?func\s+{re.escape(name)}\s*\(", line):
            start = i
            break
    if start is None:
        return None
    body = [(start + 1, lines[start])]
    for j in range(start + 1, len(lines)):
        line = lines[j]
        if line.strip() and not line[0].isspace():
            break
        body.append((j + 1, line))
    return body


def check_migrated(root: Path, index: dict, errors: list[str], stats: dict) -> None:
    count = 0
    for scope in index.get("migrated", []):
        path = root / scope["file"]
        if not path.exists():
            errors.append(f"已迁移范围的文件不存在：{scope['file']}")
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        for name in scope.get("functions", []):
            body = function_body(lines, name)
            if body is None:
                errors.append(f"已迁移范围的函数不存在：{scope['file']} {name}")
                continue
            count += 1
            for no, raw in body:
                line = strip_comment(raw)
                # Loc.wrap 的中文参数是迁移中的正当写法，去掉再查
                line = re.sub(r'Loc\.wrap\(\s*"[^"]*"\s*,\s*"(?:[^"\\]|\\.)*"', "Loc.wrap(", line)
                for literal in STRING.findall(line):
                    if CJK.search(literal):
                        errors.append(f"残留硬编码：{scope['file']}:{no}（{name}）“{literal}”")
    stats["migrated_functions"] = count


def inventory(root: Path) -> dict:
    groups = {name: {"files": 0, "strings": 0, "dynamic": 0} for name, _ in INVENTORY_GROUPS}
    groups["其他资料（config/）"] = {"files": 0, "strings": 0, "dynamic": 0}

    def group_of(rel: str) -> str | None:
        if rel in NOT_PLAYER_VISIBLE or rel.startswith("config/localization/"):
            return None
        for name, prefixes in INVENTORY_GROUPS:
            if any(rel == p or (p.endswith("/") and rel.startswith(p)) for p in prefixes):
                return name
        return "其他资料（config/）" if rel.startswith("config/") else None

    for path in code_files(root):
        rel = path.relative_to(root).as_posix()
        group = group_of(rel)
        if group is None:
            continue
        found = 0
        for raw in path.read_text(encoding="utf-8").splitlines():
            line = strip_comment(raw)
            if line.lstrip().startswith("##"):
                continue
            for literal in STRING.findall(line):
                if CJK.search(literal):
                    found += 1
                    if "%" in literal or "{" in literal:
                        groups[group]["dynamic"] += 1
        if found:
            groups[group]["files"] += 1
            groups[group]["strings"] += found

    def walk(value, counter):
        if isinstance(value, str):
            if CJK.search(value):
                counter[0] += 1
                if "%" in value or "{" in value:
                    counter[1] += 1
        elif isinstance(value, list):
            for v in value:
                walk(v, counter)
        elif isinstance(value, dict):
            for v in value.values():
                walk(v, counter)

    for path in sorted(list((root / "config").glob("*.json")) + list((root / "data").rglob("*.json"))):
        rel = path.relative_to(root).as_posix()
        group = group_of(rel)
        if group is None:
            continue
        counter = [0, 0]
        walk(load_json(path), counter)
        groups[group]["files"] += 1
        groups[group]["strings"] += counter[0]
        groups[group]["dynamic"] += counter[1]
    return groups


def run(root: Path, strict: bool = False) -> tuple[list[str], dict]:
    errors: list[str] = []
    stats: dict = {}
    index, entries = load_tables(root, errors)
    if index:
        check_entries(index, entries, action_ids(root), errors, stats)
        check_calls(root, entries, errors, stats)
        check_migrated(root, index, errors, stats)
        if strict:
            for lang, keys in stats.get("untranslated", {}).items():
                errors.extend(f"缺译（{lang}）：{k}" for k in keys)
    return errors, stats


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="中英日文本表检查")
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--inventory", action="store_true", help="输出全游戏玩家可见文本统计")
    parser.add_argument("--strict", action="store_true", help="缺译也算错")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    root = args.root.resolve()
    errors, stats = run(root, args.strict)
    report = {"errors": errors, "entries": stats.get("entries", 0), "calls": stats.get("calls", 0),
              "migrated_functions": stats.get("migrated_functions", 0),
              "untranslated": {k: len(v) for k, v in stats.get("untranslated", {}).items()}}
    if args.inventory:
        report["inventory"] = inventory(root)
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=1))
    else:
        print(f"文本表 {report['entries']} 条，代码取文本 {report['calls']} 处，已迁移函数 {report['migrated_functions']} 个，缺译 {report['untranslated']}")
        if args.inventory:
            for name, row in report["inventory"].items():
                print(f"  {name}：{row['files']} 个文件，含中文字符串 {row['strings']} 条，其中动态拼句 {row['dynamic']} 条")
        for e in errors:
            print("错误：" + e)
        print(f"检查结果：{len(errors)} 个错误")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
