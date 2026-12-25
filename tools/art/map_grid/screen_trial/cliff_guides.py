# 商店街全图 · 土崖图块套件（2026-11-23 用户：“改成星露谷物语那样的”）· 给 ChatGPT 上色用的摆位参考图。
# 做法同地面交界块：参考图是平涂色块，网页照它一比一画成游戏地面，切块时按格子取。每张 12×8 显示格、每格 128 像素（切的时候一次缩成 64 = 游戏一格），1536×1024。
# 崖朝南正对镜头，崖面两格高（E、E+1 行），E-1 行是崖顶草地、E+2 行是崖脚草地；每列的崖沿行 E 只在两档间进退一格。
# 切出来的件（cliff_kit.py）：
#   S 直崖（1 列）、JD 往东低一格的错台（2 列）、JU 往东高一格的错台（2 列）、
#   SL/SM/SR 石阶左帮、中间（可重复）、右帮（石板路配石阶，土路配木桩台阶）、END 东头到河边收头。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/screen_trial/cliff_guides.py
import json
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
ROOT = HERE.parents[3]
RAW = ROOT / "art_work/screen_trial_20261123/raw"
C = 128
NX, NY = 12, 8
COL = {
    "G": (111, 176, 74),      # 草地
    "FU": (160, 104, 62),     # 崖面上半
    "FL": (124, 78, 46),      # 崖面下半
    "SD": (84, 52, 32),       # 崖侧面（错台凸出那段的端头、石阶两帮）
    "ST": (186, 186, 180),    # 石阶踏面
    "SR": (118, 118, 114),    # 石阶立面
    "LT": (196, 150, 92),     # 木桩台阶踏面（土）
    "LR": (112, 74, 42),      # 木桩台阶立面（横木）
    "P": (206, 190, 158),     # 石板路
    "R": (205, 146, 82),      # 土路
    "W": (70, 150, 200),      # 河水
    "B": (128, 128, 128),     # 石砌护岸
}
SIDE = 0.12                    # 侧面条宽（格）
# 每张：E 每列崖沿行；stairs：(左帮列, 中间起, 中间止, 右帮列, 种类)；water：从第几列起是河
SHEETS = {
    "k1": dict(E=[3, 3, 3, 2, 2, 2, 3, 3, 4, 4, 4, 3]),
    "k2": dict(E=[3, 4, 4, 4, 3, 3, 3, 2, 2, 3, 3, 3]),
    "k3": dict(E=[3] * 12, stairs=[(1, 2, 3, 4, "stone"), (7, 8, 9, 10, "log")]),
    "k4": dict(E=[3, 3, 4, 4, 4, 3, 3, 3, 3, 3, 3, 3], water=9),
}


def paint(name, spec):
    E = spec["E"]
    img = np.zeros((NY * C, NX * C, 3), np.uint8)
    img[:] = COL["G"]
    lab = np.full((NY * C, NX * C), "G", "<U2")

    def put(y0, y1, x0, x1, k):
        y0, y1, x0, x1 = (int(round(v)) for v in (y0, y1, x0, x1))
        img[y0:y1, x0:x1] = COL[k]
        lab[y0:y1, x0:x1] = k

    stair_cols = {}
    for (sl, m0, m1, sr, kind) in spec.get("stairs", []):
        for x in range(m0, m1 + 1): stair_cols[x] = kind
        road = "P" if kind == "stone" else "R"
        put(0, E[m0] * C, m0 * C, (m1 + 1) * C, road)                   # 台上的路
        put((E[m0] + 2) * C, NY * C, m0 * C, (m1 + 1) * C, road)        # 台下的路
    xw = spec.get("water", NX)
    for x in range(min(NX, xw)):
        e = E[x]
        if x in stair_cols:
            t, r = ("ST", "SR") if stair_cols[x] == "stone" else ("LT", "LR")
            n = 4                                                        # 两格高的崖面做 4 级
            for k in range(n):
                yy = e * C + k * (2 * C / n)
                put(yy, yy + 0.68 * (2 * C / n), x * C, (x + 1) * C, t)
                put(yy + 0.68 * (2 * C / n), yy + 2 * C / n, x * C, (x + 1) * C, r)
            continue
        put(e * C, (e + 1) * C, x * C, (x + 1) * C, "FU")
        put((e + 1) * C, (e + 2) * C, x * C, (x + 1) * C, "FL")
    # 错台：凸出那段（崖沿更靠南）的端头露一条侧面，从它的崖沿上一格到崖脚
    for x in range(min(NX, xw) - 1):
        a, b = E[x], E[x + 1]
        if a == b or x in stair_cols or x + 1 in stair_cols: continue
        if b > a:   # 东边凸出：东列左边一条
            put(a * C, (b + 2) * C, (x + 1) * C, (x + 1 + SIDE) * C, "SD")
        else:       # 西边凸出：西列右边一条
            put(b * C, (a + 2) * C, (x + 1 - SIDE) * C, (x + 1) * C, "SD")
    # 石阶两帮：左帮列的右边、右帮列的左边各一条侧面
    for (sl, m0, m1, sr, kind) in spec.get("stairs", []):
        put(E[sl] * C, (E[sl] + 2) * C, (sl + 1 - SIDE) * C, (sl + 1) * C, "SD")
        put(E[sr] * C, (E[sr] + 2) * C, sr * C, (sr + SIDE) * C, "SD")
    # 河：xw 列起是水，岸上 0.18 格、水里 0.34 格是石砌护岸（同地面护岸参考图）
    if xw < NX:
        put(0, NY * C, xw * C, NX * C, "W")
        put(0, NY * C, (xw - 0.18) * C, (xw + 0.34) * C, "B")
    Image.fromarray(img).save(RAW / f"cliffkit_{name}.png")
    np.save(RAW / f"cliffkit_{name}_lab.npy", lab[::2, ::2])          # 64 像素一格的标签（切块用）
    meta = dict(E=E, stairs=spec.get("stairs", []), water=spec.get("water"), cell=C, nx=NX, ny=NY)
    json.dump(meta, open(RAW / f"cliffkit_{name}.json", "w", encoding="utf-8"), ensure_ascii=False)


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    for name, spec in SHEETS.items():
        paint(name, spec)
        print("出了", f"cliffkit_{name}.png")


if __name__ == "__main__":
    main()
