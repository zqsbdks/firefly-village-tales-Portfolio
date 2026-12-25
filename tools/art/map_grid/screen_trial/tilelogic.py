# 格子试验图（2026-11-22）· 图块拼法的公共规则：样板图（sheets.py）、切块（tiles.py）、拼地图（layout.py）都用这一份。
# 显示格错半格：块 (i, j) 的四个角是数据格 (i, j)、(i+1, j)、(i, j+1)、(i+1, j+1) 的中心（地图里块 (X, Y) 的四角是数据格 X-1..X、Y-1..Y，同 map_ground.gd）。
# 一块最多两类地形（a、b），块号 = 左上×8＋右上×4＋左下×2＋右下（1 = b）。
# 分界线只在块边正中（接口点）对准，到接口点时的走向固定：直边、圆角垂直于块边，斜边块 45°；块里面按随机曲线弯，两头弯度为零，所以任意同类块相邻都接得上。
# 拐角分两种：一般拐角走四分之一圆（“圆角”）；45° 台阶中间的拐角（顺着分界线前后两块都是相反的拐角）走直斜线（“斜边”），连起来是一条直的斜岸。
import numpy as np

MID = {"top": (0.5, 0.0), "bottom": (0.5, 1.0), "left": (0.0, 0.5), "right": (1.0, 0.5)}
NEI = {"top": (0, -1), "bottom": (0, 1), "left": (-1, 0), "right": (1, 0)}
SHARED = {frozenset(("top", "left")): (0.0, 0.0), frozenset(("top", "right")): (1.0, 0.0),
          frozenset(("bottom", "left")): (0.0, 1.0), frozenset(("bottom", "right")): (1.0, 1.0)}
CORNER_PT = {"tl": (0.0, 0.0), "tr": (1.0, 0.0), "br": (1.0, 1.0), "bl": (0.0, 1.0)}
STRAIGHT = {3: "下是b", 12: "上是b", 5: "右是b", 10: "左是b"}
OUTER = {1: "右下", 2: "左下", 4: "右上", 8: "左上"}          # 只有一个角是 b（b 凸出去的角）
INNER = {14: "右下", 13: "左下", 11: "右上", 7: "左上"}       # 三个角是 b（缺的那个角是 a，b 凹进去的角）


def bits(s):
    return {"tl": (s >> 3) & 1, "tr": (s >> 2) & 1, "bl": (s >> 1) & 1, "br": s & 1}


def nbits(s):
    return bin(s).count("1")


def crossed(s):
    c = bits(s)
    e = []
    if c["tl"] != c["tr"]: e.append("top")
    if c["tr"] != c["br"]: e.append("right")
    if c["bl"] != c["br"]: e.append("bottom")
    if c["tl"] != c["bl"]: e.append("left")
    return e


def kind(s):
    n = nbits(s)
    if n == 0: return "fill_a"
    if n == 4: return "fill_b"
    if n == 1: return "outer"
    if n == 3: return "inner"
    return "straight" if s in STRAIGHT else "diagonal"   # diagonal = 对角相接，不用


def tile_grid(cls, pairs, soft_jogs=False):
    """数据格类别图 cls（二维，字符）→ 每个显示块的信息：(i, j) -> dict(pair, state, kind, family) 或 dict(fill=类别)；
    出现三类地形或对角相接的块记进 bad。pairs 是允许的 (a, b) 对。块 (i, j) 用数据格 (i..i+1, j..j+1)。"""
    H, W = cls.shape
    info, bad = {}, []
    for j in range(H - 1):
        for i in range(W - 1):
            c4 = [cls[j, i], cls[j, i + 1], cls[j + 1, i], cls[j + 1, i + 1]]
            u = set(c4)
            if len(u) == 1:
                info[(i, j)] = dict(fill=c4[0])
                continue
            pr = next((p for p in pairs if set(p) == u), None)
            if pr is None:
                bad.append((i, j, "".join(sorted(u))))
                continue
            s = sum((c == pr[1]) << (3 - k) for k, c in enumerate(c4))
            k = kind(s)
            if k == "diagonal":
                bad.append((i, j, "对角"))
                continue
            info[(i, j)] = dict(pair=pr, state=s, kind=k)
    for (i, j), d in info.items():
        if d.get("kind") in ("outer", "inner"):
            links = []
            for e in crossed(d["state"]):
                dx, dy = NEI[e]
                n = info.get((i + dx, j + dy))
                if n and n.get("pair") == d["pair"] and n.get("kind") in ("outer", "inner") and n["kind"] != d["kind"]:
                    links.append(e)
            d["family"] = "chord" if len(links) == 2 else "round"
            d["links"] = links                       # 斜穿的块边（顺着分界线前后是相反拐角的那几条边）
            d["pattern"] = "dd" if len(links) == 2 else ("pp" if not links else "d_" + links[0])
        elif "state" in d:
            d["family"] = "straight"
            d["pattern"] = "straight"
    if soft_jogs:                                    # 第四版：孤立的单格进退（外拐角、内拐角各只连着对方）两块都用圆角块，进退成半格半径的 S 弯，
        jog = []                                     # 不用画成急弯的斜段端头块；连着好几级的斜岸（中间是斜边块）照旧
        for (i, j), d in info.items():
            if len(d.get("links", [])) == 1:
                dx, dy = NEI[d["links"][0]]
                n = info[(i + dx, j + dy)]
                if len(n.get("links", [])) == 1: jog.append(d)
        for d in jog:
            d["links"], d["family"], d["pattern"] = [], "round", "pp"
    return info, bad


def wiggle(rng, n, amp):
    t = np.linspace(0.0, 1.0, n)
    a = rng.uniform(-1, 1, 3) * amp * np.array([1.0, 0.45, 0.12]) * rng.uniform(0.35, 1.0)
    ph = rng.uniform(0, 2 * np.pi, 3)
    w = sum(a[k] * np.sin((k + 1) * np.pi * t + ph[k]) for k in range(3))
    return np.sin(np.pi * t) ** 2 * w                       # 两头为零、两头斜率为零


AMP = {"straight": 0.16, "round": 0.09, "chord": 0.08}


def boundary(s, family, rng, n=64, amp_scale=1.0):
    """块里的分界线（块内坐标 0..1，从第一个接口点到第二个），以及 b 那一侧的多边形。"""
    e = crossed(s)
    P, Q = np.array(MID[e[0]]), np.array(MID[e[1]])
    t = np.linspace(0.0, 1.0, n)
    if family in ("straight", "chord"):
        pts = P + (Q - P) * t[:, None]
        d = (Q - P) / np.linalg.norm(Q - P)
        nrm = np.tile(np.array([-d[1], d[0]]), (n, 1))
    else:
        C = np.array(SHARED[frozenset(e)])
        a0 = np.arctan2(*(P - C)[::-1])
        a1 = np.arctan2(*(Q - C)[::-1])
        da = (a1 - a0 + np.pi) % (2 * np.pi) - np.pi
        a = a0 + da * t
        nrm = np.stack([np.cos(a), np.sin(a)], 1)
        pts = C + 0.5 * nrm
    pts = pts + wiggle(rng, n, AMP[family] * amp_scale)[:, None] * nrm
    pts[0], pts[-1] = P, Q
    return pts, polygon_b(s, pts)


def perim(p):
    x, y = p
    if abs(y) < 1e-9: return x
    if abs(x - 1) < 1e-9: return 1 + y
    if abs(y - 1) < 1e-9: return 2 + (1 - x)
    return 3 + (1 - y)


def polygon_b(s, pts):
    c = bits(s)
    sP, sQ = perim(pts[0]), perim(pts[-1])
    order = [(0, "tl"), (1, "tr"), (2, "br"), (3, "bl")]

    def between(a, b):
        L = (b - a) % 4
        return [nm for d, nm in sorted(((sc - a) % 4, nm) for sc, nm in order) if 0 < d < L]

    fwd = between(sQ, sP)
    if all(c[k] for k in fwd):
        border = [CORNER_PT[k] for k in fwd]
    else:
        back = between(sP, sQ)[::-1]
        border = [CORNER_PT[k] for k in back]
    return np.concatenate([pts, np.array(border).reshape(-1, 2)], 0) if border else pts


def tile_mask(s, family, rng, size, ss=4, amp_scale=1.0):
    """块的 b 区域（size×size 布尔图），先放大 ss 倍画多边形再缩回、按一半取整。"""
    from PIL import Image, ImageDraw
    k = kind(s)
    if k == "fill_a": return np.zeros((size, size), bool), None
    if k == "fill_b": return np.ones((size, size), bool), None
    pts, poly = boundary(s, family, rng, amp_scale=amp_scale)
    big = size * ss
    im = Image.new("L", (big, big), 0)
    ImageDraw.Draw(im).polygon([tuple(p * big) for p in poly], fill=255)
    a = np.asarray(im, np.float32).reshape(size, ss, size, ss).mean((1, 3)) / 255.0
    return a >= 0.5, pts
