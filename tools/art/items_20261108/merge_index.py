"""合并第一步正式分片；--patch 按 file 合入局部重做结果，不删除其他登记。"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def merge(root: Path, patches=()):
    out = root / "assets/items/index.json"
    if patches:
        document = json.loads(out.read_text(encoding="utf-8"))
        by_file = {row["file"]: row for row in document["files"]}
        for path in patches:
            for row in json.loads(Path(path).read_text(encoding="utf-8")):
                by_file[row["file"]] = row
        rows = list(by_file.values())
    else:
        parts = sorted((root / ".test_runs/items_index").glob("part_*.json"))
        if not parts:
            raise ValueError("没有全量分片，拒绝清空正式索引；局部重做请使用 --patch。")
        rows = []
        for path in parts:
            rows.extend(json.loads(path.read_text(encoding="utf-8")))
        document = {"date": "2026-11-09", "source": "art_work/items_20261108/raw/（sheets.json 每张原图画了什么）",
                    "tool": "tools/art/items_20261108/process_items.gd"}
    rows.sort(key=lambda row: row["file"])
    if len({row["file"] for row in rows}) != len(rows):
        raise ValueError("分片含重复 file，拒绝覆盖正式索引。")
    document["files"] = rows
    temporary = out.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(document, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    temporary.replace(out)
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--patch", type=Path, action="append", default=[], help="局部候选分片，可重复；按 file 更新正式索引")
    args = parser.parse_args()
    rows = merge(ROOT, args.patch)
    kinds = {}
    for row in rows:
        kinds[row["kind"]] = kinds.get(row["kind"], 0) + 1
    print("合计 %d 个文件" % len(rows), kinds)


if __name__ == "__main__":
    main()
