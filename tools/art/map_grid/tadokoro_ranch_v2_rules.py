# 田所牧场第二版（2026-11-24）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 只登记这张图新摆上、规则表里还没有的种类；可重复跑。
# 用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/tadokoro_ranch_v2_rules.py
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS

FLAT = {"node": "贴地", "layer": "贴地", "block": {"rule": "none"}, "occlude": "地上", "shadow": "无"}

NEW = {
    # 本图专用件（art_work/world_maps_parts_20261124）
    "wld_paddy_tile": ("v2_flower_white", WLD + "paddy_tile.png", "水田（插秧后，2×2 格平铺，贴地）", FLAT),
    "wld_hay_roll": ("ss_sack_pile", WLD + "hay_roll.png", "干草卷", {}),
    "wld_watermill_house": ("ss_tool_shed", WLD + "watermill_house.png", "水车房（3.34×3 格；水车轮挂在侧墙木轴上，动件）", {"cells": [-1, -1, 3, 2]}),
    "wld_tool_shed_open": ("ss_tool_shed", WLD + "tool_shed_open.png", "开敞农具棚", {"cells": [-1, -1, 3, 2]}),
    "wld_feed_trough": ("stone_trough", WLD + "feed_trough.png", "木饲料槽（装干草）", {}),
    "wld_ranch_gate_beam": ("ss_scarecrow", WLD + "ranch_gate_beam.png", "牧场门楣横梁（搭在两根石门柱顶，挂式门牌是它的动件）", {"block": {"rule": "none"}, "cells": None, "shadow": "无"}),
    "wld_paddy_ridge_n": ("v2_flower_white", WLD + "paddy_ridge_n.png", "田埂北边直段（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_s": ("v2_flower_white", WLD + "paddy_ridge_s.png", "田埂南边直段（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_w": ("v2_flower_white", WLD + "paddy_ridge_w.png", "田埂西边直段（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_e": ("v2_flower_white", WLD + "paddy_ridge_e.png", "田埂东边直段（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_in_sw": ("v2_flower_white", WLD + "paddy_ridge_in_sw.png", "田埂西南凹角（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_out_nw": ("v2_flower_white", WLD + "paddy_ridge_out_nw.png", "田埂西北凸角（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_out_ne": ("v2_flower_white", WLD + "paddy_ridge_out_ne.png", "田埂东北凸角（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_out_sw": ("v2_flower_white", WLD + "paddy_ridge_out_sw.png", "田埂西南凸角（草顶泥边，贴地）", FLAT),
    "wld_paddy_ridge_out_se": ("v2_flower_white", WLD + "paddy_ridge_out_se.png", "田埂东南凸角（草顶泥边，贴地）", FLAT),
    # 户外共用件
    "wld_fence_ranch_white_h": ("ss_fence_picket_h", WLD + "fence_ranch_white_h.png", "白漆牧场栅栏横段（同 fence_picket_h 拼法）", {"node": "围栏"}),
    "wld_fence_ranch_white_post": ("ss_fence_picket_h", WLD + "fence_ranch_white_post.png", "白漆牧场栅栏角柱（封角）", {"node": "围栏", "cells": [0, 0, 1, 1]}),
    "wld_fence_ranch_white_v": ("ss_fence_picket_v", WLD + "fence_ranch_white_v.png", "白漆牧场栅栏竖段（同 fence_picket_v 拼法）", {"node": "围栏"}),
    # 商店街素材
    "ss_cage_rack": ("ss_tool_shed", SS + "cage_rack.png", "虫箱木架（日和的斗虫角）", {"cells": [0, -1, 1, 2]}),
    "ss_clothesline_a": ("ss_scarecrow", SS + "clothesline_a.png", "晾衣竿（晾架型号）", {"cells": [0, -1, 1, 2]}),
    "ss_veg_crates": ("ss_sack_pile", SS + "veg_crates.png", "直売蔬菜筐（储物箱型号）", {}),
    "ss_menu_board_pic": ("ss_scarecrow", SS + "menu_board_pic.png", "价目小黑板（只画图不写字）", {"cells": [0, 0, 1, 1]}),
    "ss_meadow_susuki": ("ss_reed_clump", SS + "meadow_susuki.png", "芒草丛", {"node": "小草"}),
    "ss_stepping_stones": ("v2_flower_white", SS + "stepping_stones.png", "踏脚石（贴地）", FLAT),
    "ss_hedge_h_l6": ("v2_shrub_big", SS + "hedge_h_l6.png", "绿篱横段 6 格", {"node": "灌木", "block": {"rule": "row", "w": 1.0}, "cells": [-3, 0, 7, 1]}),
    "ss_bench_log": ("v2_park_bench", SS + "bench_log.png", "原木条凳（能坐，座位表 config/seats.json 的 bench_log）", {"interact": [{"what": "坐下", "code": "res://runtime/seats.gd", "entry": "map_seats", "maps": ["tadokoro_ranch"], "note": "座位表 config/seats.json 按图认，会话 sit 坐上去"}]}),
    "ss_bucket_pail": ("ss_sack_pile", SS + "bucket_pail.png", "木桶提篮（地上杂物）", {}),
    "ss_barrel_pair": ("ss_barrel", SS + "barrel_pair.png", "双木桶", {"cells": [0, 0, 1, 1]}),
    "ss_boulder_mid": ("ss_boulder_big", SS + "boulder_mid.png", "景观中石块（商店街素材）", {}),
}


def main():
    # 旧版牧场才摆的三种（旧木栅栏、旧水车）新版不用了，删掉；田埂横条按桥那样整条接长摆，不登记
    OV2.register_decor_rules(NEW, ("fence_v_h192", "fence_wood_h116", "prop_水车", "ss_fence_picket_post", "ss_curb_moss_h", "ss_curb_moss_v", "wld_gate_post_wood", "wld_ranch_sign", "wld_paddy_ridge_in_nw", "wld_paddy_ridge_in_ne", "wld_paddy_ridge_in_se"), {}, note_prefix="田所牧场第二版（2026-11-24）")


if __name__ == "__main__":
    main()
