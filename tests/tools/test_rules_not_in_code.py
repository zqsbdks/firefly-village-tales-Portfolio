# -*- coding: utf-8 -*-
"""规则别写回代码（2026-11-15 规则表统一，主管定）：runtime/、core/、ui/ 的代码里直接写物品编号（物品表的键、运行编号、
中文物品名）或掉落数量就报错，提示改到表里（config/，见表目录 config/rules_index.json）。

现有代码里还没搬走的，按文件记在白名单 tests/tools/rules_in_code_allowlist.json：每个文件最多几处、为什么。
只许变少不许变多——新写的超过白名单就报错；搬走一些后跑
    python -X utf8 tests/tools/test_rules_not_in_code.py --write
把白名单的数调低（理由照留，新出现的文件要手填理由）。
另有一张“也是别的意思的词”（words）：工具种类、捉法这类和物品编号同名的词不算。
注释里的不算。
"""
import json
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ALLOW = ROOT / "tests/tools/rules_in_code_allowlist.json"
SCAN_DIRS = ("runtime", "core", "ui")
STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
# 掉落数量：一行里有物品编号，又写了数量字段或 [编号, 数, 数] 这种行。
DROP = re.compile(r'"(quantity|count|qty|min|max)"\s*:\s*\d|\[\s*"[^"\n]+"\s*,\s*\d+\s*,\s*\d+\s*[,\]]')


def item_words():
    doc = json.loads((ROOT / "config/items_v2.json").read_text(encoding="utf-8"))
    words = set()
    for key, e in doc["items"].items():
        words.update([key, e["rid"], e["name"]])
    for key, e in doc.get("legacy", {}).get("kept", {}).items():
        words.update([key, e.get("name", "")])
    words.discard("")
    return words


def strip_comment(line):
    """去掉 # 注释（字符串里的 # 不算）。"""
    out, quote = [], None
    for i, ch in enumerate(line):
        if quote:
            out.append(ch)
            if ch == "\\":
                continue
            if ch == quote and (i == 0 or line[i - 1] != "\\"):
                quote = None
        elif ch in "\"'":
            quote = ch
            out.append(ch)
        elif ch == "#":
            break
        else:
            out.append(ch)
    return "".join(out)


def scan(words, skip):
    """返回 {文件: {"item": 处数, "drop": 处数, "examples": [...]}}。"""
    found = {}
    for sub in SCAN_DIRS:
        for f in sorted((ROOT / sub).rglob("*.gd")):
            rel = f.relative_to(ROOT).as_posix()
            for ln, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
                code = strip_comment(raw)
                if '"' not in code:
                    continue
                hits = [m.group(1) for m in STRING.finditer(code) if m.group(1) in words and m.group(1) not in skip]
                if not hits:
                    continue
                rec = found.setdefault(rel, {"item": 0, "drop": 0, "examples": []})
                rec["item"] += len(hits)
                if DROP.search(code):
                    rec["drop"] += 1
                if len(rec["examples"]) < 3:
                    rec["examples"].append("%d: %s" % (ln, "、".join(dict.fromkeys(hits))))
    return found


def load_allow():
    return json.loads(ALLOW.read_text(encoding="utf-8"))


class RulesNotInCode(unittest.TestCase):
    def test_no_new_item_ids_or_drops_in_code(self):
        allow = load_allow()
        found = scan(item_words(), set(allow["words"]))
        problems = []
        for rel, rec in found.items():
            a = allow["files"].get(rel)
            if a is None:
                problems.append("%s：代码里直接写了 %d 处物品编号（%s），改到 config/ 的规则表里；确实搬不了的写进 %s 并写理由"
                                % (rel, rec["item"], "；".join(rec["examples"]), ALLOW.relative_to(ROOT).as_posix()))
                continue
            for k in ("item", "drop"):
                if rec[k] > int(a.get(k, 0)):
                    problems.append("%s：直接写的%s从 %d 处多到 %d 处（%s）。新加的规则写进 config/ 的表，代码按表读"
                                    % (rel, "物品编号" if k == "item" else "掉落数量", int(a.get(k, 0)), rec[k], "；".join(rec["examples"])))
        self.assertEqual(problems, [], "\n".join(problems))

    def test_allowlist_has_reasons(self):
        allow = load_allow()
        for word, why in allow["words"].items():
            self.assertTrue(why.strip(), word)
        for rel, a in allow["files"].items():
            self.assertTrue(str(a.get("why", "")).strip(), "%s 没写理由" % rel)
            self.assertTrue((ROOT / rel).is_file(), "%s 不在了，从白名单删掉" % rel)


def write():
    """按现在的代码重写白名单的处数（理由照留；新文件理由留空，要手填）。"""
    allow = load_allow() if ALLOW.is_file() else {"note": "", "words": {}, "files": {}}
    found = scan(item_words(), set(allow["words"]))
    files = {}
    for rel in sorted(found):
        old = allow["files"].get(rel, {})
        files[rel] = {"item": found[rel]["item"], "drop": found[rel]["drop"], "why": old.get("why", "")}
    allow["files"] = files
    ALLOW.write_text(json.dumps(allow, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("白名单 %d 个文件，共 %d 处物品编号、%d 处掉落数量" % (len(files), sum(f["item"] for f in files.values()), sum(f["drop"] for f in files.values())))


if __name__ == "__main__":
    if "--write" in sys.argv:
        write()
    else:
        unittest.main()
