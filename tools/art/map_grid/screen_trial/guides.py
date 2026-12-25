# 一屏试做（2026-11-23）· 给 ChatGPT 上色用的参考图（做法同格子试验图 sheets.py / guides_v2.py）。
# 每张 12×8 个显示格、每格 128 像素（切出来一次缩成 64 = 游戏一格），1536×1024，一整幅连贯地面、不画格线。
#   gp1、gp2：草地 G 和石板广场 P 的交界（广场是草地里的不规则块）。
#   gw1、gw2：草地 G 和水 W 的交界，岸是石砌护岸 B：水在南（岸在北、石墙正面朝镜头）宽约 0.35 格，东西两岸 0.2 格，
#             水在北（岸在南）只剩 0.08 格的一道石沿；岸上再压 0.12 格的顶石；护岸外沿一条白浪花线。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/guides.py
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import tilelogic as TL  # noqa: E402
import sheets_base as SB  # noqa: E402

ROOT = HERE.parents[3]
RAW = ROOT / "art_work/screen_trial_20261123/raw"
COL = {"W": (70, 150, 200), "G": (111, 176, 74), "P": (206, 190, 158), "B": (128, 128, 128), "R": (205, 146, 82)}
FOAM = (250, 252, 255)
SB.RAW, SB.COL = RAW, COL
SHEETS = {
    "gp1": dict(pairs=[("G", "P")], gen="road", seed=31),
    "gp2": dict(pairs=[("G", "P")], gen="road", seed=32),
    "gw1": dict(pairs=[("W", "G")], gen="bank", seed=33),
    "gw2": dict(pairs=[("W", "G")], gen="bank", seed=34),
    # 第二轮：护岸加粗（样张里河边是一排大圆石）。宽度不能超出交界块（离分界线约半格），所以水侧最多 0.42、岸上 0.18。
    "gw3": dict(pairs=[("W", "G")], gen="bank", seed=35, thick=True),
    "gw4": dict(pairs=[("W", "G")], gen="bank", seed=36, thick=True),
    # 商店街全图（候选 A）：草地—土路、土路—石板广场
    "gr1": dict(pairs=[("G", "R")], gen="road", seed=41, kind="dirt"),
    "gr2": dict(pairs=[("G", "R")], gen="road", seed=42, kind="dirt"),
    "rp1": dict(pairs=[("R", "P")], gen="road", seed=43, kind="rp"),
    "rp2": dict(pairs=[("R", "P")], gen="road", seed=44, kind="rp"),
}
G = SB.G


KIND = {"road": "plaza"}


def derive(kind, m):
    if kind == "bank": return np.where(m, "W", "G")
    k = KIND.get("cur", "plaza")
    if k == "dirt": return np.where(m, "R", "G")
    if k == "rp": return np.where(m, "P", "R")
    return np.where(m, "P", "G")


SB.derive = derive


def add_band(name, thick=False):
    """护岸带：按参考图里实际画的水陆分界（带小弯）算离岸距离，画石墙正面、顶石和浪花线。"""
    img = np.asarray(Image.open(RAW / f"guide_{name}.png").convert("RGB")).copy()
    water = (img == COL["W"]).all(-1)
    dw = ndimage.distance_transform_edt(water)
    ds = ndimage.distance_transform_edt(~water)
    sm = ndimage.gaussian_filter(water.astype(np.float32), 10)
    gy, gx = np.gradient(sm)
    ny_ = gy / np.maximum(np.hypot(gx, gy), 1e-6)            # +1 = 水在南（岸在北，石墙正面朝镜头）
    if thick:
        width = np.clip(0.34 + 0.08 * ny_, 0.14, 0.42) * G
        band = (water & (dw <= width)) | (~water & (ds <= 0.18 * G))
    else:
        width = np.clip(0.2 + 0.15 * ny_, 0.08, 0.35) * G
        band = (water & (dw <= width)) | (~water & (ds <= 0.12 * G))
    foam = water & (dw > width) & (dw <= width + 5)
    img[band] = COL["B"]
    img[foam] = FOAM
    Image.fromarray(img).save(RAW / f"guide_{name}.png")
    lab = np.full(water.shape, "G", "<U1")
    lab[water] = "W"
    lab[band] = "B"
    np.save(RAW / f"guide_{name}_lab.npy", lab)


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    only = sys.argv[1:]
    for name, spec in SHEETS.items():
        if only and name not in only: continue
        KIND["cur"] = spec.get("kind", "plaza")
        sc, cls = SB.search(spec, {})
        c, f = SB.render(name, cls, spec["pairs"], spec["seed"])
        if spec["gen"] == "bank": add_band(name, spec.get("thick", False))
        tg = SB.targets(spec["pairs"])
        short = {f"{''.join(k[0])}{k[1]}{k[2] if len(k) == 3 else ''}": f"{({**c, **f}).get(k, 0)}/{v}" for k, v in tg.items() if ({**c, **f}).get(k, 0) < v}
        print(name, "得分", round(sc, 3), "还缺", short or "无")


if __name__ == "__main__":
    main()
