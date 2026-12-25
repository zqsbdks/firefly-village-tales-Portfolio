"""换了房子图以后，把各地图场景里房子下面“动画_smoke／steam／lamp”节点的位置按 build_map_art.gd 的 HOUSE_FX 重算（2026-11-17 房子重新设计）。
算法同 build_map_art.gd 的 _houses：位置 = ((x 比例 - 0.5) × 图宽, (y 比例 - 1) × 图高)，单位是房子图源像素（节点挂在房子精灵下面）。
用法（项目根目录）：uv run --offline --with pillow python -X utf8 tools/qa/walls_hitch/sync_smoke.py
"""
import glob
import re

from PIL import Image

src = open("tools/art/map_grid/build_map_art.gd", encoding="utf-8").read()
block = src[src.index("const HOUSE_FX := {"):]
block = block[:block.index("\n}") + 2]
fx = {}
for name, body in re.findall(r'"(house_[^"]+)": \[(\[.*?\])\]', block):
    fx[name] = [(k, float(x), float(y)) for k, x, y in re.findall(r'\["(\w+)", ([0-9.]+), ([0-9.]+), [0-9.]+\]', body)]
n = 0
for scene in glob.glob("tools/art/map_grid/scenes/*.tscn"):
    t = open(scene, encoding="utf-8").read()
    ids = dict(re.findall(r'\[ext_resource type="Texture2D" path="res://assets/map_world/spring/(house_[^"]+)\.png" id="([^"]+)"\]', t))
    ids = {v: k for k, v in ids.items()}
    changed = False
    for m in re.finditer(r'\[node name="(美术_房子_\d+)"[^\]]*\]\n(?:[^\[]*?)texture = ExtResource\("([^"]+)"\)', t):
        house = ids.get(m.group(2))
        if house not in fx:
            continue
        w, h = Image.open(f"assets/map_world/spring/{house}.png").size
        for kind, x, y in fx[house]:
            pat = re.compile(r'(\[node name="动画_%s" type="Node2D" parent="摆设/%s"[^\]]*\]\nposition = Vector2\()[^)]*(\))' % (kind, m.group(1)))
            new = "%g, %g" % ((x - 0.5) * w, round((y - 1.0) * h, 2))
            t2 = pat.sub(lambda mm: mm.group(1) + new + mm.group(2), t)
            if t2 != t:
                t, changed = t2, True
                n += 1
    if changed:
        open(scene, "w", encoding="utf-8").write(t)
        print(scene)
print("改了", n, "处")
