"""文案覆盖层（2026-11-19，主管批准）：原件生成的表在写出前逐句替换成润色后的说法，原件不改。

覆盖文件格式：{"version": 1, "edits": [{"path": [...], "before": 原句, "after": 新句}]}
path 里的 {"id": X} 表示在列表里找 id 为 X 的那一项；其余是字典键或列表下标。
before 和当前生成结果对不上时直接报错（原件变了，要人工复核），不会悄悄套错地方。
"""
from __future__ import annotations

import json
from pathlib import Path


def _step(node, part):
    if isinstance(part, dict):
        hit = [x for x in node if isinstance(x, dict) and x.get("id") == part["id"]]
        if len(hit) != 1:
            raise KeyError(part)
        return hit[0]
    return node[part]


def resolve(data, path):
    """返回 (父节点, 最后一段)，path 失效时抛 KeyError/IndexError。"""
    node = data
    for part in path[:-1]:
        node = _step(node, part)
    return node, path[-1]


def apply(data, overlay: Path):
    if not overlay.exists():
        return data
    doc = json.loads(overlay.read_text(encoding="utf-8"))
    if doc.get("version") != 1:
        raise SystemExit(f"{overlay.name} 版本不对")
    for edit in doc["edits"]:
        try:
            owner, last = resolve(data, edit["path"])
            before = owner[last]
        except (KeyError, IndexError, TypeError):
            raise SystemExit(f"{overlay.name} 路径失效：{edit['path']}")
        if before != edit["before"] or not str(edit.get("after", "")).strip():
            raise SystemExit(f"{overlay.name} 原句已变或新句为空，请人工复核：{edit['path']}")
        owner[last] = edit["after"]
    return data
