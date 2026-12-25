# 图块接缝工具（2026-11-22 北阶试做第二关）：只做切框、拼接、遮罩，不画新东西（所有材质来自 ChatGPT 网页母版）。
# - min_cut_join(left, right, band)：两张同高的图在交叠带里沿颜色差最小的竖路径拼起来（走石缝、草叶的暗线），不羽化、不叠影。
# - wang_strip(material, length, patch_at, patch_w)：从一条长材质切出一段长 length 的横条，左右两头都换成同一块“接口补丁”的两半，
#   这样任何两段（同一段或不同段）首尾相接都是连续的原图（补丁左半接右半）。竖条用 transpose 后调用。
import numpy as np


def _seam(cost: np.ndarray, lo: int, hi: int) -> np.ndarray:
    """cost: H×W 的代价，返回每行的切点（lo ≤ p < hi），相邻行最多差 1。"""
    H, W = cost.shape
    acc = np.full((H, W), np.inf)
    acc[0, lo:hi] = cost[0, lo:hi]
    back = np.zeros((H, W), dtype=np.int32)
    for y in range(1, H):
        for x in range(lo, hi):
            best = acc[y - 1, x]
            bx = x
            for dx in (-1, 1):
                nx = x + dx
                if lo <= nx < hi and acc[y - 1, nx] < best:
                    best = acc[y - 1, nx]
                    bx = nx
            acc[y, x] = cost[y, x] + best
            back[y, x] = bx
    path = np.zeros(H, dtype=np.int32)
    path[-1] = lo + int(np.argmin(acc[-1, lo:hi]))
    for y in range(H - 1, 0, -1):
        path[y - 1] = back[y, path[y]]
    return path


def _edges(a: np.ndarray) -> np.ndarray:
    """描边、石缝这类深色细线的强度（亮度的局部起伏），切口尽量不横穿它们。"""
    g = a[..., :3].astype(np.float32).mean(-1)
    e = np.zeros_like(g)
    e[1:-1, 1:-1] = np.abs(4 * g[1:-1, 1:-1] - g[:-2, 1:-1] - g[2:, 1:-1] - g[1:-1, :-2] - g[1:-1, 2:])
    return e


def _lum(a: np.ndarray) -> np.ndarray:
    l = a[..., :3].astype(np.float32) @ np.array([0.3, 0.55, 0.15], np.float32)
    return np.where(a[..., 3] > 100, l, 255.0)          # 透明处当亮（不当石缝）


def _seam_joint(a: np.ndarray, b: np.ndarray, keep: int) -> np.ndarray:
    """“走石缝”的切口：左边取 a、右边取 b。切口竖着走时贴着 a 或 b 的深色竖缝（a 在切口左边那列暗、或 b 在切口那列暗），
    横着走时贴着深色横缝（上一行 b 暗、或这一行 a 暗），这样每块石头整块来自一边、边界是原图的石缝，不会出现半块石头。"""
    H, W = a.shape[:2]
    La, Lb = _lum(a), _lum(b)
    col = ((a[..., :3].astype(np.float32) - b[..., :3].astype(np.float32)) ** 2).sum(-1) / 3000.0
    v = np.full((H, W), 1e6, np.float32)                 # 第 x 列开始取 b 的代价
    v[:, 1:] = np.minimum(La[:, :-1], Lb[:, 1:]) / 255.0 * 4.0 + col[:, 1:] * 0.5
    acc = np.full((H, W), np.inf, np.float32)
    acc[0, keep:W - keep] = v[0, keep:W - keep]
    back = np.zeros((H, W), np.int32)
    for y in range(1, H):
        hcost = np.minimum(Lb[y - 1], La[y]) / 255.0 * 2.0 + 0.15   # 在 y-1、y 两行之间横着走一格的代价
        P = np.concatenate([[0.0], np.cumsum(hcost)])                 # P[x]：0..x-1 列之和
        prev = acc[y - 1]
        # 从左边来（x' ≤ x）：prev[x'] + P[x] - P[x']；从右边来（x' ≥ x）：prev[x'] + P[x'] - P[x]
        lm = prev - P[:W]
        best_l = np.minimum.accumulate(lm)
        arg_l = np.zeros(W, np.int32)
        cur = 0
        for x in range(W):
            if lm[x] <= lm[cur]: cur = x
            arg_l[x] = cur
        rm = prev + P[:W]
        best_r = np.minimum.accumulate(rm[::-1])[::-1]
        arg_r = np.zeros(W, np.int32)
        cur = W - 1
        for x in range(W - 1, -1, -1):
            if rm[x] <= rm[cur]: cur = x
            arg_r[x] = cur
        from_l = best_l + P[:W]
        from_r = best_r - P[:W]
        use_l = from_l <= from_r
        acc[y] = np.where(use_l, from_l, from_r) + v[y]
        back[y] = np.where(use_l, arg_l, arg_r)
        acc[y, :keep] = np.inf
        acc[y, W - keep:] = np.inf
    path = np.zeros(H, np.int32)
    path[-1] = int(np.argmin(acc[-1]))
    for y in range(H - 1, 0, -1):
        path[y - 1] = back[y, path[y]]
    return path


def joint_join(left: np.ndarray, right: np.ndarray, band: int, keep: int = 2) -> np.ndarray:
    """同 min_cut_join，但切口走石缝（_seam_joint）：拼两段不同位置的石墙时不出半块石头。"""
    a = left[:, -band:]
    b = right[:, :band]
    path = _seam_joint(a, b, keep)
    mid = np.empty_like(a)
    for y in range(a.shape[0]):
        p = path[y]
        mid[y, :p] = a[y, :p]
        mid[y, p:] = b[y, p:]
    return np.concatenate([left[:, :-band], mid, right[:, band:]], axis=1)


def min_cut_join(left: np.ndarray, right: np.ndarray, band: int, keep: int = 2, lam: float = 2.0) -> np.ndarray:
    """left 的最后 band 列和 right 的最前 band 列重叠；交叠里每行沿“颜色差＋横穿描边的代价”最小的竖路径切开。
    keep：两头各留几列不动（保证外沿是原图）。lam：横穿描边的惩罚（0 = 只看颜色差）。"""
    a = left[:, -band:].astype(np.float32)
    b = right[:, :band].astype(np.float32)
    cost = ((a[..., :3] - b[..., :3]) ** 2).sum(-1) + 4000.0 * np.abs(a[..., 3] - b[..., 3]) / 255.0
    if lam > 0:
        cost += lam * (_edges(left[:, -band:]) + _edges(right[:, :band])) ** 2
    path = _seam(cost, keep, band - keep)
    mid = np.empty_like(a)
    for y in range(a.shape[0]):
        p = path[y]
        mid[y, :p] = a[y, :p]
        mid[y, p:] = b[y, p:]
    min_cut_join.last_cost = float(np.mean([cost[y, path[y]] for y in range(a.shape[0])]))   # 切口平均代价，挑参数用
    return np.concatenate([left[:, :-band], mid.astype(left.dtype), right[:, band:]], axis=1)


def wang_strip(material: np.ndarray, start: int, length: int, patch: np.ndarray, band: int = 14) -> np.ndarray:
    """material[:, start:start+length] 当主体，左头接 patch 的右半、右头接 patch 的左半（各用 band 宽的最小差切口）。
    patch 宽 2h：段与段相接处正好是 patch 左半接右半（原图连续）。"""
    h = patch.shape[1] // 2
    body = material[:, start:start + length]
    assert body.shape[1] == length, (body.shape, length)
    left_part = patch[:, h:]                 # 段的最左 h 列
    right_part = patch[:, :h]                # 段的最右 h 列
    # 左头：patch 右半（h 列）后面接主体，交叠 band 列：主体从第 h-band 列开始和 patch 右半最后 band 列重叠
    lead = min_cut_join(left_part, body[:, h - band:], band)
    seg = lead[:, :length - h]               # 到主体右头之前
    # 右头：seg 的最后 band 列和 patch 左半前 band 列重叠
    tail_src = np.concatenate([seg, body[:, length - h:length - h + 0]], axis=1)
    out = min_cut_join(np.concatenate([seg, body[:, seg.shape[1]:length - h + band]], axis=1), right_part, band)
    out = out[:, :length]
    assert out.shape[1] == length, out.shape
    return out


def check_loop(strip_a: np.ndarray, strip_b: np.ndarray) -> float:
    """a 的最后一列和 b 的第一列的平均色差（越小越连续），用来自查。"""
    x = strip_a[:, -1, :3].astype(np.float32)
    y = strip_b[:, 0, :3].astype(np.float32)
    m = (strip_a[:, -1, 3] > 128) & (strip_b[:, 0, 3] > 128)
    return float(np.abs(x - y)[m].mean()) if m.any() else 0.0
