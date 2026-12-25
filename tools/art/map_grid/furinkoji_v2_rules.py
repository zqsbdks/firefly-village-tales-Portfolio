# 风铃巷第二版（2026-11-24）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 只登记风铃巷新摆在摆设/贴地层的素材（最前层的风铃挂钩、将棋盘不进规则表），没摆上图的种类不登记。可重复跑。
# 用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/furinkoji_v2_rules.py
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS

NEW = {
    "wld_survey_tripod": (
        "v2_flower_pot",
        WLD + "survey_tripod.png",
        "测绘三脚架（久野家门口专用件）",
        {"node": "设施"},
    ),
    "wld_bus_stop_sign": (
        "v2_flower_pot",
        WLD + "bus_stop_sign.png",
        "公交小站牌（野村家门口共用件，不写字）",
        {"node": "设施"},
    ),
    "wld_dye_rack_frame": (
        "ss_fence_bamboo_h",
        WLD + "dye_rack_frame.png",
        "晾染布竹竿架（织部染织工坊院子，挂三色染布）",
        {"node": "设施"},
    ),
    "ss_water_tub": (
        "ss_quench_tub",
        SS + "water_tub.png",
        "木染缸（织部染织工坊院子）",
        {"node": "设施"},
    ),
    "ss_bench_back_front": (
        "ss_quench_tub",
        SS + "bench_back_front.png",
        "木长凳正面（片山家将棋长凳）",
        {"node": "设施", "interact": []},
    ),
    "ss_bench_back_side": (
        "ss_quench_tub",
        SS + "bench_back_side.png",
        "木长凳侧面（泉川东岸沿河朝河长椅）",
        {"node": "设施"},
    ),
    "ss_bed_daikon": (
        "ss_bed_leafy",
        SS + "bed_daikon.png",
        "萝卜菜畦（风铃巷小菜园）",
        {"node": "设施"},
    ),
    "ss_crate_single": (
        "ss_quench_tub",
        SS + "crate_single.png",
        "单只木箱（菜园旁农具箱）",
        {"node": "设施"},
    ),
    "ss_pot_single_a": (
        "v2_flower_pot",
        SS + "pot_single_a.png",
        "条纹花盆（住户门口盆栽）",
        {"node": "设施"},
    ),
    "ss_pot_single_b": (
        "v2_flower_pot",
        SS + "pot_single_b.png",
        "陶土花盆（住户门口盆栽）",
        {"node": "设施"},
    ),
    "ss_boulder_mid": (
        "ss_boulder_big",
        SS + "boulder_mid.png",
        "中号景观石（沿河与草地成组点缀）",
        {"node": "大石"},
    ),
}

UNUSED = (
    "wld_furin_hook",
    "wld_shogi_board",
)

CELLS = {
    "wld_survey_tripod": [0, 0, 1, 1],
    "wld_bus_stop_sign": [0, -1, 1, 2],
    "wld_dye_rack_frame": [-1, 0, 3, 1],
    "ss_water_tub": [0, 0, 1, 1],
    "ss_bench_back_front": [0, 0, 1, 1],
    "ss_bench_back_side": [0, -1, 1, 2],
    "ss_bed_daikon": [0, 0, 1, 1],
    "ss_crate_single": [0, 0, 1, 1],
    "ss_pot_single_a": [0, 0, 1, 1],
    "ss_pot_single_b": [0, 0, 1, 1],
    "ss_boulder_mid": [0, 0, 1, 1],
}


def main():
    OV2.register_decor_rules(
        NEW, UNUSED, CELLS,
        note_prefix="风铃巷第二版（2026-11-24）",
    )


if __name__ == "__main__":
    main()
