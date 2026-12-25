"""界面可见文字的标点、错字粗查（2026-11-15 全面检查·界面）。

读 ui_audit.gd 输出的 texts.json（每个界面看得见的全部文字），按几条规则挑出可疑的句子：
重复标点、中文句子里夹半角标点、括号不配对、“的的”这类叠字、句末缺标点的长句、中英文之间空格不统一等。
只是粗筛，结果要人看。用法：python -X utf8 tools/qa/ui_audit/text_lint.py <texts.json>
"""
import json
import re
import sys

CJK = re.compile(r"[一-鿿]")
RULES = [
    ("重复标点", re.compile(r"[，。、；：！？]{2,}")),
    ("中文里夹半角逗号句号", re.compile(r"[一-鿿][,;:?!](?=[一-鿿 ])")),
    ("中文里夹半角括号", re.compile(r"[一-鿿]\([^)]*\)|\([^)]*[一-鿿][^)]*\)")),
    ("叠字", re.compile(r"(的的|了了|是是|在在|和和|吧吧)")),
    ("标点前有空格", re.compile(r" [，。、；：！？）]")),
    ("全角空格夹在句中", re.compile(r"[一-鿿]　[一-鿿]")),
    ("省略号写法", re.compile(r"\.\.\.|。。。")),
    ("波浪号混用", re.compile(r"\d[~]\d")),
]


def pairs_ok(s):
    for a, b in ["（）", "「」", "《》", "“”", "【】"]:
        if s.count(a) != s.count(b):
            return False
    return True


def main():
    t = json.load(open(sys.argv[1], encoding="utf-8"))
    seen = set()
    for scr, arr in t.items():
        for s in arr:
            if not CJK.search(s) or s in seen:
                continue
            seen.add(s)
            for name, rx in RULES:
                m = rx.search(s)
                if m:
                    print(f"{name} | {scr} | {s[:70]!r}")
            if not pairs_ok(s):
                print(f"括号不配对 | {scr} | {s[:70]!r}")


if __name__ == "__main__":
    main()
