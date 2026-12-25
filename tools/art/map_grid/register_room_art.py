# 室内美术和能砍的野树登记进 config/art_variants.json（2026-11-09，美术标准 §21）：没有物品身份的景物用 scenery:<名称>，
# 每张图一条版本记录（室内不分季节，能砍的树四季各一条），尺寸读 PNG 实际宽高，锚点是脚底（底边中点）；墙纸竖条、地板锚点 [0, 0]。
# 按登记表原来的排版（每条版本一行）追加在末尾，已登记的跳过，可以反复跑。改完把 tests/core/test_art_variants.gd 里的对象数改成打印的总数。
# 用法：python -X utf8 tools/art/map_grid/register_room_art.py
import json
import os
import struct

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
REG = os.path.join(ROOT, "config", "art_variants.json")
RECORDS = "生成记录 art_work/interiors_20261109/generation_records.json"
NPC_RECORDS = "提示词和清单 art_work/npc_interiors_20261109/prompts.json、sheets.json"
# 家具母版缩的地图版：名字 → 物品批次家具编号（prepare_room_art.gd furn 命令用的表，见 art_work/interiors_20261109/README.md）
FURN = {"f_wardrobe": "03_2", "f_cupboard": "03_3", "f_teacab": "03_4", "f_bookshelf": "03_5", "f_dresser": "03_1", "f_shrine": "04_1",
        "f_tv_bw": "04_2", "f_tv_color": "04_3", "f_fridge": "05_1", "f_washer": "05_2", "f_cornercab": "19_2", "f_liquor": "17_3",
        "f_grandclock": "17_4", "f_records": "15_5", "f_coatrack": "13_1", "f_rubberplant": "19_5", "f_basket": "20_4", "f_toybox": "16_1",
        "f_birdcage": "11_3", "f_kamado": "08_4", "f_sink": "08_5", "f_ricejar": "09_2", "f_charcoal": "17_2", "f_sewing": "06_4",
        "f_plantstand": "19_4", "f_piano": "15_3", "f_bunkbed": "08_2", "f_calligraphy": "16_5", "f_kotatsu": "01_2", "f_lowtable": "01_1",
        "f_cushion": "01_3", "f_irori": "20_5", "f_globe": "12_2", "f_wallclock": "06_5", "f_calendar": "12_3", "f_scroll": "10_1",
        "f_painting": "12_4", "f_gyotaku": "12_1", "f_bugframe": "11_5", "f_blackboard_s": "16_3", "f_radio": "04_4", "f_bugcage": "11_4",
        "f_noren": "13_4", "f_rug_round": "14_4", "f_rug_rect": "14_5", "f_phone": "06_3", "f_daruma": "10_2", "f_luckycat": "10_3",
        "f_vase": "09_4", "f_bonsai": "09_5", "f_fan": "05_3", "f_goldfish": "11_2", "f_dtable": "02_2", "f_dchair": "02_3", "f_bed": "08_1",
        "f_shelf_wide": "03_5", "f_lamp": "07_4", "f_painting_wide": "12_4", "f_tv_home": "04_2"}
WALLS = {"wall_earth": "聚乐土墙", "wall_plaster": "白灰泥墙配木腰板", "wall_boards": "木板墙", "wall_washi": "和纸墙",
         "wall_kitchen": "厨房瓷砖墙", "wall_white": "素白墙（自己家）", "wall_sakura": "樱花墙纸（自己家）"}
FLOORS = {"floor_tatami_mat": "榻榻米（按真实铺法拼）", "floor_wood_light": "浅色木地板", "floor_wood_dark": "胡桃木地板",
          "floor_doma": "土间", "floor_tile_white": "白瓷砖地"}
TREES = {"cedar": "杉树", "sawtooth_oak": "麻栎", "maple": "枫树", "sakura": "樱树", "ginkgo": "银杏", "chestnut": "栗树", "zelkova": "榉树"}


def size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return list(struct.unpack(">II", head[16:24]))


def variant(vid, res, path, anchor, season=None):
    w, h = size(path)
    v = {"id": vid, "usage": "map"}
    if season: v["season"] = season
    v.update({"path": res, "canvas_px": [w, h], "anchor_px": [w // 2, h - 1] if anchor else [0, 0], "version": 1})
    return v


def main():
    index = json.load(open(os.path.join(ROOT, "assets", "items", "index.json"), encoding="utf-8"))
    furn_name = {e["file"]: e["item"] for e in index["files"] if e.get("kind") == "furniture"}
    new = {}
    folder = os.path.join(ROOT, "assets", "map_interior")
    for f in sorted(os.listdir(folder)):
        if not f.endswith(".png"): continue
        name = f[:-4]
        if name in FURN:
            note = "室内美术：家具母版 %s（assets/items/furniture/furn_%s_master.png）缩的地图版（2026-11-09 入库）" % (furn_name.get("furniture/furn_%s_master.png" % FURN[name], name), FURN[name])
        else:
            note = "室内美术：%s（2026-11-09 入库，%s）" % (name, RECORDS)
        new["scenery:interior_" + name] = {"note": note, "variants": [variant("map", "res://assets/map_interior/" + f, os.path.join(folder, f), True)]}
    # 风格多样化的新家具、装饰地图版（2026-11-09，prepare_room_art.gd style 复制进来，村民室内摆设用；锚点照索引）
    sv = os.path.join(folder, "style_variety")
    anchors, items = {}, {}
    for kind in ["furniture", "decor"]:
        index = json.load(open(os.path.join(ROOT, "assets", "items", "style_variety", "index_%s.json" % kind), encoding="utf-8"))
        for e in index["files"]:
            if e["use"] == "map":
                anchors[os.path.basename(e["file"])] = [int(round(e["anchor_px"][0])), int(round(e["anchor_px"][1]))]
                items[os.path.basename(e["file"])] = "%s %s（%s）" % (e["id"], e["item"], e.get("direction", "down"))
    for f in sorted(os.listdir(sv)) if os.path.isdir(sv) else []:
        if not f.endswith(".png"): continue
        v = variant("map", "res://assets/map_interior/style_variety/" + f, os.path.join(sv, f), True)
        v["anchor_px"] = anchors[f]
        new["scenery:interior_sv_" + f[:-8]] = {"note": "室内美术：风格多样化 %s 的地图版（assets/items/style_variety/ 原样复制，村民室内摆设用，2026-11-09）" % items[f],
                                               "variants": [v]}
    # 村民室内物件（2026-11-10）：prepare_room_art.gd batch 切好的记在 npc/index.json；物件登记成 scenery:interior_npc_<文件名>，
    # 这一批的新墙、新地板登记成 scenery:<名字>（没画之前是色块占位，不登记）。
    npc_index = os.path.join(folder, "npc", "index.json")
    if os.path.exists(npc_index):
        for pid, e in sorted(json.load(open(npc_index, encoding="utf-8")).items()):
            file = os.path.join(ROOT, *e["path"][len("res://"):].split("/"))
            if not os.path.exists(file): continue
            if e["kind"] == "wallstrip":
                new["scenery:" + pid] = {"note": "地图格式：室内墙纸（64×192 竖条）%s（2026-11-10，%s）" % (e["title"], NPC_RECORDS),
                                         "variants": [variant("map", e["path"], file, False)]}
            elif e["kind"] == "floortile":
                new["scenery:" + pid] = {"note": "地图格式：室内地板（128×128，2 格一循环）%s（2026-11-10，%s）" % (e["title"], NPC_RECORDS),
                                         "variants": [variant("map", e["path"], file, False)]}
            else:
                new["scenery:interior_npc_" + pid] = {"note": "室内美术：村民室内物件 %s（占地 %s，2026-11-10 入库，%s）" % (e["name"], e["size"], NPC_RECORDS),
                                                      "variants": [variant("map", e["path"], file, True)]}
    rooms = os.path.join(folder, "rooms")
    for f in sorted(os.listdir(rooms)):
        if f.endswith(".png"):
            new["scenery:interior_partition_" + f[:-14]] = {"note": "室内美术：前店后住的隔墙（build_room_art.gd 用这间的墙面竖条、暖帘和挂件拼，2026-11-09）",
                                                            "variants": [variant("map", "res://assets/map_interior/rooms/" + f, os.path.join(rooms, f), True)]}
    interior = os.path.join(ROOT, "assets", "map_format", "interior")
    for k, v in WALLS.items():
        new["scenery:" + k] = {"note": "地图格式：室内墙纸（64×192 竖条）%s（2026-11-09，%s）" % (v, RECORDS),
                               "variants": [variant("map", "res://assets/map_format/interior/%s.png" % k, os.path.join(interior, k + ".png"), False)]}
    for k, v in FLOORS.items():
        new["scenery:" + k] = {"note": "地图格式：室内地板（128×128，2 格一循环）%s（2026-11-09，物品批次的地板做成无缝）" % v,
                               "variants": [variant("map", "res://assets/map_format/interior/%s.png" % k, os.path.join(interior, k + ".png"), False)]}
    for k, v in TREES.items():
        vs = []
        for s in ["spring", "summer", "autumn", "winter"]:
            p = os.path.join(ROOT, "assets", "map_world", s, "wildtree_%s.png" % k)
            vs.append(variant(s, "res://assets/map_world/%s/wildtree_%s.png" % (s, k), p, True, s))
        new["scenery:world_wildtree_" + k] = {"note": "能砍的野树 %s 的四季（物品批次画的树按树干对齐，prepare_wild_trees.gd，2026-11-09）" % v, "variants": vs}

    text = open(REG, encoding="utf-8").read()
    have = json.loads(text)["objects"]
    add = {k: v for k, v in new.items() if k not in have}
    # 重画、重切后尺寸变了的：把登记表里那一行换成新尺寸（每条版本一行，原样找到才换）
    resized = 0
    for k, v in new.items():
        for old, now in zip(have.get(k, {}).get("variants", []), v["variants"]):
            if old != now and old.get("path") == now["path"] and json.dumps(old, ensure_ascii=False) in text:
                text = text.replace(json.dumps(old, ensure_ascii=False), json.dumps(now, ensure_ascii=False), 1)
                resized += 1
    if resized:
        json.loads(text)
        open(REG, "w", encoding="utf-8", newline="\n").write(text)
        print("改了尺寸 %d 条" % resized)
    if add:
        tail = "\n  }\n}"
        assert text.rstrip("\n").endswith(tail.strip("\n").replace("\n", "\n")) or text.rstrip().endswith("}\n  }\n}")
        body = text.rstrip()
        cut = body.rfind("\n  }\n}")
        chunks = []
        for k, v in add.items():
            lines = ['    %s: {' % json.dumps(k, ensure_ascii=False), '      "note": %s,' % json.dumps(v["note"], ensure_ascii=False), '      "variants": [']
            lines.append(",\n".join("        " + json.dumps(x, ensure_ascii=False) for x in v["variants"]))
            lines += ["      ]", "    }"]
            chunks.append("\n".join(lines))
        text = body[:cut] + ",\n" + ",\n".join(chunks) + body[cut:] + "\n"
        json.loads(text)
        open(REG, "w", encoding="utf-8", newline="\n").write(text)
    total = len(json.loads(open(REG, encoding="utf-8").read())["objects"])
    print("新登记 %d 个，共 %d 个对象" % (len(add), total))
    return len(add), total


if __name__ == "__main__":
    main()
