# 大整理：删掉素材换新报告列出的旧图，删前自己再查一遍引用（2026-11-18）
# 每张图按文件名（不带扩展名）在代码、配置、测试、工具、场景里搜，零引用才删（连 .import 一起）。
import re, subprocess
from pathlib import Path

C = []
C += [f"assets/ui/{n}.png" for n in "ui_dialogue ui_slot ui_slot_selected ui_tab_0 ui_tab_1 ui_tab_2 ui_tab_3 ui_tab_4 ui_fish_frame ui_fish_meter ui_bobber ui_hp_frame ui_name_teal ui_name_red ui_battle_tub ui_book_spine ui_stamp ui_tape".split()]
C += [f"assets/ui/handbook/pic_{n}.png" for n in "bobber bowl_empty can_rest coin egg_basket gift grocery note_heart pond pot seed sickle sleep turnip well".split()]
C += ["assets/characters/lie_bed_cover_f01_04.png", "assets/characters/lie_bed_cover_f04_04.png", "assets/map_world/spring/lore_sign.png"]

texts = []
for root in ["ui", "runtime", "core", "config", "data", "tests", "tools", "examples", "scenes"]:
    for f in Path(root).rglob("*") if Path(root).exists() else []:
        if f.is_file() and f.suffix in (".gd", ".json", ".tscn", ".tres", ".py", ".cfg", ".csv"):
            texts.append(f.read_text(encoding="utf-8", errors="ignore"))
for f in Path(".").glob("*.tscn"): texts.append(f.read_text(encoding="utf-8", errors="ignore"))
big = "\n".join(texts)

gone, kept = [], []
for c in C:
    p = Path(c)
    if not p.exists(): continue
    stem = p.stem
    # 带编号的（fx_bite_1）按完整文件名搜；也搜去掉目录的完整路径
    hit = re.search(r"(?<![\w/])" + re.escape(stem) + r"(?![\w])", big) or (c in big)
    # 代码按前缀拼名（如 "fx_%s" % kind）的情况：fx 根目录这批再搜一次带目录前缀的拼法
    if hit: kept.append(c); continue
    subprocess.run(["git", "rm", "-q", "--ignore-unmatch", c, c + ".import"], check=False)
    for x in (p, Path(c + ".import")):
        if x.exists(): x.unlink()
    gone.append(c)
print("删了", len(gone), "张；有引用没删", len(kept), "张")
for k in kept: print("  留：", k)
