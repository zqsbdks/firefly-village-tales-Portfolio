"""从 NPC 身份锁定资料生成运行时名册 config/npc_roster.json（内容接入阶段②）。

来源：docs/design_source/festival_mail_v1_4/data/npc_identity_lock.json（V4.1 / V3.3 稳定身份）。
名册只搬运身份、家庭、关系、事件与心愿 ID，不改写任何人物文字；`--check` 只读复核现有名册是否与来源一致。
退役的旧暂定角色写在 retired 里：只记录世界中由哪位原 NPC 承担同一职责，不迁移好感进度（见 docs/systems/内容接入对照表.md）。
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs/design_source/festival_mail_v1_4/data/npc_identity_lock.json"
OUTPUT = ROOT / "config/npc_roster.json"
ADULT_STAGES = ["年轻成年人", "成熟成年人", "老年人"]
RETIRED = {
    "mayor": {"name": "白村长", "role_successor": "npc.fujino_sohei"},
    "priest": {"name": "老神官", "role_successor": "npc.kuze_moriichi"},
    "maiden": {"name": "巫女", "role_successor": "npc.kuze_kozumi"},
}
# 职业按村民新稿对齐（提交 4d511ae26）：锁定资料里还是旧职业，这里盖掉。
ROLE_OVERRIDES = {"npc.sakaki_reiji": "斗虫用品店店主，打理虫具零售与维护的青年"}
# 可婚村民之间的好感（2026-11-22 换新）：来源锁定资料里的是旧关系网，人设 V4.2 定稿后村民文本整套重写，
# 好感剧情、台词、信件按 reports/villager_rewrite_20261121/总纲/关系网.md 写，名册跟着用这 5 组。
ROMANCE_EDGES = [
    {"a": "npc.asakura_nao", "b": "npc.kuze_kozumi", "direction": "one_way"},           # 淡淡好感，直央→小澄
    {"a": "npc.asakura_chinatsu", "b": "npc.matsubara_haruto", "direction": "mutual_ambiguous"},  # 欢喜冤家
    {"a": "npc.matsubara_rio", "b": "npc.mizusawa_toru", "direction": "mutual_ambiguous"},  # 暗生好感，未挑明
    {"a": "npc.kashiwagi_saho", "b": "npc.nanjo_ritsu", "direction": "one_way"},          # 单恋，纱穗→律
    {"a": "npc.katagiri_gaku", "b": "npc.kurokawa_suzune", "direction": "one_way"},       # 暗恋同门，岳→铃音
]


def build() -> dict:
    raw = SOURCE.read_bytes()
    lock = json.loads(raw.decode("utf-8"))
    people = []
    for person in lock["people"]:
        people.append({
            "id": person["id"], "name": person["name"], "household_id": person["household_id"],
            "role": ROLE_OVERRIDES.get(person["id"], person["role"]), "life_stage": person["life_stage"],
            "marriage_candidate": bool(person["marriage_candidate"]),
            "adult": person["life_stage"] in ADULT_STAGES,
        })
    return {
        "version": 1,
        "source": {"file": SOURCE.relative_to(ROOT).as_posix(), "sha256": hashlib.sha256(raw).hexdigest(), "source_version": lock["source_version"]},
        "people": people,
        "households": [{"id": h["id"], "name": h["name"]} for h in lock["households"]],
        "romance_edges": [dict(e) for e in ROMANCE_EDGES],
        "event_ids": list(lock["even_heart_event_ids"]),
        "wish_ids": list(lock["wish_ids"]),
        "retired": RETIRED,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="只读复核，不写文件")
    args = parser.parse_args()
    text = json.dumps(build(), ensure_ascii=False, indent=1) + "\n"
    if args.check:
        current = OUTPUT.read_text(encoding="utf-8") if OUTPUT.exists() else ""
        if current != text:
            print("npc_roster.json 与来源不一致，请重新生成", file=sys.stderr)
            return 1
        print("npc_roster.json 与来源一致")
        return 0
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"已写入 {OUTPUT.relative_to(ROOT).as_posix()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
