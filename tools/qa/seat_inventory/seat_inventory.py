"""桌椅和座位清点出表（2026-11-16 地图会话；给“桌椅拆开、村民拉出椅子再坐、泡汤先换浴巾”做准备，只读不改）。
读 seat_inventory.gd 导出的 JSON（每张图的家具、座位系统认出的座位、点位）和 config/villagers.json（村民的地点和日程），出一份 Markdown：
1. 桌椅画在同一张图里的家具（COMBINED，人看图认的）：每件在哪张图、哪一格、翻没翻转、占几格，旁边 1.5 格内有哪些村民座位点；
2. 村民的座位点（名字里带 座位、吧台座、背对座、牌桌、饭桌、餐桌、长椅、足汤 的地点）：在哪、谁在用、离它最近的家具是什么、是不是已经分开的椅凳；
3. 已经分开的椅凳（座位系统 config/seats.json 认得的家族）各图几件；户外长椅；
4. 汤屋男汤、女汤的更衣处、池子、衣柜、泡汤点现状。
用法：python -X utf8 tools/qa/seat_inventory/seat_inventory.py [清点 JSON] [输出 md]
"""
import json
import os
import sys
from collections import defaultdict

SRC = sys.argv[1] if len(sys.argv) > 1 else ".test_runs/seat_inventory.json"
OUT = sys.argv[2] if len(sys.argv) > 2 else ".test_runs/seat_inventory.md"
T = 16.0
# 桌椅（或台面和坐具）画在同一张图里的家具：图名 → 画的是什么、要拆成什么（2026-11-16 看 369 张室内家具图认的）
COMBINED = {
    "school_desk_a.png": ("课桌＋椅（椅在桌后）", "课桌、学生椅"),
    "school_desk_b.png": ("课桌＋椅（椅在桌后）", "课桌、学生椅"),
    "ni_x_public_1_6.png": ("两套课桌椅并排", "课桌 ×2、学生椅 ×2"),
    "ni_x_public_1_4.png": ("讲桌＋椅（椅在桌后）", "讲桌、椅"),
    "ni_x_public_1_1.png": ("长会议桌＋三把椅（椅在桌后）", "长桌、椅 ×3"),
    "restaurant_table.png": ("餐桌＋两只圆凳（凳在桌前）", "餐桌、圆凳 ×2"),
    "ni_f05_restaurant_1_4.png": ("小圆桌＋两只凳", "小圆桌、凳 ×2"),
    "ni_f12_ranch_1_1.png": ("饭桌＋两条长凳", "饭桌、长凳 ×2"),
    "ni_f12_ranch_1_5.png": ("小桌＋椅", "小桌、椅"),
    "ni_f07_kashiwagi_1_3.png": ("书桌＋椅", "书桌、椅"),
    "ni_f14_shared_1_1.png": ("书桌＋椅", "书桌、椅"),
    "ni_f16_research_1_2.png": ("书桌＋椅", "书桌、椅"),
    "ni_f19_saegusa_1_1.png": ("书桌＋椅", "书桌、椅"),
    "office_desk.png": ("办公桌＋椅（椅在桌后）", "办公桌、椅"),
    "lab_desk.png": ("实验桌＋凳", "实验桌、凳"),
    "f_dresser.png": ("梳妆台＋凳", "梳妆台、凳"),
    "f_piano.png": ("钢琴＋琴凳", "钢琴、琴凳"),
    "ni_f02_kuze_1_4.png": ("小凳＋棋盘", "凳、棋盘（待美术确认）"),
}
# 只有坐具、没画桌子，但座位系统还不认的（不用拆，要登记成座位）
SEAT_ONLY = {
    "ni_f09_carpenter_2_3.png": "木椅", "ni_f03_mayor_1_4.png": "扶手椅", "ni_f06_clinic_1_5.png": "窗边藤椅", "ni_f21_kuno_1_1.png": "躺椅",
    "ni_x_home_1_1.png": "沙发", "ni_x_public_1_7.png": "一摞折叠椅（摆设）", "onsen_lobby_bench.png": "汤屋大堂长凳", "onsen_bench.png": "汤屋长凳",
    "bench.png": "长凳", "museum_bench.png": "博物馆长凳", "cushions.png": "一排坐垫", "f_cushion.png": "坐垫", "ni_f14_shared_1_4.png": "懒人沙发",
    "ni_f18_takahashi_1_2.png": "懒人沙发",
}
SEAT_WORDS = ["座位", "吧台座", "背对座", "牌桌", "饭桌", "餐桌", "长椅", "足汤", "石凳", "凳"]
OUTDOOR = {"farm", "shop_street", "sakurazaka", "furinkoji", "tadokoro_ranch", "cicada_forest", "shiomi_harbor", "shionone_beach", "misake",
           "hinata_slope", "bamboo_grove", "cloud_onsen", "bus_stop", "sea_slope", "jizo_path", "kyokyoku_trail", "reed_boardwalk", "cedar_forest",
           "mirror_lake", "star_crater", "aoba_gorge", "underground_stream"}

inv = json.load(open(SRC, encoding="utf-8"))
vil = json.load(open("config/villagers.json", encoding="utf-8"))
names = {pid: p.get("name", pid) for pid, p in vil["people"].items()}
users = defaultdict(set)
for pid, p in vil["people"].items():
    for r in p["rules"]:
        users[r["place"]].add(names[pid])
for fest in vil.get("festivals", {}).values():
    pass


def cell(x, y):
    return int(x // T), int((y - 1) // T)


def base(path):
    return os.path.basename(path)


def near_places(area, x, y, reach):
    out = []
    for pid, pl in vil["places"].items():
        if pl["area"] != area:
            continue
        dx, dy = pl["at"][0] - x, pl["at"][1] - y
        if abs(dx) <= reach and abs(dy) <= reach:
            out.append((round((dx * dx + dy * dy) ** 0.5), pid.split("/", 1)[1]))
    return [n for _, n in sorted(out)]


lines = ["# 桌椅和座位清点（seat_inventory.py 生成）", ""]
# ---------- 1. 画在一起的桌椅
rows = []
for area, v in inv.items():
    for it in v["items"]:
        b = base(it["art"])
        if it["layer"] != "摆设" or b not in COMBINED:
            continue
        cx, cy = cell(it["x"], it["y"])
        blk = it["block"]
        occ = f"{cx + blk[0]},{cy + blk[1]} 起 {blk[2]}×{blk[3]}" if blk and blk[2] else "按规则表"
        rows.append((area, b, cx, cy, it["flip"], round(it["w"] / T, 1), round(it["h"] / T, 1), occ, near_places(area, it["x"], it["y"] - 8, 28), it["node"]))
lines += ["## 1. 桌椅画在同一张图里的家具（要拆）", "",
          f"共 {len(rows)} 件、{len({r[1] for r in rows})} 种图、{len({r[0] for r in rows})} 张图。脚底格是家具图底边正中所在的格。", "",
          "| 图 | 画的是 | 拆成 | 场景 | 脚底格 | 翻转 | 图大小（格） | 挡路 | 旁边的村民座位点 |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
for r in sorted(rows, key=lambda r: (r[1], r[0], r[3], r[2])):
    lines.append(f"| `{r[1]}` | {COMBINED[r[1]][0]} | {COMBINED[r[1]][1]} | {r[0]} | {r[2]},{r[3]} | {'是' if r[4] else ''} | {r[5]}×{r[6]} | {r[7]} | {'、'.join(r[8])} |")
lines.append("")
# ---------- 2. 村民的座位点
lines += ["## 2. 村民的座位点", "",
          "点名里带 座位、吧台座、背对座、牌桌、饭桌、餐桌、长椅、足汤、凳 的地点。“最近的家具”取离点 2 格内最近的一件；“已分开”指座位系统认得的椅凳。", "",
          "| 场景 | 点 | 格 | 谁在用 | 最近的家具 | 家具脚底格 | 状态 |", "| --- | --- | --- | --- | --- | --- | --- |"]
count = defaultdict(int)
for pid, pl in sorted(vil["places"].items()):
    name = pid.split("/", 1)[1]
    if not any(w in name for w in SEAT_WORDS):
        continue
    area = pl["area"]
    x, y = pl["at"]
    best = None
    for it in inv.get(area, {}).get("items", []):
        if it["layer"] != "摆设":
            continue
        d = ((it["x"] - x) ** 2 + (it["y"] - 8 - y) ** 2) ** 0.5
        if d <= 2 * T and (best is None or d < best[0]):
            best = (d, it)
    if best is None:
        state, art, at = "旁边 2 格内没有家具（站位）", "", ""
    else:
        it = best[1]
        b = base(it["art"])
        art, at = f"`{b}`", "%d,%d" % cell(it["x"], it["y"])
        state = "桌椅画在一起，要拆" if b in COMBINED else "已分开的椅凳" if it["family"] else "只有坐具、座位系统不认" if b in SEAT_ONLY else "不是坐具（桌、台、别的摆设）"
    count[state] += 1
    lines.append(f"| {area} | {name} | {int(x // T)},{int(y // T)} | {'、'.join(sorted(users.get(pid, []))) or '（没有日程用）'} | {art} | {at} | {state} |")
lines += ["", "小计：" + "；".join(f"{k} {n} 个" for k, n in sorted(count.items(), key=lambda kv: -kv[1])), ""]
# 场景里有点、村民日程没用到的座位点
lines += ["### 场景里有、村民日程还没用到的座位点", "", "| 场景 | 点 | 格 | 最近的家具 | 家具脚底格 |", "| --- | --- | --- | --- | --- |"]
for area, v in sorted(inv.items()):
    for name, p in sorted(v["points"].items()):
        if not any(w in name for w in SEAT_WORDS) or f"{area}/{name}" in vil["places"]:
            continue
        best = None
        for it in v["items"]:
            if it["layer"] != "摆设":
                continue
            d = ((it["x"] - p[0]) ** 2 + (it["y"] - 8 - p[1]) ** 2) ** 0.5
            if d <= 2 * T and (best is None or d < best[0]):
                best = (d, it)
        art = f"`{base(best[1]['art'])}`" if best else ""
        at = "%d,%d" % cell(best[1]["x"], best[1]["y"]) if best else ""
        lines.append(f"| {area} | {name} | {int(p[0] // T)},{int(p[1] // T)} | {art} | {at} |")
lines.append("")
# ---------- 3. 已分开的椅凳、只有坐具的
fam = defaultdict(lambda: defaultdict(int))
only = defaultdict(lambda: defaultdict(int))
for area, v in inv.items():
    for it in v["items"]:
        if it["layer"] != "摆设":
            continue
        b = base(it["art"])
        if it["family"]:
            fam[b][area] += 1
        elif b in SEAT_ONLY:
            only[b][area] += 1
lines += ["## 3. 已经分开的椅凳（座位系统认得，主角能坐）", "", "| 图 | 件数 | 在哪些场景 |", "| --- | --- | --- |"]
for b, m in sorted(fam.items()):
    lines.append(f"| `{b}` | {sum(m.values())} | {'、'.join(f'{a}×{n}' for a, n in sorted(m.items()))} |")
lines += ["", "## 4. 只有坐具、座位系统还不认的（不用拆，要登记成座位）", "", "| 图 | 是什么 | 件数 | 在哪些场景 |", "| --- | --- | --- | --- |"]
for b, m in sorted(only.items()):
    lines.append(f"| `{b}` | {SEAT_ONLY[b]} | {sum(m.values())} | {'、'.join(f'{a}×{n}' for a, n in sorted(m.items()))} |")
# ---------- 5. 户外长椅
lines += ["", "## 5. 户外的长椅", "", "| 场景 | 图 | 脚底格 | 翻转 | 旁边的村民点 |", "| --- | --- | --- | --- | --- |"]
for area in sorted(OUTDOOR):
    for it in inv.get(area, {}).get("items", []):
        b = base(it["art"])
        if it["layer"] == "摆设" and ("bench" in b or it["family"]):
            cx, cy = cell(it["x"], it["y"])
            lines.append(f"| {area} | `{b}` | {cx},{cy} | {'是' if it['flip'] else ''} | {'、'.join(near_places(area, it['x'], it['y'] - 8, 28))} |")
# ---------- 6. 汤屋
lines += ["", "## 6. 汤屋更衣处现状", ""]
for area in ["room_onsen_bath", "room_onsen_men", "room_onsen_women"]:
    v = inv.get(area)
    if not v:
        continue
    lines.append(f"**{area}**（{v['size'][0]}×{v['size'][1]} 格）")
    lines.append("")
    lines.append("- 点位：" + "；".join(f"{n} {int(p[0] // T)},{int(p[1] // T)}" for n, p in sorted(v["points"].items())))
    arts = defaultdict(list)
    for it in v["items"]:
        if it["layer"] == "摆设":
            arts[base(it["art"])].append("%d,%d" % cell(it["x"], it["y"]))
    lines.append("- 摆设：" + "；".join(f"`{b}` 在 {'、'.join(c)}" for b, c in sorted(arts.items())))
    wall = defaultdict(list)
    for it in v["items"]:
        if it["layer"] != "摆设":
            wall[base(it["art"])].append("%d,%d" % cell(it["x"], it["y"]))
    if wall:
        lines.append("- 贴地、墙上：" + "；".join(f"`{b}` 在 {'、'.join(c)}" for b, c in sorted(wall.items())))
    lines.append("")
open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
print("写好", OUT, "；画在一起的", len(rows), "件；座位点", sum(count.values()), dict(count))
