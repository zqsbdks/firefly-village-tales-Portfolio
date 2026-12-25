# 潮风坂第二版（2026-11-24）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 登记潮风坂新摆上的户外共用件（风吹斜的真柏/黑松、原木栏杆横/竖、投币望远镜、木板步道、石门柱）与大石块，
# 并把潮风坂长椅的坐下互动从旧 park_bench 迁到 v2_park_bench。可重复跑。
# 用法：python -X utf8 tools/art/map_grid/sea_slope_v2_rules.py
import copy
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS
V2 = OV2.V2_ASSETS

NEW = {
    "wld_decor_black_pine_l": (
        "v2_tree_round_a",
        WLD + "decor_black_pine_l.png",
        "海边防风黑松（左斜，四季，影子已绘入图内）",
        {"node": "林子", "block": {"rule": "foot"}, "shadow": "无", "seasons": ["spring", "summer", "autumn", "winter"]},
    ),
    "wld_decor_black_pine_r": (
        "v2_tree_round_a",
        WLD + "decor_black_pine_r.png",
        "海边防风黑松（右斜，四季，影子已绘入图内）",
        {"node": "林子", "block": {"rule": "foot"}, "shadow": "无", "seasons": ["spring", "summer", "autumn", "winter"]},
    ),
    "wld_decor_black_pine_wide": (
        "v2_tree_round_a",
        WLD + "decor_black_pine_wide.png",
        "海边防风黑松（宽冠，四季，影子已绘入图内）",
        {"node": "林子", "block": {"rule": "foot"}, "shadow": "无", "seasons": ["spring", "summer", "autumn", "winter"]},
    ),
    "wld_rail_log_h": (
        "ss_fence_picket_h",
        WLD + "rail_log_h.png",
        "原木栏杆横段（户外共用件）",
        {"node": "篱笆"},
    ),
    "wld_rail_log_v": (
        "ss_fence_picket_v",
        WLD + "rail_log_v.png",
        "原木栏杆竖段（户外共用件）",
        {"node": "篱笆"},
    ),
    "wld_telescope_coin": (
        "v2_flower_pot",
        WLD + "telescope_coin.png",
        "投币望远镜（户外共用件）",
        {"node": "设施"},
    ),
    "wld_boardwalk_h": (
        "v2_flower_white",
        WLD + "boardwalk_h.png",
        "木板步道横段（户外共用件，观景台贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "v2_stair_stone_mid": (
        "v2_flower_white",
        V2 + "cliffkit/SM_stone_k3.png",
        "石板坡道石阶踏步（贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "wld_gate_post_stone": (
        "v2_flower_pot",
        WLD + "gate_post_stone.png",
        "石门柱/桥头矮柱（户外共用件）",
        {"node": "设施"},
    ),
    "ss_boulder_big": (
        "reef_small",
        SS + "boulder_big.png",
        "景观大石块（商店街素材）",
        {"node": "大石"},
    ),
}

CELLS = {
    "wld_decor_black_pine_l": [0, 0, 1, 1],
    "wld_decor_black_pine_r": [0, 0, 1, 1],
    "wld_decor_black_pine_wide": [0, 0, 1, 1],
    "wld_rail_log_h": [0, 0, 1, 1],
    "wld_rail_log_v": [0, 0, 1, 1],
    "wld_telescope_coin": [0, 0, 1, 1],
    "wld_boardwalk_h": None,
    "v2_stair_stone_mid": None,
    "wld_gate_post_stone": [0, -1, 1, 2],
    "ss_boulder_big": [0, 0, 1, 1],
}


def main():
    OV2.register_decor_rules(
        NEW, ("wld_decor_juniper_windswept",), CELLS,
        note_prefix="潮风坂第二版（2026-11-24）",
    )


if __name__ == "__main__":
    main()
