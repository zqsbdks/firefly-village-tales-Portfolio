# 村民室内物件：图画完后一条命令切图、换色块、登记（2026-11-10，批次 art_work/npc_interiors_20261109/）。
# 用法：python -X utf8 tools/art/map_grid/npc_interior_art.py [--godot <Godot 控制台版路径>] [--batch <批次名>] [--only <图片文件名>]
# 原图放 art_work/<批次名>/raw/（文件名照 prompts.json 的 file）。没画的图跳过，可以画一批跑一批；重画的图放回去再跑就盖掉旧的。
#   1. prepare_room_art.gd batch：照 sheets.json 去品红底、按顺序对名字、缩进每件的最大宽高（每格 64 源像素，只缩不放）。
#      物件存 assets/map_interior/npc/<id>.png，墙竖条、地板存 assets/map_format/interior/（同名盖掉色块占位），清单记进 npc/index.json。
#   2. Godot --import 导入新图。
#   3. build_room_art.gd：重搭 44 张室内图，色块占位（ph、wph）同名的换成图，位置和占地不动。
#   4. register_room_art.py：登记 config/art_variants.json，并把 tests/core/test_art_variants.gd 里的对象数改成新的总数。
# 跑完看打印：WAITING 是还没画的图，PROBLEMS 是块数对不上没切的图（要看图重画或手工处理），PLACEHOLDERS 是还剩多少色块。
# 之后跑 --suite core 里的 test_art_variants 和室内相关测试，再提交 assets/、tools/art/map_grid/scenes/、config/art_variants.json。
import argparse
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
GODOT = "F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe"
TEST = os.path.join(ROOT, "tests", "core", "test_art_variants.gd")
KEEP = ("BATCH", "WAITING", "PROBLEMS", "PLACEHOLDERS", "WARN ", "SCRIPT ERROR", "Parse Error")


def godot(exe, *args):
    out = subprocess.run([exe, "--headless", "--path", ROOT, *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = [x for x in (out.stdout + out.stderr).splitlines() if x.lstrip().startswith(KEEP)]
    print("\n".join(lines))
    return lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=os.environ.get("GODOT", GODOT))
    ap.add_argument("--batch", default="npc_interiors_20261109")
    ap.add_argument("--only", default="")
    ap.add_argument("--raw", default="", help="原图目录（默认 art_work/<批次名>/raw/）")
    a = ap.parse_args()
    print("== 1. 切图")
    extra = (["only=" + a.only] if a.only else []) + (["raw=" + os.path.abspath(a.raw).replace("\\", "/")] if a.raw else [])
    lines = godot(a.godot, "--script", "res://tools/art/map_grid/prepare_room_art.gd", "--", "batch", a.batch, *extra)
    if not any(x.startswith("BATCH") for x in lines):
        sys.exit("切图没跑完，后面的不做")
    print("== 2. 导入")
    godot(a.godot, "--import")
    print("== 3. 重搭用到新图的室内图")
    index = json.load(open(os.path.join(ROOT, "assets", "map_interior", "npc", "index.json"), encoding="utf-8"))
    rooms = sorted({"room_" + r for e in index.values() if e["use"].startswith(("ph:", "wph:")) for r in e["use"].split(":", 1)[1].split(",")})
    print("重搭 %d 张：%s" % (len(rooms), ",".join(rooms)))
    if rooms:
        godot(a.godot, "--script", "res://tools/art/map_grid/build_room_art.gd", "--", "map=" + ",".join(rooms))
    print("== 4. 登记")
    sys.path.insert(0, HERE)
    import register_room_art
    added, total = register_room_art.main()
    text = open(TEST, encoding="utf-8").read()
    m = re.search(r"\n(\t+)check\(loaded\.ok and loaded\.count == (\d+),", text)
    if m and int(m.group(2)) != total:
        note = "\n%s# 2026-11-10 村民室内物件（tools/art/map_grid/npc_interior_art.py）：新登记 %d 个，%s → %d。" % (m.group(1), added, m.group(2), total)
        text = text[:m.start()] + note + m.group(0).replace("== " + m.group(2), "== %d" % total) + text[m.end():]
        open(TEST, "w", encoding="utf-8", newline="\n").write(text)
        print("tests/core/test_art_variants.gd 的对象数改成 %d" % total)


if __name__ == "__main__":
    main()
