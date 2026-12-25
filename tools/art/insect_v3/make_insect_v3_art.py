# -*- coding: utf-8 -*-
"""第三版虫子（docs/gameplay/虫子名单_v3.json，100 种）换进游戏用的图（2026-11-11，虫子会话）。

- 骨架：art_work/insect_rigs_v3/<编号>/（001 在 art_work/insect_trial_rigs_20261110/001/）的手工骨架和部件图，
  改名拷进 assets/items/insect_parts_v3/：insect_<编号>_rig*.png → insect_v3_<编号>_rig*.png，骨架 JSON 里的文件名跟着改。
  （不能直接放进旧的 assets/items/insect_parts/：旧名单的骨架也叫 insect_<编号>_rig.json，编号对的是旧名单，会串。）
- 图标、图鉴图、地图小图：从骨架的整只背面图（insect_<编号>_rig_whole.png）裁掉透明边、等比缩进方框居中：
  背包图标 128×128（留 6 像素）、图鉴图 512×512（留 24 像素）、地图上游走的小图 40×40（留 1 像素，底边对齐）。
  放 assets/items/insect_v3/insect_v3_<编号>_{icon,codex,map}.png，并登记进 assets/items/index.json（kind 为 insect_v3）。
- 能反复跑（2026-11-11 主管要求）：拼虫目录 art_work/insect_rigs_v3/ 有 .gdignore、游戏不读它，拼虫会话改了骨架，
  合并后重跑一次本脚本就把正式目录同步成最新：每只先删掉正式目录里拼虫目录已经没有的件（连同 .import），再整只覆盖；
  拼虫目录里有 001 就用它，没有才用试画目录。骨架引用的图拼虫目录里没有的，打印出来。
用法：uv run --offline --no-project --with pillow python -X utf8 tools/art/insect_v3/make_insect_v3_art.py
跑完用 Godot 导入一次新图（tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --editor --import），
导入顺手给别人目录生成的 .import、.uid 删掉；骨架图换了不改物品表。
- 可爱版（2026-11-12，docs/gameplay/虫子可爱版.md）：加 --style cute，从 art_work/insect_rigs_cute/<编号>/ 拼好的骨架生成，
  图放 assets/items/insect_v3_cute/、骨架放 assets/items/insect_parts_v3_cute/（文件名和写实版一样），登记 kind 为 insect_v3_cute；
  只处理拼好了骨架的那几种（可爱版分批画），游戏里没有可爱版的照旧用写实版。物品表不改：可爱版的路径按写实版的路径换目录得到。
"""
import io
import json
import os
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
ROSTER = ROOT / "docs/gameplay/虫子名单_v3.json"
RIGS = ROOT / "art_work/insect_rigs_v3"
TRIAL = ROOT / "art_work/insect_trial_rigs_20261110"
OUT_RIG = ROOT / "assets/items/insect_parts_v3"
OUT_ART = ROOT / "assets/items/insect_v3"
INDEX = ROOT / "assets/items/index.json"
SIZES = {"icon": (128, 6, "center"), "codex": (512, 24, "center"), "map": (40, 1, "bottom")}


def src_dir(no):
    if (RIGS / no / ("insect_%s_rig.json" % no)).exists():
        return RIGS / no
    return TRIAL / no


def sync_rig(no, name, src):
    """一只虫的骨架和部件图同步进正式目录；返回骨架引用了但拼虫目录里没有的图。"""
    old_prefix, new_prefix = "insect_%s_rig" % no, "insect_v3_%s_rig" % no
    rig = json.loads((src / ("%s.json" % old_prefix)).read_text(encoding="utf-8"))
    pngs = sorted(f for f in os.listdir(src) if f.startswith(old_prefix) and f.endswith(".png"))
    want = {f.replace(old_prefix, new_prefix, 1) for f in pngs} | {"%s.json" % new_prefix}
    for f in os.listdir(OUT_RIG):
        base = f[:-len(".import")] if f.endswith(".import") else f
        if f.startswith(new_prefix + "_") or f.startswith(new_prefix + "."):
            if base not in want:
                os.remove(OUT_RIG / f)
    for f in pngs:
        dst = OUT_RIG / f.replace(old_prefix, new_prefix, 1)
        if not dst.exists() or dst.read_bytes() != (src / f).read_bytes():
            shutil.copyfile(src / f, dst)
    missing = []
    for part in rig.get("parts", {}).values():
        if isinstance(part, dict) and isinstance(part.get("file"), str):
            if not (src / part["file"]).exists():
                missing.append(part["file"])
            part["file"] = part["file"].replace(old_prefix, new_prefix, 1)
    rig["v3_name"] = name
    (OUT_RIG / ("%s.json" % new_prefix)).write_text(json.dumps(rig, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    return missing


def fit(img, size, pad, align):
    box = img.getbbox()
    img = img.crop(box) if box else img
    room = size - 2 * pad
    k = min(room / img.width, room / img.height)
    w, h = max(1, round(img.width * k)), max(1, round(img.height * k))
    img = img.resize((w, h), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    y = (size - h) // 2 if align == "center" else size - pad - h
    out.alpha_composite(img, ((size - w) // 2, y))
    return out


def use_style(style):
    """--style cute：换成可爱版的源目录、输出目录和登记的 kind。"""
    global RIGS, TRIAL, OUT_RIG, OUT_ART, KIND
    if style == "cute":
        RIGS = TRIAL = ROOT / "art_work/insect_rigs_cute"
        OUT_RIG = ROOT / "assets/items/insect_parts_v3_cute"
        OUT_ART = ROOT / "assets/items/insect_v3_cute"
        KIND = "insect_v3_cute"


KIND = "insect_v3"


def main():
    use_style(sys.argv[sys.argv.index("--style") + 1] if "--style" in sys.argv else "real")
    roster = json.loads(ROSTER.read_text(encoding="utf-8"))["insects"]
    if KIND == "insect_v3_cute":
        roster = [row for row in roster if (RIGS / row["no"] / ("insect_%s_rig.json" % row["no"])).exists()]
    OUT_RIG.mkdir(parents=True, exist_ok=True)
    OUT_ART.mkdir(parents=True, exist_ok=True)
    index = json.loads(INDEX.read_text(encoding="utf-8"))
    # 新条目放回原来那批条目所在的位置（别的会话可能给登记表排过序，放回原位免得整份重排、合并时冲突）；
    # 原来没有的，按文件名插到排好序的位置。
    old_at = [i for i, f in enumerate(index["files"]) if f.get("kind") == KIND]
    index["files"] = [f for f in index["files"] if f.get("kind") != KIND]
    fresh = []
    problems = {}
    for row in roster:
        no, name = row["no"], row["name"]
        src = src_dir(no)
        missing = sync_rig(no, name, src)
        if missing:
            problems[no] = missing
        whole = Image.open(src / ("insect_%s_rig_whole.png" % no)).convert("RGBA")
        for use, (size, pad, align) in SIZES.items():
            file = "%s/insect_v3_%s_%s.png" % (OUT_ART.name, no, use)
            out = ROOT / "assets/items" / file
            buf = io.BytesIO()
            fit(whole, size, pad, align).save(buf, format="PNG")
            if not out.exists() or out.read_bytes() != buf.getvalue():  # 没变就不写，免得 Godot 重新导入
                out.write_bytes(buf.getvalue())
            fresh.append({"category": "虫子", "file": file, "item": name, "kind": KIND, "n": 1,
                                   "sheet": "insect_v3_%s.png" % no, "size": [size, size], "use": use})
    fresh.sort(key=lambda f: f["file"])
    if old_at:
        at = old_at[0]
    else:
        at = next((i for i, f in enumerate(index["files"]) if str(f.get("file", "")) > fresh[0]["file"]), len(index["files"])) if fresh else len(index["files"])
    index["files"][at:at] = fresh
    index["files"] = [dict(sorted(f.items())) for f in index["files"]]
    INDEX.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("第三版虫子图（%s）" % ("可爱版" if KIND == "insect_v3_cute" else "写实版"), len(roster), "种")
    for no, files in problems.items():
        print("  %s 骨架引用了拼虫目录里没有的图：%s" % (no, "、".join(files)))


if __name__ == "__main__":
    main()
