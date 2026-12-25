# 商店街第二版（2026-11-23）规则表登记脚本（2026-11-24 改为调用通用模块 outdoor_v2.register_decor_rules 并合并第五版补摆）。
# 用法：python -X utf8 tools/art/map_grid/shop_street_v2_rules.py
import copy
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

V2 = OV2.V2_ASSETS
SS = OV2.SS_ASSETS
# 新编号: (照抄的旧编号, 图, 中文名, 改动)
NEW = {
    "v2_iron_lamp": ("iron_lamp_h258", V2 + "iron_lamp.png", "铁路灯（商店街第二版，一屏样张画的）", {}),
    "v2_notice_board": ("notice_board_big_h248", V2 + "notice_board.png", "委托告示板（商店街第二版广场，一屏样张画的）", {}),
    "v2_park_bench": ("park_bench", V2 + "park_bench.png", "木长椅（商店街第二版，一屏样张画的）", {}),
    "v2_tree_sacred": ("tree_sacred", SS + "tree_sacred_shinboku.png", "广场神木（注连绳、木栅，商店街第二版）",
                       {"interact": [], "block": {"rule": "trunk", "left": 20.0, "right": 20.0, "rows": 2}}),
    "v2_tree_round_a": ("tree_camphor_h372", SS + "tree_round_a.png", "圆冠小树甲（商店街第二版）", {}),
    "v2_tree_round_b": ("tree_camphor_h372", SS + "tree_round_b.png", "圆冠小树乙（商店街第二版）", {}),
    "v2_shrub_big": ("shrub_round_h142", V2 + "shrub_big.png", "大灌木（商店街第二版）", {}),
    "v2_shrub_small": ("shrub_round_h142", V2 + "shrub_small.png", "小灌木（商店街第二版）", {}),
    "v2_flower_white": ("tuft_flower_white_h44", V2 + "flower_white.png", "白花丛（商店街第二版）", {}),
    "v2_flower_pot": ("ss_pot_single_a", V2 + "flower_pot.png", "花盆（商店街第二版）", {}),
    "v2_dock": ("ss_lily_pads_a", V2 + "dock.png", "小木码头（商店街第二版，伸在水上）", {"node": "设施", "layer": "摆设", "occlude": "前后"}),
    "ss_fence_bamboo_h": ("ss_fence_picket_h", SS + "fence_bamboo_h.png", "竹篱笆横段（商店街）", {}),
    "ss_fence_bamboo_v": ("ss_fence_picket_v", SS + "fence_bamboo_v.png", "竹篱笆竖段（商店街）", {}),
    "ss_firewood_small": ("ss_crate_stack", SS + "firewood_small.png", "小柴堆（商店街）", {}),
    "ss_sawhorse": ("ss_crate_stack", SS + "sawhorse.png", "锯木架（商店街）", {}),
    "ss_tool_shed": ("ss_crate_stack", SS + "tool_shed.png", "工具棚（商店街）", {}),
    "ss_workbench_out": ("ss_crate_stack", SS + "workbench_out.png", "户外工作台（商店街）", {}),
    "v2_tree_willow": ("tree_willow_h397", SS + "tree_willow.png", "柳树（商店街第二版，照新画风重画）", {"block": {"rule": "trunk", "left": 8.0, "right": 3.0, "rows": 1}}),
    # 2026-11-23 第五版公园和公共设施
    "park_sign": ("v2_notice_board", SS + "park_sign.png", "公园名牌（图案，不写字）", {"interact": []}),
    "park_swing_frame": ("v2_notice_board", SS + "park_swing_frame.png", "秋千框架（座位是另外两张图，挂在横梁挂点上）", {"interact": []}),
    "park_slide": ("ss_crate_stack", SS + "park_slide.png", "滑梯", {"block": {"rule": "pillars", "spans": [[-24.0, -6.0], [10.0, 16.0]]}}),
    "park_seesaw_base": ("ss_crate_stack", SS + "park_seesaw_base.png", "跷跷板支座（板子另一张图）", {}),
    "park_sandbox": ("v2_notice_board", SS + "park_sandbox.png", "沙坑", {"interact": []}),
    "drinking_fountain": ("v2_flower_pot", SS + "drinking_fountain.png", "饮水台（水另一张图）", {}),
    "trash_bin": ("v2_flower_pot", SS + "trash_bin.png", "垃圾桶", {}),
    "park_pavilion": ("ss_tool_shed", SS + "park_pavilion.png", "公园凉亭", {}),
    "park_toilet": ("ss_tool_shed", SS + "park_toilet.png", "公园小公厕", {}),
    "clock_post": ("v2_iron_lamp", SS + "clock_post.png", "广场时钟柱（时针分针另外两张图）", {}),
    "mailbox": ("v2_flower_pot", SS + "mailbox.png", "红色邮筒", {}),
    "sign_stand_hall": ("v2_flower_pot", SS + "sign_stand_hall.png", "集会所招牌立架", {}),
    "sign_stand_restaurant": ("v2_flower_pot", SS + "sign_stand_restaurant.png", "餐馆招牌立架", {}),
    "sign_stand_grocery": ("v2_flower_pot", SS + "sign_stand_grocery.png", "杂货店招牌立架", {}),
    "sign_stand_bugshop": ("v2_flower_pot", SS + "sign_stand_bugshop.png", "斗虫用品店招牌立架", {}),
    "sign_stand_carpenter": ("v2_flower_pot", SS + "sign_stand_carpenter.png", "木工坊招牌立架", {}),
    "sign_stand_museum": ("v2_flower_pot", SS + "sign_stand_museum.png", "博物馆招牌立架", {}),
    "sign_stand_repair": ("v2_flower_pot", SS + "sign_stand_repair.png", "维修铺招牌立架", {}),
    # 2026-11-24 第五版补摆
    "park_play_fence": ("ss_fence_picket_h", SS + "park_play_fence.png", "游乐区矮栅栏", {}),
    "sign_stand_smithy": ("v2_flower_pot", SS + "sign_stand_smithy.png", "铁匠铺招牌立架", {}),
    "banner_pole": ("v2_iron_lamp", SS + "banner_pole.png", "店铺幡的旗杆（旗布作为动件挂在杆上）", {"interact": []}),
    "street_tree_dogwood": ("v2_tree_round_a", SS + "street_tree_dogwood.png", "行道树（花水木，带石砌树池）", {}),
    "vending_machine": ("v2_iron_lamp", SS + "vending_machine.png", "自动售货机", {"interact": []}),
    "village_map_board": ("v2_notice_board", SS + "village_map_board.png", "村内导览地图牌", {"interact": []}),
    "bike_rack": ("v2_notice_board", SS + "bike_rack.png", "自行车停放架", {"interact": []}),
    "fire_bucket_rack": ("v2_flower_pot", SS + "fire_bucket_rack.png", "防火水桶架", {}),
    "village_well": ("v2_notice_board", SS + "village_well.png", "水井", {"interact": [], "occlude": "前后·变淡"}),
    "stone_trough": ("v2_flower_pot", SS + "stone_trough.png", "石水槽（水流作为动件挂在管口）", {}),
    "hedge_trim_l": ("v2_shrub_small", SS + "hedge_trim_l.png", "修剪绿篱左端", {}),
    "hedge_trim_m": ("v2_shrub_small", SS + "hedge_trim_m.png", "修剪绿篱中段", {}),
    "hedge_trim_r": ("v2_shrub_small", SS + "hedge_trim_r.png", "修剪绿篱右端", {}),
    "flowerbed_stone": ("v2_notice_board", SS + "flowerbed_stone.png", "石边花坛", {"interact": []}),
    "jizo_shrine": ("v2_flower_pot", SS + "jizo_shrine.png", "地藏小祠", {}),
}
UNUSED = ["iron_lamp_h258", "notice_board_big_h248", "ss_barrel_pair", "ss_bed_daikon", "ss_bench_log", "ss_boulder_flat", "ss_boulder_mid", "ss_cage_rack", "ss_cafe_parasol_set", "ss_tea_row_v", "ss_veg_crates"] + ["ss_cattail", "ss_clothesline_a", "ss_forest_hinoki_big", "ss_forest_hinoki_small", "ss_forest_ume_small", "ss_futon_rack", "ss_grass_dark_a", "ss_grass_dark_b", "ss_grass_dark_c", "ss_hedge_h_l3", "ss_hedge_h_l6", "ss_iris_water", "ss_kaki_rack", "ss_ledge_end_l_soft", "ss_ledge_end_r_soft", "ss_ledge_stairs_soft", "ss_ledge_straight_loop", "ss_lily_pads_c", "ss_meadow_cosmos", "ss_meadow_daisy", "ss_meadow_lily", "ss_meadow_susuki", "ss_menu_board_pic", "ss_mooring_posts", "ss_net_rack", "ss_net_stand", "ss_ore_crates", "ss_pebbles_a", "ss_pebbles_b", "ss_planter_long_brick", "ss_planter_stone_round", "ss_pond_stones_a", "ss_pot_single_a", "ss_pot_single_b", "ss_pot_single_c", "ss_produce_stand", "ss_rod_rack", "ss_rowboat_sand", "ss_sand_pebble_edge", "ss_shell_bits", "ss_shrub_boxwood", "ss_shrub_camellia", "ss_shrub_gardenia", "ss_shrub_hagi", "ss_shrub_nandina", "ss_stele", "ss_stepping_stones", "ss_tool_rack", "ss_tuft_clover", "ss_tuft_flowers_white", "ss_tuft_flowers_yellow", "ss_tuft_violet", "ss_watering_set", "ss_wheelbarrow"]
CELLS = {"banner_pole": [0, 0, 1, 1], "bike_rack": [0, 0, 1, 1], "clock_post": [0, 0, 1, 1], "drinking_fountain": [0, 0, 1, 1], "fire_bucket_rack": [0, 0, 1, 1], "flowerbed_stone": [0, 0, 1, 1], "hedge_trim_l": [0, 0, 1, 1], "hedge_trim_m": [0, 0, 1, 1], "hedge_trim_r": [0, 0, 1, 1], "jizo_shrine": [0, 0, 1, 1], "mailbox": [0, 0, 1, 1], "park_pavilion": [-1, -1, 3, 2], "park_play_fence": [0, 0, 1, 1], "park_sandbox": [-1, 0, 3, 1], "park_seesaw_base": [0, 0, 1, 1], "park_sign": [0, 0, 1, 1], "park_slide": [-1, 0, 3, 1], "park_swing_frame": [-1, 0, 3, 1], "park_toilet": [0, 0, 1, 1], "sign_stand_bugshop": [0, 0, 1, 1], "sign_stand_carpenter": [0, 0, 1, 1], "sign_stand_grocery": [0, 0, 1, 1], "sign_stand_hall": [0, 0, 1, 1], "sign_stand_museum": [0, 0, 1, 1], "sign_stand_repair": [0, 0, 1, 1], "sign_stand_restaurant": [0, 0, 1, 1], "sign_stand_smithy": [0, 0, 1, 1], "stone_trough": [0, 0, 1, 1], "street_tree_dogwood": [0, 0, 1, 1], "trash_bin": [0, 0, 1, 1], "vending_machine": [0, 0, 1, 1], "village_map_board": [0, 0, 1, 1], "village_well": [0, 0, 1, 1], "ss_fence_bamboo_h": [-1, 0, 3, 1], "ss_fence_bamboo_v": [0, 0, 1, 1], "ss_firewood_small": [0, 0, 1, 1], "ss_sawhorse": [0, 0, 1, 1], "ss_tea_row_v": [0, -1, 1, 2], "ss_tool_shed": [0, -1, 1, 2], "ss_workbench_out": [0, 0, 1, 1], "v2_dock": None, "v2_flower_pot": [0, 0, 1, 1], "v2_flower_white": None, "v2_iron_lamp": [0, 0, 1, 1], "v2_notice_board": [-1, 0, 3, 1], "v2_park_bench": [0, 0, 1, 1], "v2_shrub_big": [0, 0, 1, 1], "v2_shrub_small": [0, 0, 1, 1], "v2_tree_round_a": [0, 0, 1, 1], "v2_tree_round_b": [0, 0, 1, 1], "v2_tree_sacred": [-1, -1, 3, 2]}


def _migrate_interact(kinds):
    if "notice_board_big_h248" in kinds:
        kinds["v2_notice_board"]["interact"] = copy.deepcopy(kinds["notice_board_big_h248"].get("interact", []))
    if "park_bench" in kinds:
        new_it = []
        for it in kinds["park_bench"].get("interact", []):
            if "shop_street" in it.get("maps", []):
                it["maps"] = [m for m in it["maps"] if m != "shop_street"]
                n = copy.deepcopy(it)
                n["maps"] = ["shop_street"]
                new_it.append(n)
        if new_it:
            kinds["v2_park_bench"]["interact"] = new_it
        else:
            for it in kinds["v2_park_bench"].get("interact", []):
                it["maps"] = ["shop_street"]


def main():
    OV2.register_decor_rules(
        NEW, UNUSED, CELLS,
        note_prefix="商店街第二版（2026-11-23）",
        interact_migrator=_migrate_interact,
    )


if __name__ == "__main__":
    main()
