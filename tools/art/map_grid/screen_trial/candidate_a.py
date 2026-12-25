# 商店街全图（2026-11-23 用户定布局照候选 A）· 从候选 A 草图逐格读回格子数据。
# 候选 A 是 11-22 反重力出的草图（F:/gg_api/验收证据/20261122_布局候选/候选A_草图.png），只有图没有数据文件；
# 草图 96×76 格、每格 14 像素、左上角在 (28, 72)，右边图例 25 种颜色。每格取内部像素里出现最多、最接近图例的颜色。
# 出：art_work/screen_trial_20261123/candidate_a_grid.json（每行一个字符串，字母见 CLASSES）和 自查图。
# 用法：uv run --offline --with pillow --with numpy python tools/art/map_grid/screen_trial/candidate_a.py
import json
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
ROOT = HERE.parents[3]
SRC = Path("F:/gg_api/验收证据/20261122_布局候选/候选A_草图.png")
OUT = ROOT / "art_work/screen_trial_20261123"
NX, NY, C, X0, Y0 = 96, 76, 14, 28, 72
# 图例顺序（字母, 名字, 能不能走）
CLASSES = [("g", "草地", 1), ("h", "高台草地+1", 1), ("l", "下沉草地-1", 1), ("k", "樱花坡/公园草地", 1), ("r", "土路/巷道/院地", 1),
           ("p", "石板街/广场/参道", 1), ("m", "早市/节日用地", 1), ("t", "石阶", 1), ("e", "门前格/出口格", 1), ("b", "桥", 1),
           ("f", "菜园/茶园", 1), ("s", "河湾沙岸", 1), ("w", "浅水（可钓鱼）", 0), ("W", "深水", 0), ("c", "石垣/台地坎壁", 0),
           ("F", "外围收边林", 0), ("v", "绿篱/灌木/石组", 0), ("T", "景观树/神木/樱花", 0), ("x", "设施/围栏/灯/椅", 0),
           ("n", "石板设施（告示板）", 0), ("S", "店铺建筑", 0), ("H", "住家建筑", 0), ("B", "公共建筑", 0), ("K", "工坊建筑", 0), ("D", "建筑南门", 0)]


def legend(a):
    """图例色块：x 1394..1414，第一行中心 y≈109，行距 20。"""
    cols = []
    for k in range(len(CLASSES)):
        y = round(72 + 37 + k * 20.0)
        sw = a[y - 3:y + 4, 1398:1410].reshape(-1, 3)
        cols.append(np.median(sw, 0))
    return np.array(cols)


def main():
    a = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    pal = legend(a)
    grid, conf = [], []
    for j in range(NY):
        row = ""
        for i in range(NX):
            px = a[Y0 + j * C + 2:Y0 + (j + 1) * C - 2, X0 + i * C + 2:X0 + (i + 1) * C - 2].reshape(-1, 3)
            d = ((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
            best = d.argmin(1)
            ok = d.min(1) < 30 ** 2                                  # 和图例颜色接近的像素才算（字、圈、线不算）
            if ok.any():
                k = np.bincount(best[ok], minlength=len(pal)).argmax()
                conf.append(ok.mean())
            else:
                k = 0
                conf.append(0.0)
            row += CLASSES[k][0]
        grid.append(row)
    OUT.mkdir(parents=True, exist_ok=True)
    json.dump(dict(src=str(SRC), nx=NX, ny=NY, classes=[list(c) for c in CLASSES], grid=grid),
              open(OUT / "candidate_a_grid.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    img = np.zeros((NY, NX, 3), np.uint8)
    for j, row in enumerate(grid):
        for i, ch in enumerate(row):
            img[j, i] = pal[[c[0] for c in CLASSES].index(ch)]
    Image.fromarray(img).resize((NX * 8, NY * 8), Image.NEAREST).save(OUT / "candidate_a_读回自查.png")
    from collections import Counter
    cnt = Counter("".join(grid))
    print("读回", NX, "×", NY, "；各类格数", {CLASSES[[c[0] for c in CLASSES].index(k)][1]: v for k, v in cnt.most_common()})
    print("低把握的格（图例色像素不到两成）", sum(1 for c in conf if c < 0.2))


if __name__ == "__main__":
    main()
