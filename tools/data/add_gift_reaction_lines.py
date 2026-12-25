"""把送礼反应补词并进润色稿（2026-11-11，文本会话）。

读 tools/data/gift_reaction_lines.py 的 LINES，写进 data/dialogue_polish/daily_dialogues.json：
每人每档 2 句，编号 <村民>.dialogue.GR<两位序号>（01～10，按 love、like、neutral、dislike、hate 顺序，每档两句），
类别 gift、条件 gift_tier、status “开发定·暂定”。可重复运行：先去掉原来的 GR 条目再按当前内容加回，编号不变。
之后要再跑 tools/data/build_npc_dialogues.py 生成 config/npc_dialogues.json。

用法：python -X utf8 tools/data/add_gift_reaction_lines.py [--check]
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import gift_reaction_lines  # noqa: E402

POLISHED = ROOT / "data/dialogue_polish/daily_dialogues.json"
ROSTER = ROOT / "config/npc_roster.json"
TIERS = ["love", "like", "neutral", "dislike", "hate"]
SOURCE = "development_20261111_gift"
STATUS = "开发定·暂定"


def build() -> str:
    doc = json.loads(POLISHED.read_text(encoding="utf-8"))
    names = {p["name"]: p["id"] for p in json.loads(ROSTER.read_text(encoding="utf-8"))["people"]}
    assert set(gift_reaction_lines.LINES) == set(names), "送礼反应补词必须覆盖全部 56 人"
    for name, tiers in gift_reaction_lines.LINES.items():
        npc = names[name]
        rows = [r for r in doc["npcs"][npc] if r.get("source") != SOURCE]
        assert list(tiers) == TIERS, name
        n = 0
        for tier in TIERS:
            assert len(tiers[tier]) == 2, (name, tier)
            for text in tiers[tier]:
                n += 1
                assert text.strip() and ("{" not in text or (tier in ("love", "like") and text.count("{item}") == 1 and text.count("{") == 1)), (name, text)
                rows.append({"id": "%s.dialogue.GR%02d" % (npc, n), "kind": "special", "category": "gift", "slots": [], "text": [text],
                             "conditions": {"gift_tier": tier}, "source": SOURCE, "status": STATUS})
        assert len({r["id"] for r in rows}) == len(rows), name
        doc["npcs"][npc] = rows
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def main() -> int:
    text = build()
    if "--check" in sys.argv:
        same = POLISHED.read_text(encoding="utf-8") == text
        print("送礼反应补词已并入润色稿" if same else "润色稿里的送礼反应补词不是最新的，重新运行 tools/data/add_gift_reaction_lines.py")
        return 0 if same else 1
    POLISHED.write_text(text, encoding="utf-8", newline="\n")
    print("已并入", POLISHED.relative_to(ROOT).as_posix())
    return 0


if __name__ == "__main__":
    sys.exit(main())
