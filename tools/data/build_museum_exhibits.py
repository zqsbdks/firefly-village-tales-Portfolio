import json
# 用法：python -X utf8 tools/data/build_museum_exhibits.py（在项目根目录跑）。物品编号写物品表的 rid（和捐赠记录、钓鱼的鱼编号一致）。
ITEMS = json.load(open("config/items_v2.json", encoding="utf-8"))["items"]
RID = lambda n: str(ITEMS["fish_%02d_1" % n].get("rid", "fish_%02d_1" % n))
# 动法：swim 游、bottom 贴底、crawl 爬、hover 悬停、eel 扭动；深度 0 顶 1 底
M = {"bottom": [36,37,41,12,11,54], "crawl": [39], "hover": [40,38,49], "eel": [10,44,51,42]}
motion = {n: k for k, v in M.items() for n in v}
depth = {31:.3,32:.3,43:.2,29:.4,30:.4,53:.35,35:.45,33:.5,34:.5,45:.6,40:.45,42:.55,
         26:.5,27:.55,28:.45,50:.35,60:.4,52:.7,47:.85,48:.75,38:.5,49:.55,
         19:.2,18:.6,15:.35,16:.4,7:.45,8:.5,1:.4,4:.55,2:.45,3:.6,6:.45,55:.4,21:.45,13:.6,17:.55,20:.4,
         22:.5,23:.55,24:.6,57:.45,5:.45,14:.5,9:.8,25:.5,59:.45,56:.5,58:.6}
tanks = [
 ["ocean","wall",[0,0,30,3],"ocean",[33,34,35,29,30,31,32,43,53,42,45,40]],
 ["reef","large",[1,5,10,3],"reef",[26,27,28,38,47,48,49,52,54,50,60]],
 ["seabed","medium",[13,6,6,2],"seabed",[36,37,39,41,44,46,51]],
 ["river","large",[20,5,10,3],"river",[5,7,8,9,10,14,16,25,59]],
 ["stream","medium",[2,10,6,2],"stream",[1,2,3,4,6,12,55]],
 ["lake","medium",[10,10,6,2],"lake",[15,22,23,24,57]],
 ["pond","medium",[18,10,6,2],"pond",[11,13,17,18,19,20,21]],
 ["hotspring","small",[25,10,2,2],"hotspring",[56]],
 ["cave","small",[28,10,2,2],"cave",[58]],
]
out = {"schema": "museum_exhibits.v1", "date": "2026-11-16",
 "note": "博物馆参观式展区（docs/gameplay/博物馆展区.md）。cell 是展柜在房间里的格子 [dx, dy, 宽, 高]（相对房间左上，房间见 maps_interiors.py）；items 每件 [物品编号, 动法, 深度 0 顶 1 底]。动法：swim 游、bottom 贴底、crawl 爬、hover 悬停、eel 扭动、still 不动（以后虫、作物用）。",
 "kinds": {
   "wall": {"art": "", "water": [0.03, 0.22, 0.97, 0.82]},
   "large": {"art": "", "water": [0.04, 0.22, 0.96, 0.82]},
   "medium": {"art": "", "water": [0.05, 0.24, 0.95, 0.80]},
   "small": {"art": "", "water": [0.10, 0.20, 0.90, 0.62]}},
 "themes": {
   "ocean": {"map": "", "closeup": "", "water": "2f6f93", "deep": "143c5c"},
   "reef": {"map": "", "closeup": "", "water": "3a8ea0", "deep": "1d5470"},
   "seabed": {"map": "", "closeup": "", "water": "3f7f8c", "deep": "24485a"},
   "river": {"map": "", "closeup": "", "water": "5a9a8a", "deep": "2f5e5a"},
   "stream": {"map": "", "closeup": "", "water": "6fb3a6", "deep": "3a7468"},
   "lake": {"map": "", "closeup": "", "water": "5c9278", "deep": "2e5446"},
   "pond": {"map": "", "closeup": "", "water": "6a9a6a", "deep": "3a5a3c"},
   "hotspring": {"map": "", "closeup": "", "water": "8fa88c", "deep": "6a5a44"},
   "cave": {"map": "", "closeup": "", "water": "2a3a4a", "deep": "0e161e"}},
 "halls": [{"id": "fish", "area": "museum_aquarium", "room": "A", "cases": [
   {"id": t[0], "kind": t[1], "cell": t[2], "theme": t[3],
    "items": [[RID(n), motion.get(n, "swim"), depth.get(n, .5)] for n in t[4]]} for t in tanks]}]}
# 美术（2026-11-16 第二批起）：地图缸图、特写图由 art_work/museum_aquarium_20261116/process.py 处理进 assets，水面位置它量好写在 water_boxes.json。
import os
ART = "assets/map_interior/museum/aquarium/"
BOXES = json.load(open(ART + "water_boxes.json", encoding="utf-8")) if os.path.exists(ART + "water_boxes.json") else {}
for t, th in out["themes"].items():
    if os.path.exists(ART + t + ".png"): th["map"] = "res://" + ART + t + ".png"
    if os.path.exists(ART + "closeup_" + t + ".png"): th["closeup"] = "res://" + ART + "closeup_" + t + ".png"
    if t in BOXES: th["water_box"] = BOXES[t]
WIDTHS = json.load(open(ART + "closeup_widths.json", encoding="utf-8")) if os.path.exists(ART + "closeup_widths.json") else {}
for c in out["halls"][0]["cases"]:
    if c["theme"] in WIDTHS: c["closeup_width"] = WIDTHS[c["theme"]]   # 长卷特写拼出来的宽（特写世界的宽）
ids = [i[0] for c in out["halls"][0]["cases"] for i in c["items"]]
assert len(ids) == 60 == len(set(ids)), len(ids)
open("config/museum_exhibits.json", "w", encoding="utf-8").write(json.dumps(out, ensure_ascii=False, indent=1))
print("ok", len(ids))
