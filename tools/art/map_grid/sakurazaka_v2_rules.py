# 樱坂第二版（2026-11-24）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 登记樱坂新摆上的：操场器材（单杠、攀爬架、小球门，这次专用件）、捕虫网架和观察箱、石垣横条和石阶件（商店街第一版 ledge 套件）、
# 石水缸、盆栽一组、候诊短长椅（不能坐）、红邮筒、修剪黄杨（门前一对盆栽）。可重复跑。
# 用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/sakurazaka_v2_rules.py
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS

NEW = {
    "wld_horizontal_bar": ("bike_rack", WLD + "horizontal_bar.png", "单杠（樱坂学校操场）", {"node": "设施"}),
    "wld_jungle_gym": ("park_pavilion", WLD + "jungle_gym.png", "攀爬架（樱坂学校操场）", {"node": "设施"}),
    "wld_soccer_goal": ("bike_rack", WLD + "soccer_goal.png", "小球门（樱坂学校操场）", {"node": "设施"}),
    "wld_bugnet_rack": ("v2_flower_pot", WLD + "bugnet_rack.png", "捕虫网架和观察箱（樱坂研究住处）", {"node": "设施"}),
    "ss_ledge_straight_loop": ("wall_stone", SS + "ledge_straight_loop.png", "灰石矮石垣横条（樱坂两道石垣）", {"node": "石垣"}),
    "ss_ledge_stairs": ("wall_stone", SS + "ledge_stairs.png", "灰石矮石垣石阶件（樱坂石阶口，台阶能走、两帮的石垣格由布局挡路）", {"node": "石垣", "block": {"rule": "none"}}),
    "ss_water_tub": ("ss_quench_tub", SS + "water_tub.png", "石水缸（养青鳉，樱坂柏木家门口）", {"node": "设施"}),
    "ss_pots_cluster": ("v2_flower_pot", SS + "pots_cluster.png", "一组盆栽", {"node": "设施"}),
    "ss_bench_back_front": ("bike_rack", SS + "bench_back_front.png", "短长椅（候诊，不能坐）", {"node": "设施"}),
    "ss_mailbox_red": ("mailbox", SS + "mailbox_red.png", "红邮筒（樱坂邮务站）", {"node": "设施"}),
    "ss_shrub_boxwood": ("v2_shrub_small", SS + "shrub_boxwood.png", "修剪黄杨（门前一对盆栽）", {"node": "灌木"}),
    "ss_pond_stones_a": ("ss_reed_clump", SS + "pond_stones_a.png", "池岸石块（大，樱坂公园池塘）", {"node": "芦苇"}),
    "ss_pond_stones_b": ("ss_reed_clump", SS + "pond_stones_b.png", "池岸石块（小，樱坂公园池塘）", {"node": "芦苇"}),
    "ss_cattail": ("ss_reed_clump", SS + "cattail.png", "香蒲丛（池岸）", {}),
    "ss_iris_water": ("ss_reed_clump", SS + "iris_water.png", "花菖蒲丛（池岸）", {}),
    "ss_lily_pads_b": ("ss_lily_pads_a", SS + "lily_pads_b.png", "睡莲（第二种）", {}),
    "wld_track_oval": ("v2_flower_white", WLD + "track_oval.png", "操场椭圆跑道（贴在沙地上，樱坂学校操场）", {"node": "贴地", "layer": "贴地"}),
    "wld_clinic_sign": ("v2_flower_pot", WLD + "clinic_sign.png", "诊所门口小立牌（樱坂）", {"node": "设施"}),
    "ss_park_pavilion_big": ("park_pavilion", SS + "park_pavilion_big.png", "公园大凉亭（樱坂池塘东岸，正面入口石阶）", {"node": "设施"}),
}

CELLS = {
    "wld_horizontal_bar": [0, 0, 1, 1],
    "wld_jungle_gym": [0, -1, 1, 2],
    "wld_soccer_goal": [0, 0, 1, 1],
    "wld_bugnet_rack": [0, 0, 1, 1],
    "ss_ledge_straight_loop": None,
    "ss_ledge_stairs": None,
    "ss_water_tub": [0, 0, 1, 1],
    "ss_pots_cluster": [0, 0, 1, 1],
    "ss_bench_back_front": [0, 0, 1, 1],
    "ss_mailbox_red": [0, 0, 1, 1],
    "ss_shrub_boxwood": [0, 0, 1, 1],
    "ss_pond_stones_a": None,
    "ss_pond_stones_b": None,
    "ss_cattail": None,
    "ss_iris_water": None,
    "ss_lily_pads_b": None,
    "wld_track_oval": None,
    "wld_clinic_sign": [0, 0, 1, 1],
    "ss_park_pavilion_big": [-1, -2, 3, 3],
}


def main():
    OV2.register_decor_rules(NEW, (), CELLS, note_prefix="樱坂第二版（2026-11-24）")


if __name__ == "__main__":
    main()
