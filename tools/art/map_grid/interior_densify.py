"""室内加密（2026-11-22 朝仓家样板通过后推广到其余各栋）：按朝仓家的做法改写 interior_sample_plans.json 里选中的户，其余户一行不动。
做法（docs/gameplay/室内设计/朝仓家.md“加密样板”一节）：
- 后墙一排：空着的连续格子按长短放 2 格矮柜、3 格长矮柜、1 格窄柜，柜面摆一件小物；
- 侧墙、底墙：1 格小件（灯、篮、书堆、行李箱、杂志架、衣帽架……），墙角放大盆加小盆一组；
- 每间（洗手间、店面除外）至少一盏灯，至少一扇窗，挂件补到 2～4 件；
- 同一栋按出现次数挑最少用的那款，尽量不重复；
- 墙纸换墙裙版（make_wainscot_walls.py 生成的 *_ws），橙色软木地板换灰褐地毯或旧木板。
每放一件都检查：不压门口、点位、楼梯口、到达点和座位旁边一格；全屋地面都还走得到。放不下就跳过。
用法：uv run --offline --with pillow python tools/art/map_grid/interior_densify.py katayama grocery ...（户名是方案文件的键）；只打印不写入加 --dry。
"""
import collections
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PLANS = ROOT / "tools" / "art" / "map_grid" / "interior_sample_plans.json"
ART = ROOT / "assets" / "map_format" / "interior"

FU, D, WD, N = "extra/furniture/", "extra/desk/", "extra/wall_deco/", "npc/"
TL, LB, SS = 25.06, 22.27, 27.84
CAB2 = {  # 2 格矮柜 → 柜面高度（2026-11-22 加美术变体）
    FU + "wide_lowcab_drawers": TL, FU + "wide_lowcab_sliding": TL, FU + "low_bookshelf": SS, FU + "display_table": TL, "f_teacab": TL,
    FU + "wide_lowcab_drawers_walnut": TL, FU + "wide_lowcab_drawers_lacquer": TL, FU + "wide_lowcab_drawers_white": TL,
    FU + "wide_lowcab_sliding_bamboo": TL, FU + "wide_lowcab_sliding_lattice": TL, FU + "wide_lowcab_sliding_carved": TL,
    FU + "low_shelf_doors": SS, FU + "step_shelf": SS}
CAB2_KITCHEN = {"f_cupboard": TL}
CAB2_ENTRY = {"shoe_shelf": TL, N + "ni_g_entry_1_3": TL}
CAB3 = {FU + "long_lowcab_tansu": LB}
NARROW = FU + "narrow_lowcab"
SMALL = [N + "ni_g_books_1_3", N + "ni_g_books_1_1", N + "ni_g_books_1_5", N + "ni_g_books_1_4", N + "ni_g_books_1_2", N + "ni_g_books_2_1", "f_basket",
         "f_rattan_trunk", "f_cloth_sack", "f_wood_bucket", "f_clutter_paper_bag", "f_clutter_bundle"]
SMALL_KITCHEN = [N + "ni_g_kitchen_1_5", N + "ni_g_kitchen_1_6", N + "ni_g_books_2_1"]
SMALL_ENTRY = [N + "ni_g_entry_1_2", N + "ni_g_bedroom_1_7", N + "ni_g_books_2_1", "f_clutter_slippers", "f_rattan_trunk"]
SMALL_BATH = [N + "ni_g_bedroom_1_8", N + "ni_g_books_2_1", "towel_rack", "bath_stool_wood", "bath_bucket_wood", "bath_bucket_stack"]
LAMPS = [N + "ni_g_lamps_1_1", FU + "paper_lantern_new", "f_lamp", FU + "floor_lamp_new", FU + "lamp_andon"]
PLANT_BIG = ["f_rubberplant", N + "ni_g_plants_1_1", "f_plant_monstera", "f_plant_moneytree", "f_plant_bamboo", "f_plant_corner_two"]
SIDE_PIECES = [FU + "wide_lowcab_side_%s", FU + "bookcase_side_%s", FU + "cupboard_side_%s"]   # 侧墙柜架：左墙用 _left（柜面朝右）
WALL_LAMPS = [FU + "lamp_wall_wa", FU + "lamp_wall_glass"]
PLANT_SMALL = [N + "ni_g_plants_1_4", N + "ni_g_plants_1_5", N + "ni_g_plants_1_3", N + "ni_g_plants_1_2", "f_bonsai"]
PLANT_WIDE = [FU + "plant_big_fig", FU + "plant_big_palm"]
DESK = [D + "vase_flowers", D + "small_bonsai", D + "photo_frame", D + "alarm_clock", D + "radio", D + "globe", D + "book_stack",
        D + "sewing_box", D + "snack_box", D + "piggy_bank", D + "newspaper", D + "gramophone", D + "candlestick", D + "stand_mirror"]
DESK_KITCHEN = [N + "ni_g_kitchen_2_4", N + "ni_g_kitchen_2_5", N + "ni_g_kitchen_2_6", D + "fruit_bowl", D + "teapot_cups"]
HANG = [WD + "calendar_scroll", WD + "clock_round", WD + "photo_family_small", WD + "scroll_flower", WD + "uchiwa", WD + "wall_shelf_small",
        WD + "calendar_grid", WD + "clock_pendulum", WD + "scroll_ink", WD + "scroll_crane", N + "ni_g_walls_1_5", N + "ni_g_walls_2_6",
        N + "ni_g_walls_1_6", WD + "poster", WD + "hat_rack"]
HANG_WIDE = [WD + "painting_field", WD + "painting_sea", WD + "photo_family_wide", WD + "wall_shelf_books", WD + "wall_shelf_jars", N + "ni_g_walls_1_1"]
SEAT_WORDS = ("chair", "cushion", "sofa", "stool", "bench", "bed", "futon", "armchair", "seating/", "_04", "bedroom_1_1", "bedroom_1_4", "tatami_table", "chabudai", "table", "desk", "counter", "kamado", "sink", "stove", "irori", "bath_", "kotatsu")
LAMP_WORDS = ("lamp", "lantern", "ni_g_lamps", "candle")
NO_WAINSCOT = ("wainscot", "wood_panel", "mosaic", "redbrick", "shop_lattice", "boards", "log", "concrete", "_ws", "brick", "barn")
# 2026-11-22 第二批素材（assets/map_interior/iv/，每格 64 源像素原尺寸）：按房间风格加进素材池
IV = "iv/"
STYLE_POOLS = {
    "wa": {
        "cab2": {IV + "tansu_tea_small": TL, IV + "tokonoma_stand": 10.0},
        "cab3": {IV + "chest_nagamochi": 16.0},
        "tall2": [IV + "tansu_stair", IV + "kimono_rack"],
        "one": [IV + "cushion_stack", IV + "heater_kerosene", IV + "hibachi", IV + "mirror_stand_wa", IV + "butsudan_small"],
        "lamps": [IV + "lamp_floor_bamboo_paper"],
        "desk": [IV + "iron_kettle", IV + "tea_caddy_scoop", IV + "lacquer_tray_sweets", IV + "daruma", IV + "lucky_cat", IV + "go_bowls",
                 IV + "lamp_bamboo_small", IV + "candelabra_bronze", IV + "radio_dial"],
        "hang": [IV + "scroll_landscape", IV + "shikishi_board", IV + "wind_chime", IV + "kumade"],
        "hang_wide": [IV + "kamidana"],
        "wall_lamps": [],
    },
    "western": {
        "cab2": {IV + "cabinet_records": TL},
        "cab3": {},
        "tall2": [IV + "cabinet_china_glass"],
        "one": [IV + "side_table_drawer", IV + "globe_floor_stand", IV + "coat_stand_western", IV + "clock_grandfather", IV + "footstool"],
        "lamps": [IV + "lamp_floor_brass_tripod", IV + "lamp_floor_fringe"],
        "desk": [IV + "lamp_mushroom", IV + "radio_dial", IV + "candelabra_bronze", IV + "goldfish_bowl"],
        "hang": [IV + "mirror_oval_carved", IV + "hat_rack_antler_wood"],
        "hang_wide": [IV + "painting_still_life", IV + "wall_shelf_frames"],
        "wall_lamps": [IV + "lamp_wall_lily"],
    },
    "youth": {
        "cab2": {},
        "cab3": {},
        "tall2": [IV + "wardrobe_stickers", IV + "wardrobe_canvas"],
        "one": [IV + "guitar_stand", IV + "sports_bag_racket", IV + "sketchbook_stack", IV + "plush_pile", IV + "manga_stack",
                IV + "storage_boxes_color", IV + "easel_canvas", IV + "beanbag"],
        "lamps": [IV + "lamp_floor_branch"],
        "desk": [IV + "lamp_kid_animal", IV + "lamp_firefly_jar", IV + "record_player", IV + "alarm_clock_twin", IV + "goldfish_bowl",
                 IV + "lamp_bug_cage"],
        "hang": [IV + "poster_band", IV + "insect_specimen_frame", IV + "shell_hanging", IV + "schoolbag_hook"],
        "hang_wide": [IV + "corkboard_photos", IV + "bunting_flags"],
        "wall_lamps": [],
    },
    "shop": {
        "cab2": {IV + "produce_stand": 18.0, IV + "knife_glass_case": TL, IV + "woodware_display": 18.0},
        "cab3": {},
        "tall2": [IV + "shelf_store_three", IV + "appliance_shelf", IV + "fabric_roll_rack"],
        "one": [IV + "grain_sacks", IV + "newspaper_rack", IV + "milk_fridge", IV + "egg_tray_rack"],
        "lamps": [],
        "desk": [IV + "cash_register", IV + "scale_platform", IV + "candy_jars_row"],
        "hang": [IV + "stamp_frame", IV + "noren_shop"],
        "hang_wide": [IV + "farm_tool_wall"],
        "wall_lamps": [IV + "lamp_wall_ship"],
    },
    "work": {
        "cab2": {IV + "washi_cutting_table": 18.0, IV + "sawhorse_lumber": 14.0},
        "cab3": {},
        "tall2": [IV + "crate_stack_plain"],
        "one": [IV + "work_stool_tall", IV + "rope_coil", IV + "grain_sacks", IV + "anvil"],
        "lamps": [],
        "desk": [IV + "soldering_station", IV + "radio_dial"],
        "hang": [],
        "hang_wide": [IV + "tool_board_saws", IV + "color_swatch_wall", IV + "puppet_hanging_rack"],
        "wall_lamps": [IV + "lamp_wall_ship"],
    },
}
# 2026-11-22 全部 336 件到齐：按房间用途补的池（厨房、浴室、玄关），按各栋行业补的池（只加在店面、工坊、起居）
KIND_POOLS = {
    "kitchen": {"one": [IV + "rice_chest", IV + "pickle_jars_three", IV + "soy_barrel", IV + "veg_basket", IV + "firewood_pile"],
                "cab2": {IV + "counter_cutting_board": TL}, "tall2": [IV + "cupboard_tall_glass"],
                "hang": [IV + "knife_strip_ladles", IV + "dried_goods_string"], "hang_wide": [IV + "pot_rack_copper", IV + "kitchen_wallcab_bamboo"]},
    "bath": {"one": [IV + "washer_twin_tub", IV + "drying_rack_small", IV + "towel_basket", IV + "bamboo_shelf_bath"],
             "hang": [IV + "mirror_cabinet_small", IV + "pothos_hanging"]},
    "entry": {"one": [IV + "rain_boots", IV + "umbrella_stand_wagasa", IV + "water_jar_doma", IV + "farm_tools_lean", IV + "broom_dustpan"],
              "cab2": {IV + "shoe_cabinet_bench": 18.0}, "tall2": [IV + "shoe_cabinet_tall"],
              "hang": [IV + "mailbox_inside", IV + "key_board", IV + "raincoat_hook"], "hang_wide": [IV + "coat_hooks_clothes"]},
}
HOUSE_POOLS = {
    "smithy": {"one": [IV + "anvil"], "cab2": {IV + "quench_trough": 12.0}, "tall2": [IV + "iron_stock_rack"], "hang_wide": [IV + "tool_board_saws"]},
    "carpenter": {"cab2": {IV + "paint_can_rack": TL, IV + "sawhorse_lumber": 14.0}, "hang_wide": [IV + "tool_board_saws", IV + "color_swatch_wall"]},
    "dyework": {"cab2": {IV + "dye_vat_blue": 26.0}, "tall2": [IV + "fabric_roll_rack"], "hang_wide": [IV + "color_swatch_wall"]},
    "repair": {"tall2": [IV + "parts_drawer_wall"], "desk": [IV + "soldering_station"]},
    "boat": {"one": [IV + "oars_lean", IV + "fish_creel"], "cab2": {IV + "ship_model_stand": 16.0, IV + "chart_table_compass": 20.0},
             "hang": [IV + "ship_wheel_wall"], "hang_wide": [IV + "floats_string"]},
    "hamano": {"one": [IV + "fish_creel", IV + "fishing_rod_rack", IV + "diving_mask_harpoon"], "cab2": {IV + "fish_drying_rack": 14.0},
               "hang": [IV + "ship_wheel_wall"], "hang_wide": [IV + "floats_string", IV + "gyotaku"], "desk": [IV + "shell_box"]},
    "katayama": {"cab2": {IV + "kamishibai_stage_box": TL}, "hang_wide": [IV + "puppet_hanging_rack"]},
    "kuze": {"one": [IV + "gohei_stand", IV + "broom_rack"], "tall2": [IV + "vestment_wardrobe"], "desk": [IV + "sanbo_tray"], "hang": [IV + "kagura_bells_rack"]},
    "shrine_office": {"one": [IV + "taiko_small", IV + "gohei_stand", IV + "lanterns_pair_floor", IV + "broom_rack"], "cab2": {IV + "ledger_desk_wa": 16.0},
                      "tall2": [IV + "vestment_wardrobe", IV + "ema_rack"], "desk": [IV + "omikuji_box", IV + "sanbo_tray"],
                      "hang": [IV + "kagura_bells_rack"], "hang_wide": [IV + "festival_masks_wall", IV + "shimenawa_wall"]},
    "ranch": {"one": [IV + "milk_cans", IV + "butter_churn", IV + "hay_bale", IV + "saddle_rack", IV + "honey_jar_shelf"], "cab2": {IV + "egg_grading_table": 16.0},
              "tall2": [IV + "cheese_aging_rack"], "hang": [IV + "cowbell_hook"], "hang_wide": [IV + "painting_ranch"], "desk": [IV + "animal_carvings"]},
    "research": {"one": [IV + "file_cabinet_metal", IV + "map_tube_rack", IV + "telescope", IV + "weather_instrument_box", IV + "paper_pile"],
                 "tall2": [IV + "specimen_cabinet"], "desk": [IV + "microscope", IV + "test_tubes_flask"]},
    "office": {"one": [IV + "file_cabinet_metal", IV + "map_tube_rack", IV + "water_cooler", IV + "paper_pile"], "tall2": [IV + "trophy_cabinet"]},
    "school": {"one": [IV + "folding_chairs_stack", IV + "water_cooler", IV + "library_ladder"], "tall2": [IV + "trophy_cabinet", IV + "specimen_cabinet"],
               "desk": [IV + "microscope"]},
    "hall": {"one": [IV + "folding_chairs_stack", IV + "water_cooler"], "cab2": {IV + "festival_gear_box": 26.0}, "tall2": [IV + "trophy_cabinet"]},
    "post": {"one": [IV + "paper_pile", IV + "water_cooler"], "cab2": {IV + "parcel_scale_pile": 18.0}, "hang": [IV + "stamp_frame"]},
    "restaurant": {"one": [IV + "plant_tall_restaurant"], "hang_wide": [IV + "menu_board_pictures"], "desk": [IV + "condiment_set"]},
    "clinic": {"one": [IV + "height_weight_scale", IV + "medical_cart", IV + "handwash_station", IV + "toy_corner_blocks"],
               "tall2": [IV + "medicine_cabinet_glass"], "hang": [IV + "anatomy_chart"]},
    "onsen_bath": {"one": [IV + "towel_basket", IV + "bamboo_shelf_bath", IV + "lanterns_pair_floor"]},
}
CURRENT_HOUSE = [""]


def merged_pools(r, kind):
    sp = STYLE_POOLS.get(style_of(r, kind), STYLE_POOLS["western"])
    out = {k: (dict(v) if isinstance(v, dict) else list(v)) for k, v in sp.items()}
    if kind in ("bath", "kitchen", "entry"):   # 浴室、厨房、玄关不放起居风格的家具和小件（落地钟、地球仪进浴场，2026-11-22）
        out.update({"one": [], "cab2": {}, "cab3": {}, "tall2": [], "desk": [], "lamps": []})
    extra = [KIND_POOLS.get(kind, {})]
    if kind in ("shop", "work", "living"): extra.append(HOUSE_POOLS.get(CURRENT_HOUSE[0], {}))
    for e in extra:
        for k, v in e.items():
            if isinstance(v, dict): out.setdefault(k, {}).update(v)
            else: out[k] = out.get(k, []) + v
    return out


WA_WALLS = ("shoji", "tsuchi", "koshi", "aizome", "sakura_paper")


def style_of(r, kind):
    if kind in ("shop",): return "shop"
    if kind in ("work",): return "work"
    name = r["name"]
    if name.endswith("房间") and "夫妻" not in name: return "youth"
    if "tatami" in r["floor"] or any(w in r["wall"] for w in WA_WALLS) or any(w in name for w in ("围炉", "茶之间", "客间", "土间")): return "wa"
    return "western"


FLOOR_SWAP = {"floor_cork": ["floor_carpet", "floor_oldplank"], "floor_herringbone": ["floor_oldplank", "floor_carpet"], "floor_parquet": ["floor_oldplank", "floor_carpet"]}
FLOOR_SWAP_KITCHEN = ["floor_slate", "floor_tile_white"]
WALL_STYLE_NEEDS = set()


def kind_of(name):
    if any(w in name for w in ("洗手间", "浴室", "浴场", "汤")): return "bath"
    if any(w in name for w in ("厨", "餐区", "茶水")): return "kitchen"
    if any(w in name for w in ("玄关", "土间", "门厅", "走廊", "楼梯")): return "entry"
    if any(w in name for w in ("店面", "柜台", "大厅", "直售", "授与", "教室", "候诊", "办事")): return "shop"
    if any(w in name for w in ("工作", "工具", "仓库", "储藏", "储物", "器材", "锻造", "木工", "涂装", "染场", "分拣", "船坞", "修理", "饲养", "零件", "处置", "诊察")): return "work"
    return "living"


class Floor:
    def __init__(self, fl, used):
        self.fl, self.used = fl, used
        self.W, self.H = fl["size"]
        self.room_of = {}
        for r in fl["rooms"]:
            for x, y, w, h in r["rects"]:
                for yy in range(y, y + h):
                    for xx in range(x, x + w): self.room_of[(xx, yy)] = r["key"]
        self.doors = {tuple(c) for c in fl.get("doors", [])}
        self.block = set()
        self.keep = set()
        for x, y in self.doors:
            for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if c in self.room_of: self.keep.add(c)
        if fl.get("exit"):
            ex, ey = fl["exit"]
            self.keep.add((ex, ey - 1))
            self.start = (ex, ey - 1)
        else:
            self.start = None
        for name, (x, y) in fl.get("spots", {}).items():   # 点位四周也空着：不然点位夹成一格宽的过道，会被当成门洞（多人站位、闲逛都用它）
            self.keep.update({(x, y), (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)})
            if not name.startswith("床边"):   # 活动点位（家里、灶台前、柜台后……）周围 3×3 留空，闲逛有地方走
                self.keep.update({(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)})
        for x, y, w, word in fl.get("stairs", []):
            for c in ((x, y), (x + 1, y)): self.block.add(c)
            self.keep.update({(x, y + 1), (x + 1, y + 1)})
            if self.start is None: self.start = (x, y + 1)
        for p in fl.get("portals", []):
            for dx in range(p["size"][0]): self.block.add((p["at"][0] + dx, p["at"][1]))   # 门帘换图口
            a = tuple(map(int, p["arrive"]))
            self.keep.add(a)
            if self.start is None: self.start = a
        self.rugs = set()
        for r in fl["rooms"]:
            for it in r["furniture"]:
                if it[0] == "f":
                    for yy in range(it[3], it[3] + it[5]):
                        for xx in range(it[2], it[2] + it[4]):
                            self.block.add((xx, yy))
                            if any(w in it[1] for w in SEAT_WORDS):
                                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): self.keep.add((xx + dx, yy + dy))
                elif it[0] == "p":
                    c = (int(it[2]), int(float(it[3]) - 0.01))
                    self.block.add(c)
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): self.keep.add((c[0] + dx, c[1] + dy))
                elif it[0] == "r":
                    cx, cy = float(it[2]), float(it[3])
                    for yy in range(int(cy - 1.5), int(cy + 1.5) + 1):
                        for xx in range(int(cx - 2), int(cx + 2) + 1): self.rugs.add((xx, yy))

    def walk(self, c):
        return (c in self.room_of or c in self.doors) and c not in self.block

    def ok(self, cells):
        for c in cells:
            if c not in self.room_of or c in self.block or c in self.keep or c in self.rugs: return False
        trial = self.block | set(cells)
        start = self.start
        if start is None: return True
        seen, todo = {start}, [start]
        while todo:
            x, y = todo.pop()
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n not in seen and (n in self.room_of or n in self.doors) and n not in trial:
                    seen.add(n)
                    todo.append(n)
        for c in list(self.room_of) + list(self.doors):
            if c not in trial and c not in seen: return False
        return True

    def take(self, cells):
        self.block |= set(cells)


def pick(pool, used, salt):
    """同一栋用得最少的那款；并列时按房间打散。"""
    return min(pool, key=lambda a: (used[a], hashlib.md5((salt + a).encode()).hexdigest()))


def densify_room(F, r, used, log):
    key, kind = r["key"], kind_of(r["name"])
    sp = merged_pools(r, kind)
    cells = [c for c, k in F.room_of.items() if k == key]
    xs = sorted({x for x, y in cells}); ys = sorted({y for x, y in cells})
    small_room = len(xs) <= 3 or len(ys) <= 3
    furn = r["furniture"]
    added = 0

    def put(art, x, y, w, base_top=None):
        nonlocal added
        cs = [(x + i, y) for i in range(w)]
        if not F.ok(cs): return False
        F.take(cs)
        furn.append(["f", art, x, y, w, 1])
        used[art] += 1
        added += 1
        if base_top is not None:
            pool = DESK_KITCHEN if kind == "kitchen" else DESK + sp["desk"]
            d = pick(pool, used, key + str(x))
            used[d] += 1
            furn.append(["on", d, art, round(x + w / 2.0, 2), y + 1, base_top])
        return True

    # 1. 后墙一排：上方不是本间地面的格子
    back = sorted([c for c in cells if (c[0], c[1] - 1) not in F.room_of or F.room_of[(c[0], c[1] - 1)] != key], key=lambda c: (c[1], c[0]))
    runs, cur = [], []
    for c in back:
        if cur and (c[1] != cur[-1][1] or c[0] != cur[-1][0] + 1): runs.append(cur); cur = []
        cur.append(c)
    if cur: runs.append(cur)
    cab2 = dict(CAB2)
    if kind == "kitchen": cab2.update(CAB2_KITCHEN)
    if kind == "entry": cab2.update(CAB2_ENTRY)
    cab2.update(sp["cab2"])
    cab3 = dict(CAB3)
    if kind == "living": cab3.update(sp["cab3"])
    tall2 = list(sp["tall2"]) if kind in ("living", "shop", "work", "kitchen", "entry") else []
    for run in runs:
        i = 0
        while i < len(run):
            x, y = run[i]
            if kind in ("bath",):
                break
            if i + 2 < len(run) and kind not in ("shop", "work"):
                a3 = pick(list(cab3), used, key + "3")
                if used[a3] == 0 and put(a3, x, y, 3, cab3[a3]): i += 3; continue   # 三格长柜同一栋每款只用一次
            if tall2 and i + 1 < len(run) and used[pick(tall2, used, key)] == 0:
                if put(pick(tall2, used, key), x, y, 2): i += 2; continue
            a2 = pick(list(cab2), used, key + str(x))
            if i + 1 < len(run) and put(a2, x, y, 2, cab2[a2]): i += 2; continue
            i += 1
    # 2. 墙角盆栽组：每个凸角放一大一小
    corner_done = 0
    for (x, y) in sorted(cells):
        if corner_done >= (1 if small_room else 2) or kind in ("shop",): break
        side = [(x - 1, y) not in F.room_of, (x + 1, y) not in F.room_of]
        vert = [(x, y - 1) not in F.room_of, (x, y + 1) not in F.room_of]
        if any(side) and any(vert):
            big = pick(PLANT_BIG, used, key + "pb")
            if put(big, x, y, 1):
                ny = y + (1 if vert[0] else -1)
                put(pick(PLANT_SMALL, used, key + "ps"), x, ny, 1)
                corner_done += 1
    # 3. 侧墙、底墙：每隔一格放一件小东西；起居、卧室放一盏灯
    has_lamp = any(it[0] in ("f", "on") and any(w in it[1] for w in LAMP_WORDS) for it in furn)
    if kind in ("living", "entry") and not has_lamp:
        for (x, y) in sorted(cells, key=lambda c: (c[1], c[0])):
            if ((x - 1, y) not in F.room_of or (x + 1, y) not in F.room_of) and (x, y - 1) in F.room_of:
                if put(pick(LAMPS + sp["lamps"], used, key + "l"), x, y, 1): break
    if not small_room and kind != "shop":
        pool = {"kitchen": SMALL_KITCHEN, "entry": SMALL_ENTRY, "bath": SMALL_BATH}.get(kind, SMALL) + sp["one"]
        side = [c for c in cells if ((c[0] - 1, c[1]) not in F.room_of or (c[0] + 1, c[1]) not in F.room_of) and c not in back]
        if kind in ("living", "work", "kitchen"):
            for wall_side, test in (("left", lambda c: (c[0] - 1, c[1]) not in F.room_of), ("right", lambda c: (c[0] + 1, c[1]) not in F.room_of)):
                for (x, y) in sorted([c for c in side if test(c)], key=lambda c: c[1]):
                    art = pick([a % wall_side for a in SIDE_PIECES], used, key + wall_side)
                    if put(art, x, y, 1): break
        last = None
        for (x, y) in sorted(side, key=lambda c: (c[0], c[1])):
            if last and last[0] == x and abs(last[1] - y) < 2: continue
            if put(pick(pool, used, key + str((x, y))), x, y, 1): last = (x, y)
        # 底墙只补一件，不排成一排杂物
        bottom = [c for c in cells if (c[0], c[1] + 1) not in F.room_of and c not in side and c not in back]
        for (x, y) in sorted(bottom, key=lambda c: hashlib.md5((key + str(c)).encode()).hexdigest()):
            if put(pick(pool, used, key + "b"), x, y, 1): break
    # 4. 墙上：每间至少一扇窗，挂件补到 2～4 件
    tops = {}
    for x, y in cells: tops[x] = min(tops.get(x, 99), y)
    door_cols = {x for (x, y) in F.doors if y < tops.get(x, -1)}
    spans = []
    for it in furn:
        if it[0] == "w":
            wide_all = [a for v in list(STYLE_POOLS.values()) + list(KIND_POOLS.values()) + list(HOUSE_POOLS.values()) for a in v.get("hang_wide", [])]
            wdt = 1.5 if "window" in it[1] else (2.0 if it[1] in HANG_WIDE or it[1] in wide_all else (0.7 if "lamp_wall" in it[1] else 1.0))
            spans.append((it[2] - wdt / 2, it[2] + wdt / 2))
    def free_at(cx, wdt):
        a, b = cx - wdt / 2 - 0.15, cx + wdt / 2 + 0.15
        if any(int(a) <= dc <= int(b - 0.01) for dc in door_cols): return False
        if int(a) not in tops or int(b - 0.01) not in tops: return False
        if tops[int(a)] != tops[int(b - 0.01)]: return False
        return all(b <= s or a >= e for s, e in spans)
    def hang(art, wdt, rise):
        for cx in sorted({x + 0.5 for x in xs} | {x + 1.0 for x in xs}, key=lambda v: (hashlib.md5((key + art + str(v)).encode()).hexdigest())):
            if free_at(cx, wdt):
                furn.append(["w", art, cx, round(tops[int(cx - 0.01)] - rise, 2)])
                spans.append((cx - wdt / 2, cx + wdt / 2))
                used[art] += 1
                return True
        return False
    if kind not in ("bath",) and not any(it[0] == "w" and "window" in it[1] for it in furn):
        hang("window_glass" if kind in ("kitchen", "shop", "work") else "window_shoji", 1.5, 0.8)
    if kind in ("living", "entry") and not small_room and not any("lamp_wall" in it[1] for it in furn):
        hang(pick(WALL_LAMPS + sp["wall_lamps"], used, key + "wl"), 0.7, 1.0)
    n = sum(1 for it in furn if it[0] == "w" and "window" not in it[1] and "lamp_wall" not in it[1])
    tries = 0
    while n < (3 if not small_room else 2) and tries < 4:
        tries += 1
        wide = n == 0 and not small_room
        art = pick(HANG_WIDE + sp["hang_wide"] if wide else HANG + sp["hang"], used, key + str(n))
        if hang(art, 2.0 if wide else 1.0, 1.1 if wide else 0.9): n += 1
    # 5. 墙裙、地板换色
    if not any(w in r["wall"] for w in NO_WAINSCOT) and (ART / (r["wall"] + ".png")).exists():
        WALL_STYLE_NEEDS.add(r["wall"])
        r["wall"] = r["wall"] + "_ws"
    if r["floor"] in FLOOR_SWAP:
        opts = FLOOR_SWAP_KITCHEN if kind == "kitchen" else (["floor_oldplank"] if kind in ("shop", "work") else FLOOR_SWAP[r["floor"]])
        r["floor"] = opts[int(hashlib.md5(key.encode()).hexdigest(), 16) % len(opts)]
    log.append(f"  {r['name']}（{kind}）+{added} 件")


# ---------------------------------------------------------------- 去重复（2026-11-22 美术变体到了以后）
SWAP_GROUPS = [
    ["f_rubberplant", N + "ni_g_plants_1_1", "f_plant_monstera", "f_plant_moneytree", "f_plant_bamboo"],
    ["f_basket", N + "ni_g_books_2_1", "f_rattan_trunk", "f_cloth_sack", "f_wood_bucket", "f_clutter_paper_bag", "f_clutter_bundle"],
    [NARROW, FU + "narrow_lowcab_glass", FU + "narrow_lowcab_drawers", FU + "narrow_lowcab_open"],
    [FU + "wide_lowcab_drawers", FU + "wide_lowcab_drawers_walnut", FU + "wide_lowcab_drawers_lacquer", FU + "wide_lowcab_drawers_white"],
    [FU + "wide_lowcab_sliding", FU + "wide_lowcab_sliding_bamboo", FU + "wide_lowcab_sliding_lattice", FU + "wide_lowcab_sliding_carved"],
    [FU + "chabudai", FU + "low_table_square", FU + "low_table_drawer", FU + "low_table_fold"],
    [FU + "low_bookshelf", FU + "low_shelf_doors", FU + "step_shelf"],
    [FU + "writing_desk", FU + "desk_hutch", FU + "drafting_table"],
    [FU + "paper_lantern_new", N + "ni_g_lamps_1_1", FU + "lamp_andon"],
    [D + "teapot_cups", D + "teapot_cups_iron", D + "teapot_cups_green"],
    [D + "book_stack", D + "book_stack_tall", D + "book_stack_low"],
    [D + "manuscript", D + "notebook_open", D + "scroll_rolled"],
    [D + "bowl_chopsticks", D + "bento_box", D + "soup_bowl"],
    [D + "table_lamp", D + "lamp_kid", D + "lamp_oil_hand"],
    # 地毯（2026-11-22 主管：村长家同一条纹地毯出现 4 次）：长条、中号、大号各一组
    [FU + "rug_runner_navy", FU + "rug_runner_stripe", N + "ni_g_entry_1_5", IV + "rug_runner_navy_pattern", IV + "rug_runner_redbrown"] + [N + "ni_x17_rug%02d" % i for i in (4, 6, 9, 10, 12)],
    ["f_rug_rect", "f_rug_round", "iv/rug_round_braided", "iv/rug_round_pink_fluffy", "iv/rug_round_blue_stripe"]
        + [N + "ni_x17_rug%02d" % i for i in (1, 2, 3, 5, 7, 8, 11, 13, 14, 15, 16)],
    [FU + "rug_big_floral", FU + "rug_big_kilim"],
    ["f_fridge", IV + "fridge_retro_green", IV + "fridge_small_white"],
    ["f_sink", IV + "sink_stone", IV + "sink_copper"],
    ["bath_washbasin", IV + "washstand_wood_mirror", IV + "washstand_porcelain"],
    ["f_dtable", IV + "dining_table_square", IV + "dining_table_round"],
    ["doormat", IV + "doormat_straw"],
]
SET_GROUPS = [  # 一间屋里整套换（桌边的椅子、围桌的坐垫样式一致）；%s 是朝向
    [FU + "chair_ladder%s", FU + "chair_rattan%s", FU + "chair_roundback%s"],
    ["f_cushion%s", "f_cushion_vermilion%s", "f_cushion_brown%s", "f_cushion_check%s"],
]
def _top_lift(art):
    """变体底座的柜面高度：变体和原件同型号缩放（interior_sample_scale.json），高度照原件。"""
    if art in CAB2: return CAB2[art]
    if "low_table" in art: return 17.25
    if "narrow_lowcab" in art: return TL
    if "desk_" in art or "drafting" in art: return 22.18
    return TL


def variety(h, log):
    items = [(fl, r, it) for fl in h["floors"] for r in fl["rooms"] for it in r["furniture"]]
    used = collections.Counter(it[1] for _, _, it in items if it[0] in ("f", "on", "w", "r"))
    swaps = 0
    for group in SWAP_GROUPS:
        for fl, r, it in items:
            if it[0] not in ("f", "on", "r") or it[1] not in group or used[it[1]] <= 1: continue
            target = min(group, key=lambda a: (used[a], hashlib.md5((r["key"] + a + str(it[2:4])).encode()).hexdigest()))
            if used[target] + 1 > used[it[1]] - 1: continue
            old = it[1]
            used[old] -= 1
            used[target] += 1
            it[1] = target
            swaps += 1
            if it[0] == "f":   # 摆在这件上面的小物：底座名跟着换，垫高按新底座
                for on in r["furniture"]:
                    if on[0] == "on" and on[2] == old and it[2] <= float(on[3]) <= it[2] + it[4] and int(on[4]) == it[3] + it[5]:
                        on[2] = target
                        if len(on) > 5: on[5] = _top_lift(target)
    for group in SET_GROUPS:
        fams = {}
        for fl, r, it in items:
            if it[0] != "f": continue
            for pat in group:
                for d in ("_down", "_up", "_left", "_right", ""):
                    if it[1] == pat % d: fams.setdefault((fl["id"], r["key"]), []).append((it, d))
        rooms_using = collections.Counter()
        if CURRENT_HOUSE[0] in ("hall", "school", "office"): continue   # 公共建筑的成排座椅保持统一（集会所大厅五把梯背椅有测试）
        for k in sorted(fams):
            fam = min(range(len(group)), key=lambda i: (rooms_using[i], hashlib.md5((k[1] + str(i)).encode()).hexdigest()))
            rooms_using[fam] += 1
            for it, d in fams[k]:
                new = group[fam] % d
                if new != it[1] and (ROOT / "assets" / "map_interior" / (new + ".png")).exists():
                    it[1] = new
                    swaps += 1
    log.append(f"  去重复：换了 {swaps} 件")


def fmt(o, ind):
    pad = " " * ind
    if isinstance(o, dict):
        items = [f'{pad}  {json.dumps(k, ensure_ascii=False)}: {fmt(v, ind + 2).lstrip()}' for k, v in o.items()]
        return pad + "{\n" + ",\n".join(items) + "\n" + pad + "}"
    if isinstance(o, list):
        if all(not isinstance(v, (dict, list)) for v in o):
            return pad + "[" + ", ".join(json.dumps(v, ensure_ascii=False) for v in o) + "]"
        return pad + "[\n" + ",\n".join(fmt(v, ind + 2) for v in o) + "\n" + pad + "]"
    return pad + json.dumps(o, ensure_ascii=False)


def _block_end(lines, start):
    """这一户在方案文件里的末行之后那一行：下一户的开头，最后一户就是文件收尾的 }。"""
    nxt = next((i for i in range(start + 1, len(lines)) if lines[i].startswith('  "')), None)
    return nxt if nxt is not None else max(i for i, l in enumerate(lines) if l.rstrip() == "}")


def main(houses, dry):
    text = PLANS.read_text(encoding="utf-8")
    data = json.loads(text)
    lines = text.split("\n")
    only_variety = "--variety" in sys.argv
    for house in houses:
        h = data[house]
        if only_variety:
            CURRENT_HOUSE[0] = house
            log = [house]
            variety(h, log)
            print("\n".join(log))
            start = lines.index(f'  "{house}": {{')
            end = _block_end(lines, start)
            block = f'  "{house}": ' + fmt(h, 2).lstrip() + ("," if lines[end - 1].rstrip().endswith(",") else "")
            lines[start:end] = block.split("\n")
            continue
        used = collections.Counter(it[1] for fl in h["floors"] for r in fl["rooms"] for it in r["furniture"] if it[0] in ("f", "on", "w"))
        log = [house]
        CURRENT_HOUSE[0] = house
        for fl in h["floors"]:
            F = Floor(fl, used)
            log.append(" " + fl["id"])
            for r in fl["rooms"]: densify_room(F, r, used, log)
        variety(h, log)
        print("\n".join(log))
        start = lines.index(f'  "{house}": {{')
        end = _block_end(lines, start)
        block = f'  "{house}": ' + fmt(h, 2).lstrip() + ("," if lines[end - 1].rstrip().endswith(",") else "")
        lines[start:end] = block.split("\n")
    print("需要墙裙版墙纸：", " ".join(sorted(WALL_STYLE_NEEDS)))
    if not dry:
        PLANS.write_text("\n".join(lines), encoding="utf-8", newline="\n")
        json.loads(PLANS.read_text(encoding="utf-8"))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    main(args, "--dry" in sys.argv)
