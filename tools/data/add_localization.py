"""往文本表加条目（2026-11-11，界面重设计用）。

用法：python -X utf8 tools/data/add_localization.py <条目.json>
条目文件：{"域": {"键": {"zh": "简中", "en": "英文初稿", "ja": "日文初稿", "context": "用在哪", "source": "文件:函数", "placeholders": ["名字"]}}}
域是 config/localization/ 下的文件名（ui、guide……）。键已存在就更新 zh、en、ja、context、source、placeholders，译文状态记 draft。
加完跑 python tools/data/check_localization.py 检查。
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    added = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    for domain, rows in added.items():
        path = ROOT / "config" / "localization" / f"{domain}.json"
        raw = path.read_text(encoding="utf-8")
        table = json.loads(raw)
        for key, row in rows.items():
            entry = table["entries"].get(key, {})
            entry.update({"zh": row["zh"], "en": row.get("en", ""), "ja": row.get("ja", ""), "context": row["context"], "source": row["source"],
                          "placeholders": row.get("placeholders", []), "status": {"en": "draft", "ja": "draft"}})
            table["entries"][key] = entry
        text = json.dumps(table, ensure_ascii=False, indent=1) + ("\n" if raw.endswith("\n") else "")
        path.write_bytes(text.replace("\n", "\r\n").encode("utf-8") if "\r\n" in raw else text.encode("utf-8"))
        print(domain, "加了", len(rows), "条")


if __name__ == "__main__":
    main()
