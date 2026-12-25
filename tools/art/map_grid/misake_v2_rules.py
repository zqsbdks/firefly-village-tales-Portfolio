# 御岳（清源神社）第二版（2026-11-24）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 登记这张图新摆上的单图专用件（狛犬、手水舍、绘马架、结签架、香资箱、护身符台）、惊蛰宫断石灯笼、收起的摊位木架、遗址长草；
# 旧手水舍 prop_手水舍 只在旧御岳摆过，换成新手水舍后删掉。可重复跑。
# 用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/misake_v2_rules.py
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS

NEW = {
    "wld_komainu": ("prop_石灯笼", WLD + "komainu.png", "狛犬（清源神社）", {"node": "设施"}),
    "wld_temizuya": ("v2_flower_pot", WLD + "temizuya.png", "手水舍（清源神社，出水口水流另一张图，暂静止）", {"node": "设施"}),
    "wld_ema_rack": ("v2_flower_pot", WLD + "ema_rack.png", "绘马架（清源神社）", {"node": "设施"}),
    "wld_omikuji_rack": ("v2_flower_pot", WLD + "omikuji_rack.png", "结签架（清源神社）", {"node": "设施"}),
    "wld_saisen_box": ("v2_flower_pot", WLD + "saisen_box.png", "香资箱（清源神社）", {"node": "设施"}),
    "wld_omamori_stand": ("v2_flower_pot", WLD + "omamori_stand.png", "护身符台（清源神社社务所门前）", {"node": "设施"}),
    "wld_ruin_lantern_3": ("prop_碎瓦", WLD + "ruin_石灯笼_3.png", "断了半截的石灯笼（惊蛰宫遗址）", {"node": "设施"}),
    "ss_produce_stand_folded": ("v2_flower_pot", SS + "produce_stand.png", "收起的摊位木架（御岳节日用地外侧，平时靠边）", {"node": "设施"}),
    "ss_tuft_grass_long": ("v2_flower_white", SS + "tuft_grass_long.png", "长草（惊蛰宫遗址石缝里）", {"node": "贴地", "layer": "贴地"}),
    "wld_grass_clump_1": ("v2_flower_white", WLD + "grass_clump_1.png", "草丛甲（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    "wld_grass_clump_2": ("v2_flower_white", WLD + "grass_clump_2.png", "草丛乙（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    "wld_fern_clump": ("v2_flower_white", WLD + "fern_clump.png", "蕨丛（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    "wld_small_stone_1": ("v2_flower_white", WLD + "small_stone_1.png", "碎石甲（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    "wld_small_stone_2": ("v2_flower_white", WLD + "small_stone_2.png", "碎石乙（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    "ss_tuft_moss_stone": ("v2_flower_white", SS + "tuft_moss_stone.png", "长苔的扁石（惊蛰宫遗址）", {"node": "贴地", "layer": "贴地"}),
    # 长竖绿篱：整条都挡（rect 按 cells），御岳摆件上也照这个自己涂了
    "ss_hedge_v_l9": ("hedge_trim_m", SS + "hedge_v_l9.png", "长竖绿篱 9 格（整条挡路）", {"node": "篱笆", "block": {"rule": "rect"}}),
    "ss_hedge_v_l6": ("hedge_trim_m", SS + "hedge_v_l6.png", "长竖绿篱 6 格（整条挡路）", {"node": "篱笆", "block": {"rule": "rect"}}),
}

CELLS = {
    "wld_komainu": [0, 0, 1, 1],
    "wld_temizuya": [0, -1, 1, 2],
    "wld_ema_rack": [0, 0, 1, 1],
    "wld_omikuji_rack": [0, 0, 1, 1],
    "wld_saisen_box": [0, 0, 1, 1],
    "wld_omamori_stand": [0, 0, 1, 1],
    "wld_ruin_lantern_3": [0, 0, 1, 1],
    "ss_produce_stand_folded": [0, 0, 1, 1],
    "ss_tuft_grass_long": None,
    "wld_grass_clump_1": None,
    "wld_grass_clump_2": None,
    "wld_fern_clump": None,
    "wld_small_stone_1": None,
    "wld_small_stone_2": None,
    "ss_tuft_moss_stone": None,
    "ss_hedge_v_l9": [0, -8, 1, 9],
    "ss_hedge_v_l6": [0, -5, 1, 6],
}


def main():
    OV2.register_decor_rules(NEW, ("prop_手水舍", "wld_ruin_lantern_1"), CELLS, note_prefix="御岳第二版（2026-11-24）")


if __name__ == "__main__":
    main()
