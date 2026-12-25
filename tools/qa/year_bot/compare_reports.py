"""对照两轮整年自动试玩的问题清单（汇总.json），按标题配对，列出“还在 / 消失 / 新出现”。

用法：
    python tools/qa/year_bot/compare_reports.py reports/year_bot_20261109 reports/year_bot_20261110 [--out 对照.json]

只做机械配对；每条算游戏真问题、自动玩家没去做还是已经修好，要人看过原因再写进报告。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


def load(folder: str) -> list[dict]:
    return json.loads((Path(folder) / "汇总.json").read_text(encoding="utf-8")).get("issues", [])


def key(issue: dict) -> str:
    """标题里的数字（天数、件数）每轮都会变，去掉后再配对。"""
    # 一年版写“一年里”，连玩多年写“N 年里”，当成同一条
    return issue.get("kind", "") + "|" + re.sub(r"\d+", "#", re.sub(r"(一|\d+ )年里", "#年里", issue.get("title", "")))


def brief(issue: dict | None) -> str:
    if not issue:
        return ""
    parts = []
    for route, r in sorted(issue.get("routes", {}).items()):
        parts.append(f"{route} 第{r.get('day')}天起 {r.get('count')}次")
    return "；".join(parts)


def main() -> int:
    ap = argparse.ArgumentParser(description="对照两轮整年自动试玩问题清单")
    ap.add_argument("old")
    ap.add_argument("new")
    ap.add_argument("--out")
    a = ap.parse_args()
    old = {key(i): i for i in load(a.old)}
    new = {key(i): i for i in load(a.new)}
    rows = []
    for k, i in old.items():
        rows.append({"状态": "还在" if k in new else "消失", "类别": i.get("kind"), "首轮": i.get("title"),
                     "本轮": new.get(k, {}).get("title", ""), "首轮路线": brief(i), "本轮路线": brief(new.get(k))})
    for k, i in new.items():
        if k not in old:
            rows.append({"状态": "新出现", "类别": i.get("kind"), "首轮": "", "本轮": i.get("title"),
                         "首轮路线": "", "本轮路线": brief(i)})
    text = json.dumps(rows, ensure_ascii=False, indent=1)
    if a.out:
        Path(a.out).write_text(text, encoding="utf-8")
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
