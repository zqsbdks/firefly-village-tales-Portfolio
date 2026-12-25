"""生成正式日常对白表 config/npc_dialogues.json。

2026-11-09 起默认使用 data/dialogue_polish/daily_dialogues.json（开发定，用户授权）。
旧 V4.1 原件和 docs/gameplay/日常对白补充/ 只用于来源对照与门槛校验，不与新版混池。
build_original 保留原构建流程以核对稳定 ID、禁用标记及剧情/关系硬条件。--check 只读复核。
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs/design_source/npc_v4_1/all_npc_daily_dialogues_v4_1.json"
OUTPUT = ROOT / "config/npc_dialogues.json"
SUPPLEMENT = ROOT / "docs/gameplay/日常对白补充"
ROSTER = ROOT / "config/npc_roster.json"
POLISHED = ROOT / "data/dialogue_polish/daily_dialogues.json"
LIFE_TEXT = ROOT / "config/localization/npc_life.json"
REWRITE = "villager_rewrite_20261122"
# 补充台词的标签 → (类别, 条件)
TAGS = {
    "雷雨": ("weather", {"game_weather": ["storm"]}), "冰雹": ("weather", {"game_weather": ["hail"]}),
    "大风": ("weather", {"game_weather": ["wind"]}), "雾": ("weather", {"game_weather": ["fog"]}),
    "春": ("season", {"season": ["spring"]}), "夏": ("season", {"season": ["summer"]}),
    "秋": ("season", {"season": ["autumn"]}), "冬": ("season", {"season": ["winter"]}),
    "工作时": ("base", {"required_context_tags": ["at_work"]}), "在家": ("base", {"required_context_tags": ["at_home"]}),
}
ORIGINAL_TAGS = set(TAGS)  # 2026-11-07 每人 19 句用的标签；下面是村民生活改造（2026-11-12）新加的，句数不限、可以没有
TAGS.update({
    "晚上": ("base", {"required_context_tags": ["evening_out"]}), "餐馆晚上": ("base", {"required_context_tags": ["restaurant_evening"]}),
    "周五小聚": ("base", {"required_context_tags": ["friday_party"]}), "晚上看店": ("base", {"required_context_tags": ["evening_shop"]}),
    "爱好": ("base", {"required_context_tags": ["hobby"]}), "在家做事": ("base", {"required_context_tags": ["home_activity"]}),
    "温泉": ("base", {"required_context_tags": ["onsen"]}), "摆摊": ("base", {"required_context_tags": ["stall_keeper"]}),
})


def supplement() -> tuple:
    """补充台词：{npc_id: [条目]}，以及所有文件内容的哈希（复核用）。"""
    roster = json.loads(ROSTER.read_text(encoding="utf-8"))
    by_name = {p["name"]: p["id"] for p in roster["people"]}
    out, digest = {}, hashlib.sha256()
    for path in sorted(SUPPLEMENT.glob("*.md")):
        if path.name == "README.md":
            continue
        raw = path.read_bytes()
        digest.update(path.name.encode("utf-8") + raw)
        npc = by_name[path.stem]
        rows = []
        for line in raw.decode("utf-8").splitlines():
            if not line.startswith("- ") or "：" not in line:
                continue
            tag, text = line[2:].split("：", 1)
            if tag not in TAGS:
                raise SystemExit(f"{path.name} 有不认得的标签：{tag}")
            category, conditions = TAGS[tag]
            rows.append({"id": "%s.dialogue.S%03d" % (npc, len(rows) + 1), "kind": "ambient", "category": category, "slots": [1, 2],
                         "text": [text.strip()], "conditions": json.loads(json.dumps(conditions)), "source": "supplement"})
        base = sum(1 for line in raw.decode("utf-8").splitlines()
                   if line.startswith("- ") and "：" in line and line[2:].split("：", 1)[0] in ORIGINAL_TAGS)
        if base != 19:
            raise SystemExit(f"{path.name} 原来那几类应该是 19 句，读到 {base} 句")
        out[npc] = rows
    if len(out) != 56:
        raise SystemExit(f"补充台词应该是 56 人，读到 {len(out)} 人")
    return out, digest.hexdigest()


def build_original() -> dict:
    raw = SOURCE.read_bytes()
    doc = json.loads(raw.decode("utf-8"))
    npcs = {}
    for pack in doc["characters"]:
        rows = []
        for e in pack["entries"]:
            row = {"id": e["id"], "kind": e["kind"], "category": e["category"], "slots": list(e["slots"]), "text": list(e["text"]),
                   "conditions": e.get("conditions") or {}}
            if e.get("priority_mode"): row["priority"] = e["priority_mode"]
            if e.get("runtime_enabled") is False: row["enabled"] = False
            rows.append(row)
        # 初识（用户 2026-11-08：好像所有村民一开始都有一句莫名其妙的台词）：原件 introduction 两句，第一句是口吻样句
        # （要配上场景才说得通），另一句是“我叫某某……”。有“我叫”那句的人，首次见面只说它，口吻样句改成日常第 1 段的普通句，
        # 以后闲聊时出现；原文一个字不改，挪动的条目带 "from": "introduction"。黑川铃音的两句本来就是自我介绍，不动。
        intro = [r for r in rows if r["kind"] == "first_meeting"]
        if any(r["text"] and r["text"][0].startswith("我叫") for r in intro):
            for r in intro:
                if not r["text"][0].startswith("我叫"):
                    r.update({"kind": "ambient", "category": "base", "slots": [1], "from": "introduction"})
        npcs[pack["npc_id"]] = rows
    extra, extra_hash = supplement()
    for npc, rows in extra.items():
        npcs[npc] = npcs[npc] + rows
    return {"version": 1, "source": {"file": SOURCE.relative_to(ROOT).as_posix(), "sha256": hashlib.sha256(raw).hexdigest(),
                                     "supplement": SUPPLEMENT.relative_to(ROOT).as_posix(), "supplement_sha256": extra_hash}, "npcs": npcs}


def build() -> dict:
    """开发定新版是唯一活动文本；原始构建函数只供来源对比，不与新版混池。"""
    raw = POLISHED.read_bytes()
    doc = json.loads(raw.decode("utf-8"))
    life_text = json.loads(LIFE_TEXT.read_text(encoding="utf-8"))["entries"]
    roster_ids = {p["id"] for p in json.loads(ROSTER.read_text(encoding="utf-8"))["people"]}
    assert set(doc["npcs"]) == roster_ids, "新版对白必须覆盖全部56人"
    original_rows = {r["id"]: r for rows in build_original()["npcs"].values() for r in rows}
    protected_conditions = {"heart_min", "relationship_status", "spouse_must_match_npc", "spouse_npc_id", "required_events", "forbidden_events", "story_flags_required"}
    ids = set()
    for npc, rows in doc["npcs"].items():
        for row in rows:
            assert row["id"].startswith(npc + ".") and row["id"] not in ids, row["id"]
            ids.add(row["id"])
            if "text_key" in row:
                key = row["text_key"]
                assert key in life_text and "text" not in row, "场合对白须从文本表取原文：" + row["id"]
                # 保留生成表原有的简中 text 字段，供对白审计与导出工具读取。
                row["text"] = [life_text[key]["zh"]]
            assert isinstance(row["text"], list) and row["text"] and all(isinstance(t, str) and t.strip() for t in row["text"]), row["id"]
            assert isinstance(row["conditions"], dict) and all(slot in (1, 2, 3) for slot in row["slots"]), row["id"]
            # 2026-11-22 村民新稿从零重写（用户 2026-11-21 定旧稿作废），编号与 V4.1 原件只是碰巧相同，不做逐条沿用比对。
            old = {} if row.get("source") == REWRITE else original_rows.get(row["id"], {})
            assert old.get("enabled", True) or row.get("enabled", True) is False, "不能重新启用原禁用句：" + row["id"]
            for key, value in old.get("conditions", {}).items():
                if key in protected_conditions:
                    assert row["conditions"].get(key) == value, "不能改变既有剧情和关系门槛：" + row["id"] + "/" + key
    return {"version": 2, "status": "开发定（用户 2026-11-09 授权）",
            "source": {"file": POLISHED.relative_to(ROOT).as_posix(), "sha256": hashlib.sha256(raw).hexdigest(),
                       "original": SOURCE.relative_to(ROOT).as_posix(), "original_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest()},
            "npcs": doc["npcs"]}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="只读复核，不写文件")
    args = parser.parse_args()
    text = json.dumps(build(), ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.check:
        current = OUTPUT.read_text(encoding="utf-8") if OUTPUT.exists() else ""
        print("npc_dialogues.json 与来源一致" if current == text else "npc_dialogues.json 与来源不一致，请重新生成")
        return 0 if current == text else 1
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"已写入 {OUTPUT.relative_to(ROOT).as_posix()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
