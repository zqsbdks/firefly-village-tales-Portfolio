"""List missing English localization entries by table as JSON."""

import json

from check_localization import ROOT, load_tables


def main() -> None:
    errors: list[str] = []
    _, entries = load_tables(ROOT, errors)
    if errors:
        raise SystemExit("\n".join(errors))

    tables: dict[str, dict] = {}
    total = 0
    for key, entry in entries.items():
        english = entry.get("en") or ""
        status = entry.get("status", {}).get("en")
        if entry.get("zh") and (not english.strip() or status == "missing"):
            table = tables.setdefault(entry["_table"], {"count": 0, "entries": {}})
            table["entries"][key] = {
                "zh": entry["zh"],
                "context": entry["context"],
                "source": entry["source"],
            }
            table["count"] += 1
            total += 1

    print(json.dumps({"total": total, "tables": tables}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
