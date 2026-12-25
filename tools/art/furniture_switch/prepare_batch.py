"""家具开关出图准备（2026-11-16）：按 batch.json 把名单分成几组，每组一个目录（refs/ 放三张参考图和垫好品红底的原图，任务说明.md），给 Codex 出图用。
用法：uv run --offline --with pillow python tools/art/furniture_switch/prepare_batch.py <输出根目录> <组数>
"""
import json, shutil, sys, os
from PIL import Image

ROOT, GROUPS = sys.argv[1], int(sys.argv[2])
batch = json.load(open("tools/art/furniture_switch/batch.json", encoding="utf-8"))["items"]
REFS = ["01_基础画风.png", "02_自然与物产.png", "03_器具与用品.png"]
HEAD = open("tools/art/furniture_switch/task_head.md", encoding="utf-8").read()
for g in range(GROUPS):
    part = batch[g::GROUPS]
    d = os.path.join(ROOT, "furn_switch_g%d" % (g + 1))
    os.makedirs(os.path.join(d, "refs"), exist_ok=True)
    os.makedirs(os.path.join(d, "raw"), exist_ok=True)
    for r in REFS: shutil.copy("docs/art/references/" + r, os.path.join(d, "refs", r))
    lines = []
    for i, it in enumerate(part, 1):
        im = Image.open(it["master"]).convert("RGBA")
        if im.width < 200:  # 没有母版的（地图版很小）先放大 4 倍给它看
            im = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
        pad = 40
        bg = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad), (255, 0, 255, 255))
        bg.alpha_composite(im, (pad, pad))
        bg.convert("RGB").save(os.path.join(d, "refs", "品红底_%s.png" % it["id"]))
        lines.append("%d. %s → %s。参考 refs/品红底_%s.png，存 raw/%s_%s.png" % (i, it["id"], it["want"], it["id"], it["id"], it["state"]))
    open(os.path.join(d, "任务说明.md"), "w", encoding="utf-8").write(HEAD.replace("{DIR}", d.replace("\\", "/")).replace("{N}", str(len(part))).replace("{LIST}", "\n".join(lines)))
    print(d, len(part))
