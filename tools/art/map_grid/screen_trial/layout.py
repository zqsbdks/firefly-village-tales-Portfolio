# 一屏试做（2026-11-23）· 格子布局：照一屏样张（F:/gg_api/验收证据/20261123_村中心效果图/一屏样张_01_广场.png）的商店街广场东半。
# 地图 32×19 格；样张的格 (sx, sy) 对应地图 (sx+4, sy+2)。数据格类别：G 草地  P 石板广场  W 水（泉川）。
# 广场和水之间至少隔一格草（一块里不出现三种地形）；石砌护岸画在草和水的交界上。
# 房子、神木、桥、码头、摊子等整张图的东西在 objects 里，按“底边中点”的格坐标摆，挡路按占地。
import numpy as np

W_, H_ = 32, 19
OX, OY = 4, 2


def build_cls():
    c = np.full((H_, W_), "G", "<U1")
    # 泉川：北段（桥以北）窄、南段宽
    for y in range(H_):
        if y <= 7: x0, x1 = 26, 28
        elif y <= 9: x0, x1 = 25, 28
        else: x0, x1 = 24, 27
        c[y, x0:x1 + 1] = "W"
    # 石板广场（样张 x 0.6..19、y 5..15.3）
    c[7:17, 5:23] = "P"
    c[6, 17:25] = "P"                       # 餐馆门前的石台，一直接到桥头
    c[7:9, 23] = "P"                        # 桥头
    for (x, y) in [(5, 7), (5, 16), (6, 16), (22, 16), (21, 16), (22, 15), (17, 6), (24, 6)]:
        c[y, x] = "G"                       # 圆一下四个角
    c[16, 9:12] = "G"                       # 南边一段草伸进来（样张左下）
    for (x, y) in [(5, 11), (5, 12), (8, 7), (9, 7), (22, 12), (22, 13), (14, 16), (15, 16)]:
        c[y, x] = "G"                       # 边上几处进退，广场不是方块
    c[6, 11:14] = "P"                       # 集会所门前石阶下多出一块
    # 桥头那两格 P 紧贴水：水往东让一格，保证 P 和 W 之间有草
    c[6:10, 24] = np.where(c[6:10, 24] == "W", "G", c[6:10, 24])
    c[6, 24] = "G"
    c[7:9, 24] = "G"
    return c


def build_cls2():
    """第二块（验证能不能推到整张图）：不画新图，同一套件拼一块形状完全不同的地方——
    S 形弯河（岸线斜着走、有凸角凹角）、两块不规则广场（左上一大块、右下一小块）。"""
    c = np.full((H_, W_), "G", "<U1")
    for y in range(H_):
        cx = 17.5 + 5.5 * np.sin((y - 2) / 16.0 * np.pi * 1.3)
        w = 2.0 + 0.6 * np.cos(y * 0.7)
        c[y, int(round(cx - w)):int(round(cx + w)) + 1] = "W"
    yy, xx = np.mgrid[0:H_, 0:W_]
    rng = np.random.default_rng(7)
    noise = rng.uniform(-0.25, 0.25, (H_, W_))
    blob1 = ((xx - 6.5) / 5.8) ** 2 + ((yy - 7.0) / 4.2) ** 2 + noise < 1.0
    blob2 = ((xx - 27.0) / 3.6) ** 2 + ((yy - 13.5) / 3.0) ** 2 + noise < 1.0
    water = c == "W"
    from scipy import ndimage
    near = ndimage.binary_dilation(water, np.ones((5, 5), bool))      # 广场离水至少两格
    c[(blob1 | blob2) & ~near] = "P"
    return clean(c)


def clean(c):
    """去掉单格的尖角和对角相接：反复把“一块里出现对角相接或三种地形”的那几格退成草地。"""
    import sys
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).parent))
    import tilelogic as TL
    for _ in range(20):
        info, bad = TL.tile_grid(c, PAIRS)
        if not bad: break
        for i, j, _k in bad:
            blk = c[j:j + 2, i:i + 2]
            if "P" in blk: blk[blk == "P"] = "G"
            else:
                blk[blk == "W"] = "G" if (blk == "W").sum() == 1 else "W"
    return c


PAIRS = [("G", "P"), ("W", "G")]


def check(c):
    """一块（2×2 数据格）里不能有三种地形、P 和 W 不相接、不对角相接。"""
    import sys
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).parent))
    import tilelogic as TL
    info, bad = TL.tile_grid(c, PAIRS)
    return bad


if __name__ == "__main__":
    c = build_cls()
    print("\n".join("".join(r) for r in c))
    print("问题块", check(c) or "无")
