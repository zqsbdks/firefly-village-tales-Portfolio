# 五法对比共用试验包（2026-11-22，主管：同一屏用五种方法各做一版给用户比）：
# 出这一屏（镜头格中心 48,20、4 倍、1920×1080；画面左上角是格 (33, 11.5625)）的一比一色块布局图，每格 64 像素，不写字，
# 地形按北阶试做的结构：台上台下、南沿草唇、两行石墙面、三格石阶和两侧立柱、阶下落脚石板、土路、茶垄菜地、北池浅水深水。
# 输出到 F:/gg_api/验收证据/20261122_五法对比/共用/：
#   色块布局_48_20.png     格 x33～62、y11～28（30×18 格，1920×1152；画面里第 11 行只露下面 28 像素、第 28 行只露上面 28 像素）
#   色块布局_48_20.json    同上每格的类别名（方法 A、C 按它自动拼）
#   色块布局_画面对齐.png   直接和截图对齐的 1920×1080（从上图第 28 像素行起截）
# 图例和用法写在同目录 说明.md（手写维护，不由本脚本覆盖）。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/samples/five_methods_pack.py
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
OUT = Path("F:/gg_api/验收证据/20261122_五法对比/共用")
X0, Y0, NX, NY = 33, 11, 30, 18
PX = 64
COLORS = {
    "台上草地": "7cc35a", "台下草地": "4f9a3a", "土路": "d9a35a", "菜地": "8a5a32", "石板地": "9a9a9a",
    "石墙草唇": "c8e04a", "石墙面": "c9b28a", "石阶": "efe2bd", "挡墙立柱": "9c7a58", "落脚石板": "b5ada0",
    "浅水": "86cdee", "深水": "2f78b8",
}
# 北阶试做的结构（north_stairs_trial.gd / north_stairs_stage2.gd）
TOP_X0, TOP_X1, LIP = 4, 63, 21           # 台面 x4～63，第 21 行是南沿草唇，22、23 行石墙面
STAIR_X = 34                              # 34 挡墙立柱、35～37 石阶、38 挡墙立柱
LANDING = [(x, y) for x in (35, 36, 37) for y in (24, 25)]


def main():
    d = json.loads((ROOT / "tools/art/map_grid/layouts/shop_street.json").read_text(encoding="utf-8"))
    codes = d["codes"]
    meta = json.loads((ROOT / "assets/map_shop_street/spring/bank_regions.json").read_text(encoding="utf-8"))
    wet = {(x, int(k)) for k, (a, b) in meta["pond"].items() for x in range(a, b + 1)}
    px0, py0, px1, py1 = meta["pond_box"]
    grid = []
    for y in range(Y0, Y0 + NY):
        row = []
        for x in range(X0, X0 + NX):
            g = codes[d["rows"][y][x]]["ground"]
            upper = TOP_X0 <= x <= TOP_X1 and y < LIP
            if px0 <= x < px1 and py0 <= y < py1 and g in ("pond", "river"):
                g = "grass"                                    # 原北池水格按新形状重排
            if (x, y) in wet:
                inner = all((x + dx, y + dy) in wet for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                c = "深水" if inner else "浅水"
            elif TOP_X0 <= x <= TOP_X1 and LIP <= y <= LIP + 2:
                if x in (STAIR_X, STAIR_X + 4):
                    c = "挡墙立柱"
                elif STAIR_X < x < STAIR_X + 4:
                    c = "石阶"
                else:
                    c = "石墙草唇" if y == LIP else "石墙面"
            elif (x, y) in LANDING:
                c = "落脚石板"
            elif 35 <= x <= 39 and 24 <= y <= 26:
                c = "土路" if x <= 37 else "台下草地"           # 试做把原来的灰石板格改成土路（阶下）和草地
            elif g == "dirt":
                c = "土路"
            elif g == "soil":
                c = "菜地"
            elif g == "stone":
                c = "石板地"
            elif g in ("pond", "river"):
                c = "浅水" if g == "pond" else "深水"
            else:
                c = "台上草地" if upper else "台下草地"
            row.append(c)
        grid.append(row)
    img = np.zeros((NY * PX, NX * PX, 3), np.uint8)
    for j, row in enumerate(grid):
        for i, c in enumerate(row):
            img[j * PX:(j + 1) * PX, i * PX:(i + 1) * PX] = [int(COLORS[c][k:k + 2], 16) for k in (0, 2, 4)]
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(img).save(OUT / "色块布局_48_20.png")
    Image.fromarray(img[28:28 + 1080]).save(OUT / "色块布局_画面对齐.png")
    (OUT / "色块布局_48_20.json").write_text(json.dumps({"x0": X0, "y0": Y0, "w": NX, "h": NY, "px": PX, "colors": COLORS, "cells": grid},
                                                        ensure_ascii=False, indent=0), encoding="utf-8")
    print("色块布局好了", img.shape[1::-1], {c: sum(r.count(c) for r in grid) for c in COLORS})


if __name__ == "__main__":
    main()
