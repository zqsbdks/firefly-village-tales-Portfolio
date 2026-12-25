"""图鉴右页解说（《流萤手记》里主角的随手记）：把 data/codex_text/<类>.json 写进文本表 config/localization/codex.json。

- 原稿一类一个文件：{"<出图编号>": "解说"}，出图编号就是 config/items_v2.json 里 items 的键（如 fish_01_1、insect_v3_001）。
- 文本键 codex.note.<出图编号>（虫子会话的图鉴右页按这个键读，没写的条目不显示）；只写简中、说明和来源，已有的英日译文和状态保留（简中改了，译文状态退回 draft 待重译）。
- 原稿里的编号必须在物品表里、且类别对得上；物品表里该进图鉴却没写的，列出来（不算错，逐批补）。
- --check：只检查文本表是不是最新，不写文件。

2026-11-12 文本会话（主管定口吻：第一人称、两三句、轻松，讲清是什么和特点，不写教科书腔，不剧透主线）。
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "data/codex_text"
TABLE = ROOT / "config/localization/codex.json"
INDEX = ROOT / "config/localization/index.json"
# 和 runtime/codex_book.gd 的 GROUPS 一致，另加鱼、虫。
GROUPS = {
    "fish": ["fish"], "insect": ["insect"], "crop": ["veg", "fruitveg", "grain"], "flower": ["flower"],
    "fruit": ["fruit"], "forage": ["forage"], "mineral": ["ore", "mineral", "gem"], "relic": ["relic"],
    "food": ["food"], "artisan": ["artisan", "processed", "seasoning", "ingot"], "product": ["product"],
}
GROUP_NAMES = {"fish": "鱼", "insect": "虫", "crop": "作物", "flower": "花", "fruit": "水果", "forage": "采集",
               "mineral": "矿石", "relic": "古物", "food": "料理", "artisan": "加工品", "product": "畜产品"}


def build() -> tuple[dict, list[str], dict]:
    items = json.loads((ROOT / "config/items_v2.json").read_text(encoding="utf-8"))["items"]
    old = json.loads(TABLE.read_text(encoding="utf-8"))["entries"] if TABLE.exists() else {}
    errors, missing, entries = [], {}, {}
    for group, classes in GROUPS.items():
        path = SRC / f"{group}.json"
        texts = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        for key, text in texts.items():
            row = items.get(key)
            if row is None:
                errors.append(f"{group}.json：物品表里没有 {key}")
                continue
            if row["cls"] not in classes:
                errors.append(f"{group}.json：{key}（{row['name']}）是 {row['cls']}，不归{GROUP_NAMES[group]}")
                continue
            text = str(text).strip()
            if not text or "{" in text or "}" in text:
                errors.append(f"{group}.json：{key} 解说为空或带花括号")
                continue
            entry = {"zh": text, "context": f"图鉴右页解说：{GROUP_NAMES[group]}·{row['name']}（主角《流萤手记》里的随手记，第一人称）",
                     "source": f"data/codex_text/{group}.json", "placeholders": []}
            prev = old.get(f"codex.note.{key}", {})
            for lang in ("en", "ja"):
                if prev.get(lang):
                    entry[lang] = prev[lang]
            status = dict(prev.get("status", {"en": "missing", "ja": "missing"}))
            if prev and prev.get("zh") != text:
                for lang in ("en", "ja"):
                    if entry.get(lang):
                        status[lang] = "draft"
            entry["status"] = status
            entries[f"codex.note.{key}"] = entry
        want = [k for k, v in items.items() if v["cls"] in classes]
        missing[group] = [k for k in want if k not in texts]
    return {"format": 1, "domain": "codex", "entries": entries}, errors, missing


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="图鉴解说写进文本表")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    table, errors, missing = build()
    for e in errors:
        print("错误：", e)
    for group in GROUPS:
        total = len([1 for _ in missing[group]])
        print(f"{GROUP_NAMES[group]}：还没写 {total} 条" if total else f"{GROUP_NAMES[group]}：写齐了")
    text = json.dumps(table, ensure_ascii=False, indent=1) + "\n"
    current = TABLE.read_text(encoding="utf-8") if TABLE.exists() else ""
    if args.check:
        print("文本表最新" if current == text else "文本表要重新生成")
        return 1 if errors or current != text else 0
    if errors:
        return 1
    TABLE.write_text(text, encoding="utf-8", newline="\n")
    raw = INDEX.read_text(encoding="utf-8")
    if "codex.json" not in json.loads(raw)["tables"]:
        # 按原文在 battle.json 那一项后面插一行，不重排整份索引。
        assert raw.count('  "battle.json"\n') == 1, "索引表里找不到 battle.json 那一行，手工登记 codex.json"
        INDEX.write_text(raw.replace('  "battle.json"\n', '  "battle.json",\n  "codex.json"\n'), encoding="utf-8", newline="\n")
    print(f"写了 {len(table['entries'])} 条解说")
    return 0


if __name__ == "__main__":
    sys.exit(main())
