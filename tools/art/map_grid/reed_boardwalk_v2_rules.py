# 芦花栈道第二版（2026-11-24，第二轮）背景规则表登记脚本（复用 outdoor_v2.register_decor_rules）。
# 登记本图新画的 4 种四季大团湿地芦苇丛（reed_mass_a~d，装饰不能砍，挡路规则按“脚底”），
# 以及本图用到的现有共用件/商店街件（木板步道竖段、睡莲B、水边鸢尾、池边石A/B、踏石、中石块、入口木牌、芦苇旧小船），
# 并把芦花栈道加入木长椅（park_bench）的坐下互动地图列表。可重复跑。
# 用法：uv run --offline --with pillow python -X utf8 tools/art/map_grid/reed_boardwalk_v2_rules.py
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import outdoor_v2 as OV2  # noqa: E402

WLD = OV2.WORLD_ASSETS
SS = OV2.SS_ASSETS
RB = "res://assets/map_reed_boardwalk/spring/"

NEW = {
    "rb_reed_mass_a": (
        "ss_forest_beech_small",
        RB + "reed_mass_a.png",
        "湿地大团芦苇丛A（宽拱形，四季，芦花栈道专用）",
        {"node": "林子", "block": {"rule": "foot"}, "occlude": "前后"},
    ),
    "rb_reed_mass_b": (
        "ss_forest_beech_small",
        RB + "reed_mass_b.png",
        "湿地大团芦苇丛B（圆润中大团，四季，芦花栈道专用）",
        {"node": "林子", "block": {"rule": "foot"}, "occlude": "前后"},
    ),
    "rb_reed_mass_c": (
        "ss_forest_beech_small",
        RB + "reed_mass_c.png",
        "湿地大团芦苇丛C（紧凑高耸，四季，芦花栈道专用）",
        {"node": "林子", "block": {"rule": "foot"}, "occlude": "前后"},
    ),
    "rb_reed_mass_d": (
        "ss_forest_beech_small",
        RB + "reed_mass_d.png",
        "湿地大团芦苇丛D（宽扁连绵大带，四季，芦花栈道专用）",
        {"node": "林子", "block": {"rule": "foot"}, "occlude": "前后"},
    ),
    "rb_rail_log_v_single": (
        "wld_rail_log_v",
        RB + "rail_log_v_single.png",
        "单排原木竖栏杆（芦花栈道专用，去双层柱）",
        {"node": "篱笆"},
    ),
    "rb_rail_log_post": (
        "wld_rail_log_v",
        RB + "rail_log_post.png",
        "原木栏杆转角单柱（芦花栈道专用）",
        {"node": "篱笆"},
    ),
    "rb_boardwalk_deck": (
        "v2_flower_white",
        RB + "boardwalk_deck.png",
        "无缝对齐木栈道地板（芦花栈道专用，贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "rb_boardwalk_deck_s": (
        "v2_flower_white",
        RB + "boardwalk_deck_s.png",
        "无缝对齐木栈道南沿收边地板（芦花栈道专用，贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "ss_lily_pads_b": (
        "ss_lily_pads_a",
        SS + "lily_pads_b.png",
        "湿地睡莲叶（商店街素材，贴地水面）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "ss_iris_water": (
        "ss_reed_clump",
        SS + "iris_water.png",
        "水边鸢尾草丛（商店街素材，不挡路）",
        {"node": "芦苇", "layer": "摆设"},
    ),
    "ss_pond_stones_a": (
        "v2_flower_white",
        SS + "pond_stones_a.png",
        "岸边圆石组大（商店街素材，贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "ss_pond_stones_b": (
        "v2_flower_white",
        SS + "pond_stones_b.png",
        "岸边圆石组小（商店街素材，贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "ss_stepping_stones": (
        "v2_flower_white",
        SS + "stepping_stones.png",
        "河中踏石（商店街素材，贴地）",
        {"node": "贴地", "layer": "贴地"},
    ),
    "ss_boulder_mid": (
        "ss_boulder_big",
        SS + "boulder_mid.png",
        "景观中石块（商店街素材）",
        {"node": "大石"},
    ),
    "wld_lore_sign": (
        "park_bench",
        WLD + "lore_sign.png",
        "栈道入口无字木牌（户外通用件）",
        {"node": "设施", "interact": []},
    ),
    "ss_rowboat_sand": (
        "ss_boulder_big",
        SS + "rowboat_sand.png",
        "芦苇丛里的旧小船（商店街素材）",
        {"node": "设施"},
    ),
}

CELLS = {
    "rb_reed_mass_a": [0, 0, 1, 1],
    "rb_reed_mass_b": [0, 0, 1, 1],
    "rb_reed_mass_c": [0, 0, 1, 1],
    "rb_reed_mass_d": [0, 0, 1, 1],
    "rb_rail_log_v_single": [0, 0, 1, 1],
    "rb_rail_log_post": [0, 0, 1, 1],
    "rb_boardwalk_deck": None,
    "rb_boardwalk_deck_s": None,
    "ss_lily_pads_b": None,
    "ss_iris_water": None,
    "ss_pond_stones_a": None,
    "ss_pond_stones_b": None,
    "ss_stepping_stones": None,
    "ss_boulder_mid": [0, 0, 1, 1],
    "wld_lore_sign": [0, 0, 1, 1],
    "ss_rowboat_sand": [-1, 0, 3, 1],
}


def _add_bench_map(kinds):
    bench = kinds.get("park_bench")
    if not bench:
        return
    for inter in bench.get("interact", []):
        if inter.get("what") == "坐下":
            maps = inter.setdefault("maps", [])
            if "reed_boardwalk" not in maps:
                maps.append("reed_boardwalk")


def main():
    OV2.register_decor_rules(
        NEW,
        ("wld_boardwalk_v",),
        CELLS,
        note_prefix="芦花栈道第二版（2026-11-24）",
        interact_migrator=_add_bench_map,
    )


if __name__ == "__main__":
    main()
