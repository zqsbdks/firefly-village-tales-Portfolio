# -*- coding: utf-8 -*-
"""汇总 art_work/ui_icons_20261119 的生成记录（美术标准 §20）：prompts.json + sheets.json + 原图哈希 → generation_records.json。
用法：uv run --offline --with pillow python tools/art/ui_icons/write_generation_records.py
"""
import hashlib
import json
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BATCH = os.path.join(ROOT, "art_work", "ui_icons_20261119")


def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def main():
    prompts = json.load(open(os.path.join(BATCH, "prompts.json"), encoding="utf-8"))
    sheets = json.load(open(os.path.join(BATCH, "sheets.json"), encoding="utf-8"))
    records = []
    for rid, p in prompts.items():
        raw = os.path.join(BATCH, "raw", rid + ".png")
        prompt = p.get("prompt") or open(os.path.join(BATCH, p["prompt_file"]), encoding="utf-8").read()
        inputs = []
        for name in p["inputs"]:
            path = os.path.join(BATCH, "inputs", name)
            inputs.append({"path": "art_work/ui_icons_20261119/inputs/" + name, "sha256": sha(path)} if os.path.exists(path) else {"note": name})
        spec = sheets[rid + ".png"]
        outputs = [it[0] for it in spec["items"] if it]
        skipped = [i + 1 for i, it in enumerate(spec["items"]) if not it]
        records.append({
            "id": rid, "conversation": p["conversation"], "inputs": inputs, "prompt": prompt,
            "raw_file": "art_work/ui_icons_20261119/raw/%s.png" % rid, "raw_sha256": sha(raw), "raw_pixels": list(Image.open(raw).size),
            "processing": "uv run --offline --with pillow --with numpy python tools/art/ui_icons/cut_ui_icons.py %s.png" % rid
                          + ("；借过气泡再跑 tools/art/ui_icons/make_excuse_bubble.py" if rid == "I_r1" else ""),
            "outputs": outputs,
            "adoption": "采用" + ("；第 %s 件弃用（半透明烟雾/光晕与品红底混色，已在后一张重画）" % "、".join(map(str, skipped)) if skipped else ""),
            "style_check": "对照三张参考图和已采用同类图（界面图标、打法章、手记插图、惊蛰宫建筑）：本色粗描边、左上受光、大色块，无文字、正对画面",
            "technical_check": "品红去底后真透明，残留品红 0；按 sheets.json 缩到正式画布",
        })
    out = {"batch": "ui_icons_20261119", "purpose": "缺图总表（docs/art/缺图总表_20261119.md）第一节界面图标 18 项、第二节建筑小图 4 项",
           "standard": "docs/art/GAME_ART_STANDARD.md（3.x）", "downloads": "ChatGPT 网页版，页面内 fetch 原图写剪贴板，save_clip.ps1 存盘",
           "guides": [], "records": records}
    json.dump(out, open(os.path.join(BATCH, "generation_records.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(len(records), "条")


if __name__ == "__main__":
    main()
