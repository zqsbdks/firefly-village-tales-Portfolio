# 升级与修复建筑的室内：原图到了以后，一条命令切图并换进游戏（2026-11-10）。可以反复跑，到几张换几张，没到的照旧是色块。
#   python -X utf8 tools/art/upgrade_rooms/apply_upgrade_art.py [--godot <Godot 控制台程序>]
# 原图放 art_work/upgrade_interiors_20261109/raw/（文件名照 prompts.json 的 file）。做的事：
#   1. slice_upgrade_art.gd placeholders：新墙面、地面还没有图的先出色块占位图；
#   2. slice_upgrade_art.gd：照 sheets.json 去底、切件、缩放，存进 assets/map_interior/upgrade/ 和 assets/map_format/interior/；
#   3. Godot --import：导入新图；
#   4. maps_upgrade_rooms.py：重出布局（有图的家具从色块占位换成图）；
#   5. build_room_art.gd map=<每间>：把墙地和家具摆进温室、牧棚、拜殿、本殿、宝物殿的场景；
#   6. 核对六张图的指纹和 runtime/tile_maps.gd 登记的一样（只换画面不该变；变了就是挡路或点位被动过，要查）。
# 自己家的灶台、楼梯、栏杆、储物箱、制作台和配偶房摆设不用摆：ui/clear_farm/area_view.gd 按素材名取图，有图就画图。
# 换完跑相关测试组：clear_farm_tile_maps、clear_farm_upgrade_rooms、clear_farm_halls、clear_farm_greenhouse，再进游戏截图看一遍。
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
ROOMS = ["greenhouse", "barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]
PROBE = """extends SceneTree
func _initialize() -> void:
	for m in %s:
		var root = load("res://tools/art/map_grid/scenes/%%s.tscn" %% m).instantiate()
		print("MFP ", m, " ", root.fingerprint())
		root.free()
	quit()
"""


def godot_path(arg):
    for c in [arg, os.environ.get("GODOT"), ROOT / "tools" / "godot" / "Godot_v4.6.3-stable_win64_console.exe",
              Path("F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe")]:
        if c and Path(c).exists():
            return str(c)
    sys.exit("找不到 Godot 控制台程序，用 --godot 指定")


def run(cmd, keep=None):
    out = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = out.stdout + out.stderr
    lines = [l for l in text.splitlines() if keep is None or re.search(keep, l)]
    return lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot")
    godot = godot_path(ap.parse_args().godot)
    g = [godot, "--headless", "--path", "."]
    slicer = "res://tools/art/upgrade_rooms/slice_upgrade_art.gd"
    print("\n".join(run(g + ["--script", slicer, "--", "placeholders"], "色块占位|SCRIPT ERROR")))
    sliced = run(g + ["--script", slicer], "BAD|WARN|切好|SCRIPT ERROR")
    print("\n".join(sliced))
    run(g + ["--import"])
    print("\n".join(run([sys.executable, "-X", "utf8", "tools/art/map_grid/maps_upgrade_rooms.py"], "Error|assert|Traceback")))
    bad = False
    for m in ROOMS:
        res = run(g + ["--script", "res://tools/art/map_grid/build_room_art.gd", "--", "map=" + m], "PROBLEMS|SCRIPT ERROR")
        print(m, " ".join(res))
        bad = bad or not any(l.startswith("PROBLEMS 0 ") for l in res)
    probe = ROOT / ".test_runs" / "upgrade_room_fp.gd"
    probe.parent.mkdir(exist_ok=True)
    probe.write_text(PROBE % str(ROOMS).replace("'", '"'), encoding="utf-8")
    registered = (ROOT / "runtime" / "tile_maps.gd").read_text(encoding="utf-8")
    for line in run(g + ["-s", ".test_runs/upgrade_room_fp.gd"], "^MFP"):
        _, m, fp = line.split()
        same = fp in registered
        bad = bad or not same
        print(m, "指纹没变" if same else "指纹变了：" + fp)
    if bad or any("BAD" in l or "SCRIPT ERROR" in l for l in sliced):
        sys.exit("有问题，见上面")
    print("换好了。接着跑相关测试组，再进游戏截图看一遍。")


if __name__ == "__main__":
    main()
