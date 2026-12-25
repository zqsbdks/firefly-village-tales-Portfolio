"""把 21 份日程新稿合成 data/villager_text/schedules.json，星期从稿件的 0=周日 换成游戏的 0=周一，再做接入修正。用法：在仓库根目录 python -X utf8 tools/data/merge_villager_schedules.py，之后跑 build_villagers.py。"""
import json
from pathlib import Path

ROOT = Path.cwd()
SRC = ROOT / "reports/villager_rewrite_20261121/正文/日程"
OUT = ROOT / "data/villager_text/schedules.json"


def day(d):
    return (int(d) + 6) % 7


people = {}
for f in sorted(SRC.glob("[0-9][0-9]_*.json")):
    for pid, p in json.loads(f.read_text(encoding="utf-8"))["people"].items():
        p = json.loads(json.dumps(p))
        p["rest"] = sorted(day(d) for d in p["rest"])
        for r in p["rules"]:
            cond = r.get("if", {})
            if "weekdays" in cond:
                cond["weekdays"] = sorted(day(d) for d in cond["weekdays"])
        people[pid] = p
parties = json.loads((SRC / "聚会表.json").read_text(encoding="utf-8"))["parties"]
for party in parties:
    cond = party.get("if", {})
    if "weekdays" in cond:
        cond["weekdays"] = sorted(day(d) for d in cond["weekdays"])
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(json.dumps({"version": 1, "status": "村民新稿（2026-11-22 接入）",
                           "source": "reports/villager_rewrite_20261121/正文/日程/",
                           "note": "稿件星期按 0=周日 写（收尾说明可证，如“周日休业”写 [0]），这里已换成游戏的 0=周一。",
                           "people": people, "parties": parties}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
print(len(people), len(parties))


# ---------------------------------------------------------------- 接入时的修正（2026-11-22，接入会话）
import subprocess
doc = json.loads(OUT.read_text(encoding="utf-8"))
P = doc["people"]
fixes = []


def rule(pid, rid):
    return next(r for r in P[pid]["rules"] if r["id"] == rid)


# 1. 营业时间里店主要在柜台：铁匠铺两人错开午饭，片桐岳中午先顶柜台；
g = "npc.katagiri_gaku"
rule(g, "work_am_forge")["to"] = 700
P[g]["rules"].append({"id": "work_noon_counter", "place": "room_smithy/柜台后", "act": "替铃音看柜台", "p": 106, "from": 700, "to": 800, "if": {"work": True}})
rule(g, "work_lunch").update({"from": 810, "to": 860})
rule(g, "work_pm_counter")["from"] = 870
fixes.append("铁匠铺：铃音、片桐岳原来同时 12:05～12:55 上楼吃午饭，柜台没人；改成片桐岳 11:40～13:20 看柜台、13:30 再吃午饭、14:30 回柜台")
# 花井餐馆下午佳乃歇脚、结衣做甜点，柜台没人：结衣先看柜台到 17:20 再去灶台；
y = "npc.hanai_yui"
P[y]["rules"].append({"id": "work_afternoon_counter", "place": "room_restaurant/柜台后", "act": "看柜台，顺手摆甜点", "p": 108, "from": 930, "to": 1040, "if": {"work": True}})
rule(y, "work_afternoon_dessert")["from"] = 1040
k = "npc.matsubara_noriko"
P[k]["rules"].append({"id": "work_noon_counter", "place": "room_grocery/柜台后", "act": "替恒介看柜台", "p": 106, "from": 715, "to": 790, "if": {"work": True}})
rule(k, "work_lunch").update({"from": 795, "to": 845})
rule(k, "work_pm_shop")["from"] = 850
fixes.append("松原杂货店：恒介、纪子原来同时 12:00～13:00 回家吃午饭，柜台没人；改成纪子 11:55～13:10 看柜台，13:15 再吃午饭")
rule("npc.nomura_miho", "work_sat_market").setdefault("if", {})["flags"] = ["saturday_market"]
fixes.append("周六早市：美穗新稿每周六都去早市摊，早市要风物志那章开了才摆；这条加上 saturday_market 条件")
for pid in ("npc.matsubara_noriko", "npc.kashiwagi_miki", "npc.tadokoro_sumie"):
    rule(pid, "party_wed_karuta")["to"] = 1020
for party in doc["parties"]:
    if set(party["people"]) == {"npc.matsubara_noriko", "npc.kashiwagi_miki", "npc.tadokoro_sumie"} and party["from"] == 960:
        party["to"] = 1020
fixes.append("周三柏木家歌牌：澄江 17:30 散场后走回牧场吃晚饭，赶上节日（百鬼夜行 18:00 开场）就迟到；三人散场提早到 17:00")
rule("npc.kashiwagi_miki", "work_pm_prep")["place"] = "room_school/教室后面"
fixes.append("学校下午：美纪在讲台、信彦在讲台旁，程序把美纪挤到讲台旁和信彦站同一格；美纪改到教室后面")
for pid in ("npc.tachibana_yuma", "npc.sakaki_reiji"):
    r = next((r for r in P[pid]["rules"] if r["id"] == "fri_restaurant"), None)
    if r and r["from"] >= 1170:
        r["from"] = 1120 if pid == "npc.tachibana_yuma" else 1155
fixes.append("周五餐馆：座位 11、12 的悠真、怜司 19:30 才出门，19:30 时还在路上；怜司提早到 19:15、悠真（从海坡长椅过来，路远）提早到 18:40 出发")
# 泡汤先进更衣室（用户 2026-11-16 定，照星露谷）：补稿只写了泡汤，前后各补 10 分钟换衣服，泡汤时间相应缩短。
bathers = []
for pid, person in P.items():
    for r in list(person["rules"]):
        side = "men" if r["place"].startswith("room_onsen_men/") else "women" if r["place"].startswith("room_onsen_women/") else ""
        if not side or r["to"] - r["from"] < 40:
            continue
        change = "room_onsen_%s_change/%s更衣处" % (side, "男" if side == "men" else "女")
        cond = json.loads(json.dumps(r.get("if", {})))
        person["rules"].append({"id": r["id"] + "_change_in", "place": change, "act": "换衣服", "p": r["p"] - 1, "from": r["from"], "to": r["from"] + 10, **({"if": cond} if cond else {})})
        person["rules"].append({"id": r["id"] + "_change_out", "place": change, "act": "换回衣服", "p": r["p"] + 1, "from": r["to"] - 10, "to": r["to"], **({"if": json.loads(json.dumps(cond))} if cond else {})})
        r["from"] += 10; r["to"] -= 10
        bathers.append(person.get("name", pid))
    used = {}
    for r in person["rules"]:
        while r["p"] in used.values() and used.get(r["id"]) is None:
            r["p"] += 1
        used[r["id"]] = r["p"]
fixes.append("泡汤：补稿只写了泡在池里，前后各补 10 分钟在更衣室换衣服（%d 条）" % len(bathers))
r = next((r for r in P["npc.hanai_kano"]["rules"] if r["id"] == "st_mon"), None)
if r and r["to"] > 625:
    r["to"] = 625
fixes.append("周一佳乃上午在商店街广场待到 10:45，11:00 餐馆开门时还没回到柜台；提早到 10:25 回去")
late = 0
for person in P.values():
    for r in person["rules"]:
        if r["id"] == "fri_late_dinner" and r["from"] > 1120:
            r["from"] = 1120; late += 1
fixes.append("周五晚到候座：补稿 %d 人 19:35 才出门，19:00、19:30 时还没到店；提早到 18:40 出门，到店时座位已满就候座" % late)
fixes.append("花井餐馆：15:30～17:15 佳乃在集会所门口歇脚、结衣在灶台做甜点，柜台没人；改成结衣 15:30～17:20 看柜台再去做甜点")
# 渔具摊 6:00～18:00 只有庄吉一人：早上 6:00 到摊、午饭在摊后吃、收摊到 18:00，三人晚饭挪到 18:15～19:15。
s = "npc.hamano_shokichi"
rule(s, "work_stall_am").update({"from": 360, "to": 725})
rule(s, "work_lunch").update({"place": "shiomi_harbor/鱼具摊后", "act": "在摊后吃饭团"})
rule(s, "work_stall_pm").update({"from": 775, "to": 1080})
for pid in ("npc.hamano_shokichi", "npc.hamano_minato", "npc.hamano_konagi"):
    rule(pid, "party_dinner").update({"from": 1095, "to": 1155})
for party in doc["parties"]:
    if party["id"] == "party.hamano_dinner":
        party.update({"from": 1095, "to": 1155})
fixes.append("渔具摊（6:00～18:00）：庄吉原来 6:30 才到、中午回家、17:15 收摊；改成 6:00 到摊、午饭在摊后吃、18:00 收摊，滨野家三人晚饭从 17:30 挪到 18:15")

# 2. 跟系统挂钩的规则照旧保留：隐藏结局全村到广场、三年评价、博物馆夜读、周六早市、按惊蛰宫修复进度和地图解锁的去处。
OLD = json.loads(subprocess.check_output(["git", "show", "457e348aa:config/villagers.json"], cwd=ROOT).decode("utf-8"))["people"]
SYSTEM_KEYS = {"flags", "repaired", "repairs", "unlocked", "rel"}  # rel：交往约会、婚后住农场这些由恋爱系统给的作息
kept = 0
for pid, p in OLD.items():
    used_p = {r["p"] for r in P[pid]["rules"]}
    for r in p["rules"]:
        if not SYSTEM_KEYS & set(r.get("if", {})):
            continue
        r = json.loads(json.dumps(r))
        r["id"] = "sys_" + r["id"]
        if pid == "npc.hamano_shokichi" and r["id"] == "sys_stage0":
            r.update({"from": 1160, "to": 1220})  # 旧规则 17:30 去惊蛰宫，和 18:00 收摊冲突，挪到晚饭后
        if pid == "npc.nanjo_ritsu" and r["id"] in ("sys_reading1", "sys_reading2"):
            r.update({"from": 1290, "to": 1345})  # 新稿南条律 22:30 睡，夜读从 23:05 挪到 21:30
        if "ruin_09" in r.get("if", {}).get("repaired", []) and r["place"] == "misake/惊蛰宫庭院":
            r["if"]["weekdays"] = [5, 6]  # 庭院修好后周六、周日傍晚来斗虫（旧日程周六另有轮换规则带人过去，新稿没有）
            r["from"] = 840  # 新稿里这几人周末下午离御岳远，14:00 出门才赶得上傍晚
        r["p"] += 1000  # 盖过新稿的日常和聚会（新稿优先级都在 1000 以下），系统事件当天照旧发生
        while r["p"] in used_p:
            r["p"] += 1
        used_p.add(r["p"])
        P[pid]["rules"].append(r)
        kept += 1
fixes.append(f"沿用旧日程里跟系统挂钩的 {kept} 条规则（条件里有 flags、repaired、repairs、unlocked、rel 的：隐藏结局、三年评价、夜读、早市、修复和解锁后的去处、交往约会、婚后作息），编号加 sys_ 前缀、优先级加 1000")
doc["fixes"] = fixes
OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
print("\n".join(fixes))
