"""验收节日台词和信件整表，允许改写文案，核对编号、时机和节目结构。"""

import argparse
from collections import Counter
import json
from pathlib import Path
import re

from build_festival_dialogues import build

TOKEN = re.compile(r"\{[^{}]+\}")


def unique_fields(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"JSON 键重复：{key}")
        result[key] = value
    return result


def compare(expected, received, path, errors, totals, text=False):
    label = "/".join(map(str, path)) or "根节点"
    if isinstance(expected, dict):
        if not isinstance(received, dict):
            errors.append(f"{label} 必须是对象")
            return
        for key in sorted(expected.keys() - received.keys()):
            errors.append(f"{label} 缺少 {key}")
        for key in sorted(received.keys() - expected.keys()):
            errors.append(f"{label} 多出 {key}")
        for key in expected.keys() & received.keys():
            compare(expected[key], received[key], (*path, key), errors, totals, text or text_field(path, key))
    elif isinstance(expected, list):
        if not isinstance(received, list) or len(expected) != len(received):
            errors.append(f"{label} 必须保留 {len(expected)} 项及其顺序")
            return
        for i, (before, after) in enumerate(zip(expected, received)):
            compare(before, after, (*path, i), errors, totals, text)
    elif text and isinstance(expected, str) and expected:
        totals[path[0]] += 1
        if not isinstance(received, str) or not received.strip():
            errors.append(f"{label} 文字为空或格式有误")
        elif Counter(TOKEN.findall(expected)) != Counter(TOKEN.findall(received)):
            errors.append(f"{label} 占位符须保留 {TOKEN.findall(expected)}")
    elif type(received) is not type(expected) or received != expected:
        errors.append(f"{label} 的固定值应为 {expected!r}")


def text_field(path, key):
    if not path:
        return key == "content_notice"
    group = path[0]
    if group == "extra_host_lines":
        return len(path) == 2 and key == "lines"
    if group == "dev_lines":
        return len(path) == 2 and key != "host"
    if group == "other_mail":
        return len(path) == 2 and key in {"subject", "body", "signoff"}
    if group != "festivals":
        return False
    if len(path) == 1:
        return False
    if len(path) == 2:
        return key == "host_lines"
    if path[2] == "npc":
        return len(path) >= 4 and key != "phase" and key not in {"dating", "married"}
    if path[2] == "mail":
        return key in {"subject", "body", "change_subject", "change_notice"}
    return path[2] == "programs" and key in {"intro", "close", "response", "mail_appendix", "steps", "choice_prompt"}


def report(path):
    try:
        draft = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_fields)
    except (ValueError, OSError) as exc:
        print(f"无法读稿：{path}，{exc}")
        return 1
    errors = []
    totals = Counter()
    compare(build(), draft, (), errors, totals)
    print(f"节日稿件：{path}")
    labels = {"festivals": "九场节日", "dev_lines": "主持补充词", "extra_host_lines": "春山巡游主持词", "other_mail": "补充信件"}
    for group, label in labels.items():
        print(f"{label}核对文字 {totals[group]} 条")
    for error in sorted(errors):
        print(f"- {error}")
    print(f"验稿{'通过' if not errors else '未通过'}，共 {len(errors)} 项问题。")
    return int(bool(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="检查节日台词与信件整表。")
    parser.add_argument("--input", type=Path, required=True, help="节日台词稿 JSON 路径")
    raise SystemExit(report(parser.parse_args().input))
