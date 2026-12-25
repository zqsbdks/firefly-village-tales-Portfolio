"""把界面走查的截图挑出来转成 JPG 放进 reports（2026-11-15 全面检查·界面）。

用法：uv run --offline --with pillow python -X utf8 tools/qa/ui_audit/pick_shots.py <走查输出目录 .test_runs/ui_audit> <reports 目录>
720 一组全收；其余分辨率、语言、字号只收几张代表。scan.json 一起拷过去。
"""
import glob
import os
import shutil
import sys

from PIL import Image

SRC, DST = sys.argv[1], sys.argv[2]
PICK = {
    "720d": None,  # 全收
    "720e": ["睡觉结算", "斗虫"],
    "720f": ["读档列表_有存档", "花火"],
    "1080": ["地图_顶栏快捷栏", "手记_背包_选中", "商店_mira", "对话_交谈_打完字", "图鉴_insect"],
    "1440": ["地图_顶栏快捷栏", "手记_背包_选中", "商店_mira", "对话_交谈_打完字", "图鉴_insect"],
    "900": ["地图_顶栏快捷栏", "手记_背包_选中"],
    "768": ["地图_顶栏快捷栏"],
    "scale08": ["商店_mira", "手记_背包_选中"],
    "font13": ["设置_display", "设置_keys", "手记_social", "手记_村民详情", "商店_mira"],
    "en": ["手记_背包_选中", "手记_social", "设置_pad", "商店_azhu", "对话_交谈_打完字", "图鉴_鱼详情", "手记_craft"],
    "ja": ["手记_背包_选中", "手记_social", "设置_pad", "商店_azhu", "对话_交谈_打完字", "设置_access"],
    "lang": ["标题_语言"],
}
OUT = {"720d": "720p", "720e": "720p", "720f": "720p", "1080": "1080p", "1440": "1440p", "900": "1600x900", "768": "1366x768",
       "scale08": "界面缩放80", "font13": "字号特大", "en": "英文", "ja": "日文", "lang": "英文"}

for d, keys in PICK.items():
    out = os.path.join(DST, OUT[d])
    os.makedirs(out, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(SRC, d, "*.png"))):
        name = os.path.basename(f)
        if keys is not None and not any(k in name for k in keys):
            continue
        Image.open(f).convert("RGB").save(os.path.join(out, name[:-4] + ".jpg"), quality=85)
    scan = os.path.join(SRC, d, "scan.json")
    if os.path.exists(scan) and d in ("720d", "en", "ja", "font13", "1080", "1440"):
        shutil.copy(scan, os.path.join(out, "scan.json" if d not in ("en", "ja") else "scan.json"))
for f in ["real_shipping_bin.png", "real_mira_grocery.png", "crop_bush.png"]:
    p = os.path.join(SRC, f)
    if os.path.exists(p):
        Image.open(p).convert("RGB").save(os.path.join(DST, "720p", "补_" + f[:-4] + ".jpg"), quality=85)
print("done")
