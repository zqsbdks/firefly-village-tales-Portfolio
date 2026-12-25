"""室内漏项补摆（2026-11-22 主管查漏：11-22 画的室内素材约 185 种、11-21 遗留家具和收边件从没摆进任何一栋）。
按每栋住户的行业和人设（docs/design_source/npc_v4_1/人设修订_V4.2.md）把这些件摆进 interior_sample_plans.json，不缩房间、按比例尺原尺寸。
放法（ASSIGN 每行：图名、户、房间名里的字、放法、宽、深/高、附加）：
- B 靠后墙落地（宽 × 深格）；S 靠侧墙（图名里 %s 换成 left/right，按墙选）；A 屋里任意空处；
- W 挂墙（宽、离墙顶的高度）；P 吊灯（挂在后墙前面，不挡路）；
- O 台面小物：换掉这间里已有的一件台面小物（垫高照旧），没有就先靠墙放一个矮柜再摆上去；
- R 地毯、地垫（不挡路）：放在这间中间，门垫类放在门里一格；
- X 换件：这间里图名含附加字样的那件换成新图（脚底位置不变，占地按新图）。
放不下时可以撤掉同位置上一轮加密时放的通用填充件（矮柜、篮子、小盆栽、杂物这类，见 FILLER），每次都检查全屋走得到、不压门口和点位（同 interior_densify.Floor）。
用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/interior_fill_missing.py [--dry]
"""
import collections
import hashlib
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import interior_densify as Dn  # noqa: E402

IV, FU, EX = "iv/", "extra/furniture/", "extra/"

ASSIGN = [
    # ---- 灯
    (FU + "lamp_pendant_wa", "kuze", "围炉间", "P", 1.0, 0), (FU + "lamp_pendant_wa", "saegusa", "围炉间", "P", 1.0, 0),
    (FU + "lamp_pendant_wa", "asakura", "客间", "P", 1.0, 0),
    (FU + "lamp_pendant_brass", "mayor", "洋式客厅", "P", 1.0, 0), (FU + "lamp_pendant_brass", "kashiwagi", "客厅", "P", 1.0, 0),
    (EX + "desk/lamp_work_arm", "carpenter", "木工间", "O", 0, 0), (EX + "desk/lamp_work_arm", "repair", "修理间", "O", 0, 0),
    (EX + "desk/lamp_work_arm", "smithy", "锻造间", "O", 0, 0),
    (IV + "lamp_banker_green", "kashiwagi", "书房", "O", 0, 0), (IV + "lamp_banker_green", "mayor", "书房", "O", 0, 0),
    (IV + "lamp_magnifier", "clinic", "诊察室", "O", 0, 0), (IV + "lamp_magnifier", "research", "研究室", "O", 0, 0),
    (IV + "lamp_shrine_light", "shrine_office", "授与所", "B", 1, 1), (IV + "lamp_shrine_light", "kuze", "围炉间", "B", 1, 1),
    (IV + "lamp_wall_ship", "boat", "船坞工作间", "W", 0.8, 1.0), (IV + "lamp_wall_ship", "hamano", "土间", "W", 0.8, 1.0),
    (IV + "lantern_round_paper", "restaurant", "餐厅", "P", 1.0, 0), (IV + "lantern_round_paper", "asakura", "玄关", "P", 1.0, 0),
    (IV + "lamp_fish_pendant", "hamano", "厨房餐区", "P", 1.0, 0), (IV + "lamp_fish_pendant", "boat", "起居兼厨房", "P", 1.0, 0),
    (IV + "lamp_pendant_milkglass", "clinic", "候诊室", "P", 1.0, 0), (IV + "lamp_pendant_milkglass", "takahashi", "客厅", "P", 1.0, 0),
    (IV + "lamp_pendant_enamel", "smithy", "锻造间", "P", 1.0, 0), (IV + "lamp_pendant_enamel", "repair", "修理间", "P", 1.0, 0),
    (IV + "lamp_pendant_enamel", "carpenter", "木工间", "P", 1.0, 0),
    (IV + "lamp_tube_ceiling", "school", "教室", "P", 2.0, 0), (IV + "lamp_tube_ceiling", "office", "办事大厅", "P", 2.0, 0),
    (IV + "lamp_stone_lantern_small", "onsen_bath", "大堂", "B", 1, 1), (IV + "lamp_stone_lantern_small", "kuze", "土间", "B", 1, 1),
    (IV + "lamp_pendant_washi_square", "dyework", "小起居间", "P", 1.0, 0), (IV + "lamp_pendant_washi_square", "asakura", "兄妹茶棋角", "P", 1.0, 0),
    (IV + "lanterns_pair_floor", "shrine_office", "授与所", "B", 1, 1), (IV + "lanterns_pair_floor", "onsen_bath", "大堂", "B", 1, 1),
    (IV + "sign_neon_bug", "bug_shop", "店面", "W", 2.0, 1.2),
    (IV + "milk_fridge", "ranch", "直售间", "B", 1, 1), (IV + "milk_fridge", "grocery", "店面", "B", 1, 1),
    (IV + "game_console_tv", "shared", "悠真房间", "B", 2, 1), (IV + "game_console_tv", "grocery", "叶太房间", "B", 2, 1),
    (IV + "lamp_floor_fringe", "kashiwagi", "客厅", "B", 1, 1), (IV + "lamp_floor_fringe", "mayor", "洋式客厅", "B", 1, 1),
    (IV + "lamp_floor_branch", "forester", "大开间", "B", 1, 1), (IV + "lamp_floor_branch", "kuno", "起居间", "B", 1, 1),
    (IV + "tv_crt_small", "nomura", "客厅", "B", 2, 1), (IV + "tv_crt_small", "saegusa", "围炉间", "B", 2, 1),
    (IV + "stockpot_stove", "restaurant", "后厨", "B", 2, 1),
    (IV + "kotatsu_quilt", "grocery", "茶之间", "A", 2, 1), (IV + "kotatsu_quilt", "katayama", "起居兼牌棋室", "A", 2, 1),
    (IV + "stove_cast_iron", "forester", "大开间", "B", 2, 1), (IV + "stove_cast_iron", "ranch", "客厅", "B", 2, 1),
    (IV + "string_lights_star", "dyework", "杏的房间", "W", 3.0, 1.3), (IV + "string_lights_star", "takahashi", "由纪房间", "W", 3.0, 1.3),
    (IV + "lantern_string_shop", "restaurant", "餐厅", "W", 3.0, 1.4), (IV + "lantern_string_shop", "grocery", "店面", "W", 3.0, 1.4),
    (IV + "fridge_drinks_display", "grocery", "店面", "B", 2, 1),
    (IV + "fireplace_brick", "kashiwagi", "客厅", "B", 3, 1), (IV + "fireplace_brick", "mayor", "洋式客厅", "B", 3, 1),
    # ---- 灶：和式人家换土灶、围炉里，洋式人家换瓦斯炉，餐馆换商用四口灶
    (IV + "kamado_single", "kuze", "厨房", "X", 2, 1, "f_kamado"), (IV + "kamado_single", "saegusa", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "kamado_single", "katayama", "厨房", "X", 2, 1, "f_kamado"), (IV + "kamado_single", "hamano", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "kamado_single", "boat", "起居兼厨房", "X", 2, 1, "f_kamado"),
    (IV + "gas_stove_two", "takahashi", "厨房", "X", 2, 1, "f_kamado"), (IV + "gas_stove_two", "nomura", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "gas_stove_two", "kashiwagi", "厨房", "X", 2, 1, "f_kamado"), (IV + "gas_stove_two", "shared", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "gas_stove_two", "research", "厨房", "X", 2, 1, "f_kamado"), (IV + "gas_stove_two", "clinic", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "gas_stove_two", "mayor", "厨房", "X", 2, 1, "f_kamado"),
    (IV + "irori_hook", "kuze", "围炉间", "X", 2, 2, "f_irori"),
    (IV + "stove_commercial_four", "restaurant", "后厨", "B", 3, 1),
    # ---- 和风家具、摆设
    (FU + "magazine_rack_slant", "post", "柜台大厅", "B", 2, 1), (FU + "magazine_rack_slant", "clinic", "候诊室", "B", 2, 1),
    (FU + "desk_fumizukue", "asakura", "正臣卧室", "B", 2, 1), (FU + "desk_fumizukue", "kuze", "守一卧室", "B", 2, 1),
    ("f_plant_corner_three", "office", "办事大厅", "B", 2, 1), ("f_plant_corner_three", "clinic", "候诊室", "B", 2, 1),
    (IV + "chair_zaisu_down", "asakura", "兄妹茶棋角", "B", 1, 1), (IV + "chair_zaisu_down", "kuze", "围炉间", "B", 1, 1),
    (IV + "ikebana_spring", "asakura", "客间", "O", 0, 0), (IV + "ikebana_summer", "shrine_office", "事务室", "O", 0, 0),
    (IV + "ikebana_autumn", "dyework", "店面", "O", 0, 0), (IV + "ikebana_winter", "kuze", "守一卧室", "O", 0, 0),
    (IV + "shogi_piece_box", "asakura", "兄妹茶棋角", "O", 0, 0), (IV + "shogi_piece_box", "katayama", "起居兼牌棋室", "O", 0, 0),
    (IV + "noren_room", "saegusa", "土间", "W", 1.0, 1.0), (IV + "noren_room", "kuze", "厨房", "W", 1.0, 1.0),
    (IV + "bamboo_blind_half", "kuze", "围炉间", "W", 1.5, 1.0), (IV + "bamboo_blind_half", "saegusa", "围炉间", "W", 1.5, 1.0),
    (IV + "kamidana", "hamano", "起居间", "W", 2.0, 1.3), (IV + "kamidana", "boat", "起居兼厨房", "W", 2.0, 1.3),
    (IV + "screen_byobu", "asakura", "客间", "B", 3, 1),
    # ---- 洋风家具
    (IV + "chair_office_padded_down", "office", "村长办公室", "B", 1, 1), (IV + "chair_office_padded_down", "research", "资料室", "B", 1, 1),
    (IV + "sofa_fabric_2_down", "nomura", "客厅", "B", 2, 1), (IV + "sofa_fabric_2_down", "takahashi", "客厅", "B", 2, 1),
    (IV + "armchair_leather_down", "kashiwagi", "书房", "B", 2, 1), (IV + "armchair_leather_down", "mayor", "洋式客厅", "B", 2, 1),
    (IV + "armchair_rattan_down", "forester", "大开间", "B", 2, 1), (IV + "armchair_rattan_down", "clinic", "家用客厅", "B", 2, 1),
    (IV + "rocking_chair_down", "mayor", "洋式客厅", "B", 2, 1), (IV + "rocking_chair_down", "ranch", "客厅", "B", 2, 1),
    (IV + "mirror_oval_carved", "mayor", "夫妻卧室", "W", 1.0, 1.0), (IV + "mirror_oval_carved", "kashiwagi", "夫妻卧室", "W", 1.0, 1.0),
    (IV + "wall_shelf_frames", "nomura", "客厅", "W", 2.0, 1.1), (IV + "wall_shelf_frames", "takahashi", "客厅", "W", 2.0, 1.1),
    (IV + "coffee_table_glass_round", "kashiwagi", "客厅", "A", 2, 1), (IV + "coffee_table_rect", "nomura", "客厅", "A", 2, 1),
    (IV + "painting_still_life", "mayor", "洋式客厅", "W", 2.0, 1.1), (IV + "painting_still_life", "clinic", "家用客厅", "W", 2.0, 1.1),
    (IV + "curtains_floor", "kashiwagi", "夫妻卧室", "W", 2.0, 1.0), (IV + "curtains_floor", "takahashi", "由纪房间", "W", 2.0, 1.0),
    (IV + "desk_big_double", "office", "村长办公室", "B", 3, 1), (IV + "desk_big_double", "research", "研究室", "B", 3, 1),
    (IV + "painting_lake_big", "kashiwagi", "客厅", "W", 3.0, 1.2), (IV + "painting_lake_big", "office", "办事大厅", "W", 3.0, 1.2),
    (IV + "piano_upright", "clinic", "家用客厅", "B", 3, 1),   # 柏木家客厅原有一台钢琴，不重复
    (IV + "rug_persian_big", "mayor", "洋式客厅", "R", 0, 0), (IV + "rug_persian_big", "kashiwagi", "书房", "R", 0, 0),
    # ---- 孩子、年轻人的房间
    (IV + "chair_swivel_down", "repair", "修理间", "B", 1, 1), (IV + "chair_swivel_down", "shared", "怜司房间", "B", 1, 1),
    (IV + "soccer_ball", "grocery", "叶太房间", "B", 1, 1), (IV + "soccer_ball", "restaurant", "悠的房间", "B", 1, 1),
    (IV + "shell_hanging", "hamano", "小凪房间", "W", 1.0, 1.0),
    (IV + "schoolbag_hook", "grocery", "叶太房间", "W", 1.0, 0.9), (IV + "schoolbag_hook", "kashiwagi", "铃的房间", "W", 1.0, 0.9),
    (IV + "vanity_small", "grocery", "莉央房间", "B", 1, 1), (IV + "vanity_small", "dyework", "杏的房间", "B", 1, 1),
    (IV + "poster_band", "grocery", "晴人房间", "W", 1.0, 1.0), (IV + "poster_band", "restaurant", "悠的房间", "W", 1.0, 1.0),
    (IV + "corkboard_photos", "grocery", "莉央房间", "W", 2.0, 1.1), (IV + "corkboard_photos", "research", "律的卧室", "W", 2.0, 1.1),
    (IV + "bunting_flags", "kashiwagi", "铃的房间", "W", 3.0, 1.4), (IV + "bunting_flags", "nomura", "桃的房间", "W", 3.0, 1.4),
    (IV + "desk_study_shelf", "nomura", "桃的房间", "B", 2, 1), (IV + "desk_study_shelf", "kashiwagi", "铃的房间", "B", 2, 1),
    # ---- 厨房、浴室、玄关
    (IV + "firewood_pile", "forester", "玄关工作间", "B", 1, 1), (IV + "firewood_pile", "saegusa", "土间", "B", 1, 1),
    (IV + "knife_strip_ladles", "restaurant", "后厨", "W", 1.5, 1.0), (IV + "knife_strip_ladles", "kashiwagi", "厨房", "W", 1.5, 1.0),
    (IV + "dried_goods_string", "kuze", "土间", "W", 1.0, 1.0), (IV + "dried_goods_string", "saegusa", "厨房", "W", 1.0, 1.0),
    (IV + "fridge_small_white", "shared", "厨房", "B", 1, 1), (IV + "fridge_small_white", "research", "厨房", "B", 1, 1),
    (IV + "fridge_retro_green", "nomura", "厨房", "B", 1, 1), (IV + "fridge_retro_green", "takahashi", "厨房", "B", 1, 1),
    (IV + "pot_rack_copper", "restaurant", "后厨", "W", 2.0, 1.1), (IV + "pot_rack_copper", "mayor", "厨房", "W", 2.0, 1.1),
    (IV + "kitchen_wallcab_bamboo", "dyework", "厨房兼餐厅", "W", 2.0, 1.2), (IV + "kitchen_wallcab_bamboo", "clinic", "侧屋厨房", "W", 2.0, 1.2),
    (IV + "sink_stone", "kuze", "厨房", "X", 2, 1, "f_sink"), (IV + "sink_copper", "restaurant", "后厨", "B", 2, 1),
    (IV + "counter_cutting_board", "hall", "茶水厨房", "B", 2, 1), (IV + "counter_cutting_board", "shrine_office", "茶水厨房", "B", 2, 1),
    (IV + "dining_table_square", "research", "厨房", "X", 2, 1, "f_dtable"), (IV + "dining_table_round", "takahashi", "厨房", "X", 2, 1, "f_dtable"),
    (IV + "table_check_cloth", "dyework", "厨房", "X", 2, 1, "f_dtable"),
    (IV + "toothbrush_cup_soap", "nomura", "洗手间", "O", 0, 0), (IV + "toothbrush_cup_soap", "kashiwagi", "洗手间", "O", 0, 0),
    (IV + "pothos_hanging", "kashiwagi", "洗手间", "W", 1.0, 1.0), (IV + "pothos_hanging", "research", "洗手间", "W", 1.0, 1.0),
    (IV + "toilet_squat_wood", "kuze", "洗手间", "X", 1, 1, "bath_toilet"), (IV + "toilet_squat_wood", "saegusa", "洗手间", "X", 1, 1, "bath_toilet"),
    (IV + "mirror_cabinet_small", "nomura", "洗手间", "W", 1.0, 1.0), (IV + "mirror_cabinet_small", "takahashi", "洗手间", "W", 1.0, 1.0),
    (IV + "bath_mat_stripe", "boat", "浴室", "R", 0, 0), (IV + "bath_mat_stripe", "forester", "浴室", "R", 0, 0),
    (IV + "washstand_wood_mirror", "forester", "浴室", "B", 1, 1), (IV + "washstand_porcelain", "kashiwagi", "洗手间", "B", 1, 1),
    (IV + "bathtub_wood_home", "hamano", "浴室", "B", 2, 1), (IV + "bathtub_wood_home", "carpenter", "浴室", "B", 2, 1),
    (IV + "shower_curtain", "nomura", "洗手间", "W", 2.0, 1.0),
    (IV + "towel_rack_side_%s", "carpenter", "浴室", "S", 1, 1), (IV + "towel_rack_side_%s", "hamano", "浴室", "S", 1, 1),
    (IV + "key_board", "shared", "玄关", "W", 0.8, 0.9), (IV + "key_board", "nomura", "玄关", "W", 0.8, 0.9),
    (IV + "mailbox_inside", "takahashi", "玄关", "W", 0.8, 0.9), (IV + "mailbox_inside", "kashiwagi", "门厅", "W", 0.8, 0.9),
    (IV + "geta_zori_row", "asakura", "玄关", "B", 2, 1), (IV + "geta_zori_row", "kuze", "土间", "B", 2, 1),
    (IV + "doormat_straw", "saegusa", "玄关走廊", "R", 0, 0), (IV + "doormat_straw", "kuze", "土间", "R", 0, 0),
    (IV + "coat_hooks_clothes", "mayor", "门厅", "W", 1.5, 1.0), (IV + "coat_hooks_clothes", "kashiwagi", "门厅", "W", 1.5, 1.0),
    (IV + "genkan_step", "asakura", "玄关", "B", 3, 1),
    (IV + "rug_runner_navy_pattern", "kashiwagi", "走廊", "R", 0, 0), (IV + "rug_runner_navy_pattern", "takahashi", "玄关走廊", "R", 0, 0),
    # ---- 店面、行业
    (IV + "stamp_frame", "post", "柜台大厅", "W", 1.0, 1.0),
    (IV + "egg_tray_rack", "ranch", "直售间", "B", 1, 1), (IV + "newspaper_rack", "grocery", "店面", "B", 1, 1), (IV + "newspaper_rack", "post", "柜台大厅", "B", 1, 1),
    (IV + "noren_shop", "restaurant", "餐厅", "W", 1.5, 1.0), (IV + "noren_shop", "dyework", "店面", "W", 1.5, 1.0),
    (IV + "bug_arena_mini", "bug_shop", "店面", "B", 2, 1), (IV + "bug_cage_shelf", "bug_shop", "店面", "B", 2, 1),
    (IV + "feed_jar_shelf", "bug_shop", "饲养间", "B", 2, 1),
    (IV + "parcel_scale_pile", "post", "分拣室", "B", 2, 1),
    (IV + "kimono_display", "dyework", "店面", "B", 2, 1), (IV + "chair_samples_row", "carpenter", "店面", "B", 3, 1),
    (IV + "farm_tool_wall", "ranch", "分拣间", "W", 3.0, 1.2),
    (IV + "counter_glass_case", "smithy", "店面", "B", 4, 1), (IV + "counter_glass_case", "repair", "店面", "B", 4, 1),
    (IV + "shelf_store_side_%s", "grocery", "店面", "S", 1, 1), (IV + "shelf_store_side_%s", "repair", "店面", "S", 1, 1),
    (IV + "bellows", "smithy", "锻造间", "B", 2, 1),
    (IV + "tool_board_saws", "carpenter", "木工间", "W", 2.0, 1.1), (IV + "color_swatch_wall", "carpenter", "店面", "W", 2.0, 1.1),
    (IV + "color_swatch_wall", "dyework", "染场", "W", 2.0, 1.1),
    (IV + "puppet_hanging_rack", "katayama", "纸戏道具间", "W", 2.0, 1.1), (IV + "kamishibai_stage_box", "katayama", "纸戏道具间", "B", 2, 1),
    (IV + "spinning_wheel", "dyework", "染场", "B", 2, 1), (IV + "dye_vat_blue", "dyework", "染场", "B", 2, 1),
    (IV + "loom", "dyework", "小起居间", "B", 3, 1), (IV + "cloth_drying_poles", "dyework", "店面", "B", 3, 1),
    (IV + "ship_model_stand", "boat", "起居兼厨房", "B", 2, 1), (IV + "chart_table_compass", "boat", "船坞工作间", "B", 2, 1),
    (IV + "oars_lean", "boat", "船坞工作间", "B", 1, 1), (IV + "oars_lean", "hamano", "土间", "B", 1, 1),
    (IV + "parts_drawer_wall", "repair", "修理间", "B", 2, 1), (IV + "planing_bench", "carpenter", "木工间", "B", 3, 1),
    # ---- 神社、祭司
    (IV + "sanbo_tray", "shrine_office", "授与所", "O", 0, 0), (IV + "sanbo_tray", "kuze", "围炉间", "O", 0, 0),
    (IV + "omikuji_box", "shrine_office", "授与所", "O", 0, 0),
    (IV + "gohei_stand", "shrine_office", "事务室", "B", 1, 1), (IV + "gohei_stand", "kuze", "围炉间", "B", 1, 1),
    (IV + "kagura_bells_rack", "shrine_office", "事务室", "W", 1.0, 1.0), (IV + "kagura_bells_rack", "asakura", "千夏房间", "W", 1.0, 1.0),
    (IV + "taiko_small", "shrine_office", "授与所", "B", 1, 1), (IV + "broom_rack", "shrine_office", "休息间", "B", 1, 1),
    (IV + "broom_rack", "kuze", "土间", "B", 1, 1),
    (IV + "festival_masks_wall", "shrine_office", "事务室", "W", 2.0, 1.1), (IV + "festival_masks_wall", "katayama", "纸戏道具间", "W", 2.0, 1.1),
    (IV + "ledger_desk_wa", "shrine_office", "事务室", "B", 2, 1), (IV + "sake_barrels_offering", "shrine_office", "授与所", "B", 2, 1),
    (IV + "shimenawa_wall", "kuze", "围炉间", "W", 3.0, 1.4), (IV + "omamori_display", "shrine_office", "授与所", "B", 4, 1),
    # ---- 牧场
    (IV + "animal_carvings", "ranch", "客厅", "O", 0, 0), (IV + "knit_throw", "ranch", "客厅", "B", 1, 1),
    (IV + "hay_bale", "ranch", "分拣间", "B", 1, 1), (IV + "cowbell_hook", "ranch", "直售间", "W", 1.0, 1.0),
    (IV + "milk_cans", "ranch", "直售间", "B", 1, 1), (IV + "butter_churn", "ranch", "厨房", "B", 1, 1),
    (IV + "saddle_rack", "ranch", "分拣间", "B", 1, 1), (IV + "honey_jar_shelf", "ranch", "直售间", "B", 1, 1),
    (IV + "egg_grading_table", "ranch", "分拣间", "B", 2, 1), (IV + "painting_ranch", "ranch", "客厅", "W", 2.0, 1.1),
    (IV + "cheese_aging_rack", "ranch", "分拣间", "B", 2, 1),
    # ---- 渔家
    (IV + "shell_box", "hamano", "小凪房间", "O", 0, 0), (IV + "fish_creel", "hamano", "土间", "B", 1, 1),
    (IV + "diving_mask_harpoon", "hamano", "凑的房间", "W", 1.0, 1.0),
    (IV + "ship_wheel_wall", "boat", "起居兼厨房", "W", 1.2, 1.1), (IV + "ship_wheel_wall", "hamano", "起居间", "W", 1.2, 1.1),
    (IV + "floats_string", "boat", "船坞工作间", "W", 2.0, 1.2), (IV + "gyotaku", "hamano", "起居间", "W", 2.0, 1.1),
    (IV + "fish_drying_rack", "hamano", "土间", "B", 2, 1), (IV + "fishing_rod_rack", "hamano", "土间", "B", 1, 1),
    (IV + "fishing_net_wall", "hamano", "土间", "B", 3, 1),
    # 床不换：村民的床有躺卧数据（换了会没床），新床放在没人睡的地方：客间的客用被褥、诊所处置室的病床
    (IV + "futon_patchwork", "asakura", "客间", "A", 2, 3),
    # ---- 研究、学校、公所、餐馆、诊所
    (IV + "reading_chair_down", "office", "资料阅览室", "B", 1, 1), (IV + "reading_chair_down", "school", "资料阅览室", "B", 1, 1),
    (IV + "test_tubes_flask", "research", "研究室", "O", 0, 0),
    (IV + "weather_instrument_box", "kuno", "工作间", "B", 1, 1), (IV + "weather_instrument_box", "research", "资料室", "B", 1, 1),
    (IV + "map_tube_rack", "kuno", "工作间", "B", 1, 1), (IV + "map_tube_rack", "office", "资料阅览室", "B", 1, 1),
    (IV + "telescope", "research", "律的卧室", "B", 1, 1), (IV + "telescope", "kuno", "起居间", "B", 1, 1),
    (IV + "blackboard_stand", "research", "研究室", "B", 2, 1), (IV + "blackboard_stand", "school", "教员室", "B", 2, 1),
    (IV + "reading_table_long", "office", "资料阅览室", "A", 3, 1), (IV + "reading_table_long", "school", "资料阅览室", "A", 3, 1),
    (IV + "dish_cart", "restaurant", "餐厅", "B", 2, 1), (IV + "table_two_small", "restaurant", "餐厅", "A", 2, 1),
    (IV + "menu_board_pictures", "restaurant", "餐厅", "W", 2.0, 1.1), (IV + "bottle_rack", "restaurant", "餐厅", "B", 2, 1),
    (IV + "rice_bags_oil_cans", "restaurant", "储藏", "B", 2, 1), (IV + "steel_worktable", "hall", "茶水厨房", "B", 3, 1),
    (IV + "bar_counter", "restaurant", "餐厅", "B", 4, 1), (IV + "booth_sofa_side_%s", "restaurant", "餐厅", "S", 2, 2),
    (IV + "bench_dining_down", "ranch", "厨房", "B", 3, 1),
    (IV + "waiting_bench_leather_down", "clinic", "候诊室", "B", 3, 1), (IV + "toy_corner_blocks", "clinic", "候诊室", "B", 1, 1),
    (IV + "anatomy_chart", "clinic", "诊察室", "W", 1.0, 1.0), (IV + "height_weight_scale", "clinic", "处置室", "B", 1, 1),
    (IV + "exam_bed_curtain", "clinic", "处置室", "B", 3, 1),
    (IV + "school_desk_chair", "school", "教室", "A", 1, 1), (IV + "podium_small", "school", "教室", "B", 2, 1),
    (IV + "festival_gear_box", "hall", "器材室", "B", 2, 1), (IV + "folding_table_meeting", "office", "小会议室", "A", 3, 1),
    (IV + "folding_chair_down", "office", "小会议室", "B", 1, 1),
    (IV + "bulletin_board", "school", "教室", "W", 3.0, 1.2),
    (IV + "lockers_row", "school", "储藏室", "B", 4, 1), (IV + "succulents_row", "research", "律的卧室", "O", 0, 0),
    (IV + "succulents_row", "kuno", "起居间", "O", 0, 0),
    # ---- 11-21 遗留：家具、货架、各户专用件的侧面版、面具
    (FU + "armchair_new_up", "kashiwagi", "客厅", "A", 2, 1), (FU + "kitchen_wallcab", "nomura", "厨房", "W", 2.0, 1.2),
    (FU + "kitchen_wallcab", "takahashi", "厨房", "W", 2.0, 1.2),
    (FU + "sofa3_new_%s", "shared", "公共客厅", "S", 2, 2), (FU + "sofa3_new_up", "takahashi", "客厅", "A", 3, 1),
    (FU + "wardrobe_big", "nomura", "夫妻卧室", "B", 3, 1), (FU + "wardrobe_big", "kashiwagi", "夫妻卧室", "B", 3, 1),
    (EX + "home/fold_table_down", "nomura", "夫妻卧室", "B", 2, 1), (EX + "home/fold_table_up", "ranch", "夫妻卧室", "A", 2, 1),
    (EX + "home/laundry_rod_down", "shared", "走廊", "B", 3, 1), (EX + "home/laundry_rod_up", "ranch", "走廊", "A", 3, 1),
    (EX + "home/laundry_rod_%s", "nomura", "走廊", "S", 1, 1),
    (EX + "shop/endcap_%s", "grocery", "店面", "S", 1, 1), (EX + "shop/endcap_up", "repair", "店面", "A", 1, 1),
    (EX + "shop/rack_double_%s", "repair", "零件与待修品储藏", "S", 1, 1), (EX + "shop/rack_double_up", "repair", "零件与待修品储藏", "A", 4, 1),
    (EX + "special/bugshop_grip_display_%s", "bug_shop", "店面", "S", 1, 1),
    (EX + "special/dye_drying_rack_%s", "dyework", "染场", "S", 1, 1),
    (EX + "special/hall_scroll_rack_%s", "hall", "器材室", "S", 1, 1),
    (EX + "special/morita_finish_drawers_%s", "carpenter", "涂装配色间", "S", 1, 1),
    (EX + "special/office_form_desk_%s", "office", "办事大厅", "S", 1, 1),
    (EX + "special/post_bag_rail_%s", "post", "分拣室", "S", 1, 1),
    (EX + "special/ranch_sieve_rack_%s", "ranch", "分拣间", "S", 1, 1),
    (EX + "wall_deco/omen_mask", "katayama", "纸戏道具间", "W", 1.0, 1.0),
]

# 上一轮加密放的通用填充件：放不下时可以撤掉它们腾位置
FILLER = set(Dn.CAB2) | set(Dn.CAB3) | set(Dn.SMALL) | set(Dn.SMALL_KITCHEN) | set(Dn.SMALL_ENTRY) | set(Dn.SMALL_BATH) \
    | set(Dn.LAMPS) | set(Dn.PLANT_BIG) | set(Dn.PLANT_SMALL) | set(Dn.PLANT_WIDE) | {Dn.NARROW} \
    | {a % s for a in Dn.SIDE_PIECES for s in ("left", "right")} | set(Dn.CAB2_KITCHEN) | set(Dn.CAB2_ENTRY)
for pools in (Dn.STYLE_POOLS, Dn.KIND_POOLS):
    for v in pools.values():
        for k in ("one", "cab2", "cab3", "tall2", "lamps"):
            FILLER |= set(v.get(k, []))
FILLER |= {a for g in Dn.SWAP_GROUPS for a in g}
HANG_FILLER = set(Dn.HANG) | set(Dn.HANG_WIDE)
for pools in (Dn.STYLE_POOLS, Dn.KIND_POOLS):
    for v in pools.values():
        HANG_FILLER |= set(v.get("hang", [])) | set(v.get("hang_wide", []))
BEDS = ("bed", "f03_04", "f08_04", "f05_04", "f01_04", "f02_05", "f06_04", "bedroom_1_1", "f04_04", "f09_04", "grocery_1_2")


def _reach(F, extra):
    trial = F.block | set(extra)
    if F.start is None: return set(F.room_of) | set(F.doors)
    seen, todo = {F.start}, [F.start]
    while todo:
        x, y = todo.pop()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n not in seen and (n in F.room_of or n in F.doors) and n not in trial:
                seen.add(n)
                todo.append(n)
    return seen


_orig_ok = Dn.Floor.ok


BASE_DEAD = {}   # 每层原方案里本来就走不到的空地（餐馆一楼有几格），补摆后除了这些，空地都要走得到


def _ok_rel(self, cells):
    """同 Floor.ok，但原方案里本来就走不到的那几格不算（有的户原本就有，比如餐馆一楼）；撤掉填充件新空出来的格也要走得到。"""
    for c in cells:
        if c not in self.room_of or c in self.block or c in self.keep or c in self.rugs: return False
    after = _reach(self, cells)
    dead = BASE_DEAD.get(self.fl["id"], set())
    trial = self.block | set(cells)
    return all(c in after or c in trial or c in dead for c in list(self.room_of) + list(self.doors))


Dn.Floor.ok = _ok_rel

# 店里村民的柜台站位、顾客站位（config/villager_idle.json）也要空着：2026-11-23 铁匠铺玻璃柜台压了顾客站位
_IDLE = {}


def _idle_walk(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if isinstance(v, dict) and ("browse" in v or "counter" in v): _IDLE[k] = ([v["counter"]] if "counter" in v else []) + v.get("browse", [])
            else: _idle_walk(v)


_idle_walk(json.loads((Dn.ROOT / "config" / "villager_idle.json").read_text(encoding="utf-8")))
_orig_init = Dn.Floor.__init__


def _init_idle(self, fl, used):
    _orig_init(self, fl, used)
    for p in _IDLE.get(fl["id"], []): self.keep.add((int(p[0]), int(p[1])))


Dn.Floor.__init__ = _init_idle


def hsh(*a):
    return hashlib.md5("|".join(map(str, a)).encode()).hexdigest()


def room_cells(F, r):
    return [c for c, k in F.room_of.items() if k == r["key"]]


def items_at(r, cells):
    out = []
    cs = set(cells)
    for it in r["furniture"]:
        if it[0] == "f" and any((xx, yy) in cs for yy in range(it[3], it[3] + it[5]) for xx in range(it[2], it[2] + it[4])): out.append(it)
    return out


def remove(r, it):
    r["furniture"].remove(it)
    for on in [o for o in r["furniture"] if o[0] == "on" and o[2] == it[1] and it[2] <= float(o[3]) <= it[2] + it[4] and int(o[4]) == it[3] + it[5]]:
        r["furniture"].remove(on)


def place_floor(fl, r, art, w, d, mode, used):
    """B 后墙 / S 侧墙 / A 任意：先找空位，找不到再试撤填充件。返回 (x, y) 或 None。"""
    for allow_clear in (False, True):
        F = Dn.Floor(fl, used)
        cells = room_cells(F, r)
        key = r["key"]
        cands = []
        for (x, y) in cells:
            if mode == "B":
                top_ok = all((x + i, y) in F.room_of and F.room_of[(x + i, y)] == key and ((x + i, y - 1) not in F.room_of or F.room_of[(x + i, y - 1)] != key) for i in range(w))
                if top_ok: cands.append((x, y, art))
            elif mode == "S":
                if (x - 1, y) not in F.room_of or F.room_of[(x - 1, y)] != key: cands.append((x, y, art % "left" if "%s" in art else art))
                if (x + w, y) not in F.room_of or F.room_of.get((x + w, y)) != key:
                    if all(F.room_of.get((x + i, y)) == key for i in range(w)): cands.append((x, y, art % "right" if "%s" in art else art))
            else:
                cands.append((x, y, art))
        cands.sort(key=lambda c: hsh(key, art, c[0], c[1]))
        if mode == "S": cands.sort(key=lambda c: (c[1] == min(cc[1] for cc in cells), hsh(key, art, c[0], c[1])))   # 侧墙别贴着后墙那行
        for x, y, a in cands:
            fp = [(x + i, y + j) for i in range(w) for j in range(d)]
            if any(F.room_of.get(c) != key for c in fp): continue
            if F.ok(fp):
                r["furniture"].append(["f", a, x, y, w, d])
                used[a] += 1
                return a
            if not allow_clear: continue
            blockers = items_at(r, fp)
            if not blockers or any(b[1] not in FILLER for b in blockers): continue
            if any(o[0] == "on" and o[2] == b[1] and not o[1].startswith(Dn.D) for b in blockers for o in r["furniture"]): continue   # 柜上摆的不是通用小物（收银机、本次补摆的件……）就不撤
            if any(c in F.keep or c in F.rugs for c in fp if not any(b[2] <= c[0] < b[2] + b[4] and b[3] <= c[1] < b[3] + b[5] for b in blockers)): continue
            saved = list(r["furniture"])
            for b in blockers: remove(r, b)
            F2 = Dn.Floor(fl, used)
            if F2.ok(fp):
                r["furniture"].append(["f", a, x, y, w, d])
                used[a] += 1
                return a
            r["furniture"][:] = saved
    return None


ASSIGNED = {row[0] for row in ASSIGN} | {row[0] % s for row in ASSIGN if "%s" in row[0] for s in ("left", "right")}
FILLER -= ASSIGNED
for v in Dn.HOUSE_POOLS.values():
    for k in ("one", "cab2", "cab3", "tall2", "lamps", "hang", "hang_wide", "desk"): FILLER -= set(v.get(k, []))


def hang_clearable(a):
    """可撤的墙挂：通用挂件（挂钟、画、卷轴、搁板……）；窗、本次补摆的件、各户专属挂件（npc/ni_f…、ni_x17_h…）不撤。"""
    if "window" in a or a in ASSIGNED or "lamp_wall" in a: return False
    return a in HANG_FILLER or a.startswith("npc/ni_g_walls") or a.startswith("extra/wall_deco/")


def wall_info(F, r):
    cells = room_cells(F, r)
    tops = {}
    for x, y in cells: tops[x] = min(tops.get(x, 99), y)
    door_cols = {x for (x, y) in F.doors if y < tops.get(x, -1)}
    spans = []
    for it in r["furniture"]:
        if it[0] == "w":
            wdt = 1.5 if "window" in it[1] else (2.0 if it[1] in Dn.HANG_WIDE else (0.7 if "lamp_wall" in it[1] else 1.0))
            spans.append((it[2] - wdt / 2, it[2] + wdt / 2, it))
    return cells, tops, door_cols, spans


def place_wall(fl, r, art, wdt, rise, used):
    hangs = [it for it in r["furniture"] if it[0] == "w" and "window" not in it[1]]
    if len(hangs) >= 4:   # 每间非窗挂件二至四件（测试 clear_farm_interior_sample）：满了先撤一件通用的
        spare = [it for it in hangs if hang_clearable(it[1])]
        if not spare: return None
        gone = sorted(spare, key=lambda it: hsh(r["key"], art, it[2]))[0]
        r["furniture"].remove(gone)
        if _place_wall(fl, r, art, wdt, rise, used): return art
        r["furniture"].append(gone)   # 放不上：撤掉的那件还回去
        return None
    return _place_wall(fl, r, art, wdt, rise, used)


def _place_wall(fl, r, art, wdt, rise, used):
    F = Dn.Floor(fl, used)
    cells, tops, door_cols, spans = wall_info(F, r)
    xs = sorted({x for x, y in cells})
    cand = sorted({x + 0.5 for x in xs} | {x + 1.0 for x in xs}, key=lambda v: hsh(r["key"], art, v))
    for allow_clear in (False, True):
        for cx in cand:
            a, b = cx - wdt / 2 - 0.15, cx + wdt / 2 + 0.15
            if any(int(a) <= dc <= int(b - 0.01) for dc in door_cols): continue
            if int(a) not in tops or int(b - 0.01) not in tops or tops[int(a)] != tops[int(b - 0.01)]: continue
            if any(tops.get(int(v), -9) != tops[int(a)] for v in [a + k * 0.5 for k in range(int((b - a) * 2) + 1)] if int(v) in tops): continue
            hit = [s for s in spans if not (b <= s[0] or a >= s[1])]
            if hit and (not allow_clear or any(not hang_clearable(s[2][1]) for s in hit)): continue
            for s in hit: r["furniture"].remove(s[2])
            r["furniture"].append(["w", art, cx, round(tops[int(cx - 0.01)] - rise, 2)])
            used[art] += 1
            return art
    return None


def place_on(fl, r, art, used):
    """换掉这间里一件台面小物；没有就靠后墙放一个矮柜再摆上去。"""
    ons = [o for o in r["furniture"] if o[0] == "on" and o[1].startswith(Dn.D) and o[1] not in ASSIGNED]   # 只换通用台面小物
    ons.sort(key=lambda o: (o[1].startswith(Dn.D) is False, hsh(r["key"], art, o[3])))
    if ons:
        ons[0][1] = art
        used[art] += 1
        return art
    for cab, top in sorted(Dn.CAB2.items(), key=lambda kv: hsh(r["key"], kv[0])):
        got = place_floor(fl, r, cab, 2, 1, "B", used)
        if got:
            it = r["furniture"][-1]
            r["furniture"].append(["on", art, cab, round(it[2] + 1.0, 2), it[3] + 1, top])
            used[art] += 1
            return art
        break
    return None


def place_rug(fl, r, art, used):
    F = Dn.Floor(fl, used)
    cells = room_cells(F, r)
    if not cells: return None
    if "door" in art or "mat" in art:
        for (x, y) in sorted(F.doors):
            for c in ((x, y + 1), (x, y - 1)):
                if F.room_of.get(c) == r["key"]:
                    r["furniture"].append(["r", art, c[0] + 0.5, c[1] + 0.5 + (0.0 if c[1] > y else 0.0)])
                    used[art] += 1
                    return art
    xs = [x for x, y in cells]; ys = [y for x, y in cells]
    cx, cy = (min(xs) + max(xs) + 1) / 2.0, (min(ys) + max(ys) + 1) / 2.0 + 0.5
    for it in r["furniture"]:
        if it[0] == "r" and abs(float(it[2]) - cx) < 2.5 and abs(float(it[3]) - cy) < 2:
            it[1] = art   # 这间中间原有一张：换成新的
            used[art] += 1
            return art
    r["furniture"].append(["r", art, round(cx, 2), round(cy, 2)])
    used[art] += 1
    return art


def swap(fl, r, art, w, d, old, used):
    pats = BEDS if old == "bed" else (old,)
    for it in r["furniture"]:
        if it[0] != "f" or not any(p in it[1] for p in pats): continue
        if old == "bed" and any(s in it[1] for s in ("stool", "table")): continue
        prev = list(it)
        F = Dn.Floor(fl, used)   # 新占地比旧的大时检查：多出来的格要在本间、不压别的家具
        extra = [(it[2] + i, it[3] + j) for i in range(w) for j in range(d) if not (prev[2] <= it[2] + i < prev[2] + prev[4] and prev[3] <= it[3] + j < prev[3] + prev[5])]
        if extra and not all(F.room_of.get(c) == r["key"] and c not in F.block for c in extra):
            continue
        it[1], it[4], it[5] = art, w, d
        used[art] += 1
        for on in [o for o in r["furniture"] if o[0] == "on" and o[2] == prev[1]]:
            on[2] = art
            on[3] = round(it[2] + w / 2.0, 2)
            on[4] = it[3] + d
            on[5] = Dn._top_lift(art) if art.startswith("iv/") else on[5]
        return art
    return None


def main(dry):
    text = Dn.PLANS.read_text(encoding="utf-8")
    data = json.loads(text)
    lines = text.split("\n")
    done, missed, touched = collections.Counter(), [], set()
    for hv in data.values():
        if not isinstance(hv, dict) or "floors" not in hv: continue
        for fl in hv["floors"]:
            F0 = Dn.Floor(fl, collections.Counter())
            r0 = _reach(F0, [])
            BASE_DEAD[fl["id"]] = {c for c in list(F0.room_of) + list(F0.doors) if c not in r0 and c not in F0.block}
    for row in ASSIGN:
        art, house, hint, mode, w, d = row[:6]
        h = data[house]
        used = collections.Counter(it[1] for fl in h["floors"] for rr in fl["rooms"] for it in rr["furniture"] if it[0] in ("f", "on", "w", "r"))
        got = None
        for fl in h["floors"]:
            for r in fl["rooms"]:
                if hint not in r["name"] or got: continue
                if mode in ("B", "S", "A"): got = place_floor(fl, r, art, int(w), int(d), mode, used)
                elif mode == "W": got = place_wall(fl, r, art, w, d, used)
                elif mode == "P": got = place_wall(fl, r, art, w, 1.6, used)
                elif mode == "O": got = place_on(fl, r, art, used)
                elif mode == "R": got = place_rug(fl, r, art, used)
                elif mode == "X": got = swap(fl, r, art, int(w), int(d), row[6], used)
                if got is None and mode in ("B", "S") : got = place_floor(fl, r, art, int(w), int(d), "A", used)
        if got is None and mode in ("B", "S", "A", "W", "P", "R"):   # 指定那间放不下：同一栋同类的另一间
            kinds = {Dn.kind_of(r["name"]) for fl in h["floors"] for r in fl["rooms"] if hint in r["name"]}
            for fl in h["floors"]:
                for r in fl["rooms"]:
                    if got or hint in r["name"] or Dn.kind_of(r["name"]) not in kinds: continue
                    if mode in ("B", "S", "A"): got = place_floor(fl, r, art, int(w), int(d), "A" if mode == "A" else mode, used)
                    elif mode == "W": got = place_wall(fl, r, art, w, d, used)
                    elif mode == "P": got = place_wall(fl, r, art, w, 1.6, used)
                    elif mode == "R": got = place_rug(fl, r, art, used)
        if got:
            done[got.replace("%s", "")] += 1
            touched.add(house)
        else:
            missed.append(f"{art} → {house}/{hint}（{mode}）")
    for house in sorted(touched):
        start = lines.index(f'  "{house}": {{')
        end = Dn._block_end(lines, start)
        block = f'  "{house}": ' + Dn.fmt(data[house], 2).lstrip() + ("," if lines[end - 1].rstrip().endswith(",") else "")
        lines[start:end] = block.split("\n")
    print("摆上", sum(done.values()), "件、", len(done), "种；改了", len(touched), "栋：", " ".join(sorted(touched)))
    print("没摆上：", len(missed))
    for m in missed: print("  ", m)
    (Dn.ROOT / ".test_runs").mkdir(exist_ok=True)
    Path(Dn.ROOT / ".test_runs" / "fill_missing_done.json").write_text(json.dumps(sorted(done), ensure_ascii=False, indent=0), encoding="utf-8")
    if not dry:
        Dn.PLANS.write_text("\n".join(lines), encoding="utf-8", newline="\n")
        json.loads(Dn.PLANS.read_text(encoding="utf-8"))


if __name__ == "__main__":
    main("--dry" in sys.argv)
