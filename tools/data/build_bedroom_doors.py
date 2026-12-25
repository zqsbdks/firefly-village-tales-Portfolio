# 村民卧室的门（2026-11-16，用户：“NPC 每个人的房间都要有门，好感度到了才能进去”）。
# 从室内布局（tools/art/map_grid/layouts/room_*.json，maps_interiors.py 生成）找出每间卧室和公共区之间的门洞，
# 生成 config/bedroom_doors.json：哪张图哪几格是卧室门、门朝哪（front 横墙正面 / side 竖墙侧面）、房间住的是谁、哪一户。
# 卧室 = 房间里有“床边·<名字>”点位的房间；住的人就是这些名字。门槛（几颗心）写在同一张表的 rules 里，不写进代码。
# 规则照星露谷（开发定·暂定）：任一住户好感 2 心起能进；同一户的家人、住户本人不受限；设定原件没写哪间房有特殊条件。
# 用法：python -X utf8 tools/data/build_bedroom_doors.py
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAYOUTS = ROOT / "tools" / "art" / "map_grid" / "layouts"
OUT = ROOT / "config" / "bedroom_doors.json"

# 不单独设门的卧室例外（本次重排后为空）。
NOT_BEDROOM = {}  # 久野家已有独立起居间，卧室照常设门
# 门的样式（2026-11-16 用户看录像后定：按各家装修分四种，表在 docs/art/村民卧室门_20261116.md）
STYLE = {"room_kuno": "plank"}
for _m in ["room_asakura", "room_asakura_2f", "room_dyework_2f", "room_takahashi_2f", "room_kuze"]: STYLE[_m] = "shoji"
for _m in ["room_hamano", "room_carpenter", "room_grocery_2f", "room_katayama", "room_restaurant_2f", "room_smithy_2f", "room_saegusa", "room_research_2f"]: STYLE[_m] = "fusuma"
for _m in ["room_boat", "room_forester"]: STYLE[_m] = "plank"   # 2026-11-17 滨野家去掉二楼、卧室改拉门（主管：卧室走木拉门）
for _m in ["room_clinic_2f", "room_kashiwagi_2f", "room_mayor", "room_nomura_2f", "room_ranch_2f", "room_shared_2f"]: STYLE[_m] = "panel"
# 整张楼层作为卧室时的楼梯权限登记；本次重排后为空。
STAIR_ROOMS = {}  # 单层小屋的孩子卧室改用普通房门
# 卧室以外的房门（free：同一套门的画面和开关，谁都能进，不按好感拦；门对通行没有任何阻挡）。
# 2026-11-17 先做了浴室、洗手间的小门；2026-11-19 用户看室内对比图：“房间怎么都没有门”，按真实住宅习惯补齐：
# 1. 私密或功能房（PRIVATE 里的词）和别的房间之间装门；
# 2. 店面、办事大厅这类营业的地方（BIZ）和住家的起居、厨房（HOME）之间装门（住店分开）；
# 3. 其余（走廊、玄关、楼梯间、客厅、厨房之间的开放过道，前店后坊连着土间的作坊）不装门，理由见 docs/art/室内房门_20261119.md。
BATH_WORDS = ("浴室", "洗手间")
PRIVATE = BATH_WORDS + ("书房", "储物间", "储藏", "仓库", "器材室", "道具间", "工具间", "饲养间", "分拣室", "研究室", "资料室", "阅览室",
                        "诊察室", "处置室", "办公室", "事务室", "休息间", "会议室", "教员室", "后厨", "客间", "牌棋室", "手工间", "工作间", "教室")
NOT_PRIVATE = ("玄关工作间",)   # 护林员小屋进门就是工作间，是玄关，不装门
BIZ = ("店面", "柜台大厅", "办事大厅", "候诊室", "直售间", "分拣间", "木工间", "涂装配色间", "染场", "锻造间", "修理间")
HOME = ("客厅", "起居间", "茶之间", "厨房兼餐厅", "小厨房", "侧屋厨房", "起居兼厨房")
OPEN_PAIRS = {("room_katayama", frozenset({"起居兼牌棋室", "土间玄关"})),
              ("room_katayama", frozenset({"起居兼牌棋室", "厨房兼餐厅"})),
              ("room_research", frozenset({"研究室", "资料室"}))}   # 佐伯的研究室和资料室是同一套工作空间，不隔门
# 门的样式按看门那一面的墙纸（2026-11-19，表见 docs/art/室内房门_20261119.md）：纸窗、神社墙 → 障子；土墙 → 隔扇；
# 木板、海边、原木、水泥、砖墙 → 木板门；其余洋室墙纸 → 洋式木门。浴室、洗手间不用纸门，和室人家的改木板门。
WALL_STYLE = {"wall_washi": "shoji", "wall_shrine": "shoji", "wall_earth": "fusuma",
              "wall_boards": "plank", "wall_coastal": "plank", "wall_log": "plank", "wall_concrete": "plank", "wall_brick": "plank"}
SIDE_STYLES = ("shoji", "fusuma", "plank", "panel", "bath")   # 2026-11-19 补了洋式木门侧面、浴室磨砂玻璃门（art_work/furniture_doors_20261119/）
# 汤屋室内浴场和露天岩汤之间的玻璃拉门（2026-11-19 补图后装上；门属于露天岩汤那边，谁都能过）
GLASS_PAIRS = {(m, frozenset({"露天岩汤", "浴场"})) for m in ("room_onsen_men", "room_onsen_women")}


# 店面、公共大厅的正面门（2026-11-22 主管查漏：doubleglass、shopglass 两种玻璃门画了没接上）：
# 门两侧有一间是店面类就用店铺玻璃门，是公共大厅类就用双开玻璃门（只有正面图，侧面门照旧）
SHOP_ROOMS = ("店面", "餐厅", "直售间", "授与所")
HALL_ROOMS = ("候诊室", "办事大厅", "柜台大厅", "大厅", "大堂")


def glass_style(a, b):
    names = (a["name"], b["name"])
    if any(w in n for n in names for w in SHOP_ROOMS): return "shopglass"
    if any(w in n for n in names for w in HALL_ROOMS) and not any(w in n for n in names for w in BATH_WORDS): return "doubleglass"
    return None


# 第二批保留原房门的门扇，换墙纸仅改变门洞内的墙面。
HOME_FREE_STYLES = {
    ("room_asakura", "0_A"): "fusuma",
    ("room_research", "0_A"): "plank",
    ("room_research", "0_R"): "plank",
}


def is_private(name):
    return any(w in name for w in PRIVATE) and name not in NOT_PRIVATE


def door_style(wall, bath):
    if bath:
        return "bath"   # 2026-11-19 浴室、洗手间统一换木框磨砂玻璃拉门（原来和室人家用木板门、洋室用洋式木门）
    return WALL_STYLE.get(wall, "panel")


def free_door(mid, a, b):
    """a、b 两间房之间要不要装（非卧室的）门：要装返回门属于哪间（私密的那间），不装返回 None。"""
    if (mid, frozenset({a["name"], b["name"]})) in OPEN_PAIRS:
        return None
    for x, y in ((a, b), (b, a)):
        if any(w in x["name"] for w in BATH_WORDS):
            return x
    for x, y in ((a, b), (b, a)):
        if is_private(x["name"]):
            return x
    for x, y in ((a, b), (b, a)):
        if x["name"] in HOME and y["name"] in BIZ:
            return x
    return None

def main():
    vill = json.loads((ROOT / "config" / "villagers.json").read_text(encoding="utf-8"))
    people = vill["people"]
    by_name = {p["name"]: pid for pid, p in people.items()}
    doors, maps, free = {}, {}, {}
    opened, missing_side = [], []
    for path in sorted(LAYOUTS.glob("room_*.json")):
        d = json.loads(path.read_text(encoding="utf-8"))
        if "rooms" not in d:
            continue
        mid = d["id"]
        rooms = d["rooms"]

        def room_of(x, y):
            for r in rooms:
                X, Y, W, H = r["rect"]
                if X <= x < X + W and Y <= y < Y + H:
                    return r
            return None

        owners = {}
        for n, (px, py) in d.get("spots", {}).items():
            if not n.startswith("床边·"):
                continue
            r = room_of(int(px), int(py))
            assert r, (mid, n)
            pid = by_name.get(n[3:])
            assert pid, (mid, n, "名册里没有这个人")
            owners.setdefault(r["key"], []).append(pid)
        for key in list(owners):
            if (mid, key) in NOT_BEDROOM:
                del owners[key]

        def room_bounds(r):
            if not d.get("scale_profile"):
                return r["rect"]
            parts = [part["rect"] for part in rooms if part["key"] == r["key"]]
            x, y = min(p[0] for p in parts), min(p[1] for p in parts)
            return [x, y, max(p[0]+p[2] for p in parts)-x, max(p[1]+p[3] for p in parts)-y]

        def entry(r, cells, face, other):
            ids = owners[r["key"]]
            homes = sorted({people[i]["household"] for i in ids})
            return {"cells": cells, "face": face, "room": r["name"], "key": r["key"], "rect": room_bounds(r), "from": other["name"], "style": STYLE[mid], "wall": other["wall"],
                    "owners": ids, "households": homes}

        gaps = {tuple(g) for g in d.get("gaps", [])}
        for (x, y) in sorted(gaps):
            L, R = room_of(x - 1, y), room_of(x + 1, y)
            if L and R:
                pair = [(L, R), (R, L)]
                cells, face = [[x, y]], "side"
            elif room_of(x, y - 1) and (x, y + 1) in gaps:
                up, down = room_of(x, y - 1), room_of(x, y + 3)
                pair = [(up, down), (down, up)]
                cells, face = [[x, y], [x, y + 1], [x, y + 2]], "front"
            else:
                continue
            if any(r["key"] in owners for r in pair[0]):
                continue   # 卧室门另算（下面）
            a, b = pair[0]
            glass = (mid, frozenset({a["name"], b["name"]})) in GLASS_PAIRS
            own = (a if a["name"] == "露天岩汤" else b) if glass else free_door(mid, a, b)
            if own is None:
                opened.append((mid, x, y, face, a["name"], b["name"]))
                continue
            other = b if own is a else a
            bath = any(w in own["name"] for w in BATH_WORDS)
            if face == "front":
                view = pair[0][1]   # 正面门画在下面那间房的后墙上，墙纸和门样式都按下面那间
                style = door_style(view["wall"], bath)
                wall = view["wall"]
            else:
                style = door_style((other if bath else own)["wall"], bath)
                wall = other["wall"]
                if style not in SIDE_STYLES:
                    missing_side.append((mid, own["name"], other["name"], style))
                    style = "plank"
            style = HOME_FREE_STYLES.get((mid, own["key"]), style)
            if face == "front" and not bath and glass_style(a, b):
                style = glass_style(a, b)
            if glass:
                style = "onsenglass"
            free.setdefault(mid, []).append({"cells": cells, "face": face, "room": own["name"], "key": own["key"], "rect": room_bounds(own),
                                             "from": other["name"], "style": style, "wall": wall})
        out = []
        for (x, y) in sorted(gaps):
            L, R = room_of(x - 1, y), room_of(x + 1, y)
            if L and R:   # 竖墙上的门洞（1 格）
                for a, b in ((L, R), (R, L)):
                    if a["key"] in owners:
                        assert b["key"] not in owners, (mid, x, y, "两间卧室直接相通")
                        out.append(entry(a, [[x, y]], "side", b))
                continue
            up, down = room_of(x, y - 1), None
            if not up or (x, y + 1) not in gaps:
                continue   # 只从横墙门洞的最上一格起算（门洞 3 格：墙顶 1 + 墙面 2）
            down = room_of(x, y + 3)
            assert down, (mid, x, y)
            for a, b in ((up, down), (down, up)):
                if a["key"] in owners:
                    assert b["key"] not in owners, (mid, x, y, "两间卧室直接相通")
                    out.append(entry(a, [[x, y], [x, y + 1], [x, y + 2]], "front", b))
        # 每间卧室都要有门（除了整张图就是卧室的阁楼）
        rooms_with_door = {e["key"] for e in out}
        for key in owners:
            if mid in STAIR_ROOMS and STAIR_ROOMS[mid] == key:
                r = next(r for r in rooms if r["key"] == key)
                maps[mid] = {"room": r["name"], "owners": owners[key],
                             "households": sorted({people[i]["household"] for i in owners[key]})}
                continue
            assert key in rooms_with_door, (mid, key, "卧室没有门洞")
        if out:
            doors[mid] = out
    data = {
        "_说明": "村民卧室的门（tools/data/build_bedroom_doors.py 从室内布局生成，别手改 doors、maps；改门槛改 rules、special）。"
                 "照星露谷：任一住户好感到 rules.hearts 心能进；同一户的家人和住户本人不受限；和住户结了婚的不受限；夜里村民睡着也照样能进。"
                 "special 按“图|房间代号”单独改门槛（设定原件没写特殊条件，现在是空的）。2026-11-16 开发定·暂定。",
        "rules": {"hearts": 2, "married_ok": True},
        "special": {},
        "doors": doors,
        "maps": maps,
        "free": free,
    }
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    n = sum(len(v) for v in doors.values())
    print("不装门的门洞", len(opened))
    for o in opened: print("  不装", *o)
    print("洋式侧面门缺图、暂用木板门", len(missing_side))
    for o in missing_side: print("  缺图", *o)
    print("门", n, "扇，", len(doors), "张图；梯子上去的卧室", list(maps), "；卧室以外的房门", sum(len(v) for v in free.values()), "扇")


if __name__ == "__main__":
    main()
