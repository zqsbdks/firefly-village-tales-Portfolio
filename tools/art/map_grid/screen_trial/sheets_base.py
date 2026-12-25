# 一屏试做（2026-11-23）· 从格子试验图 sheets.py 原样拷来的样板布局搜索和画参考图（guides.py 改了地形、颜色、目录后调用）。
# 用法：由 guides.py 调用，不单独跑。
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).parent))
import tilelogic as TL  # noqa: E402

ROOT = Path(__file__).resolve().parents[4]
RAW = ROOT / "art_work/grid_trial_20261122/raw"
NX, NY, G = 12, 8, 128
COL = {"W": (70, 150, 200), "S": (234, 208, 142), "G": (111, 176, 74), "R": (205, 146, 82), "D": (58, 122, 50)}
SHEETS = {
    "bank1": dict(pairs=[("W", "S"), ("S", "G")], gen="bank", seed=11),
    "bank2": dict(pairs=[("W", "S"), ("S", "G")], gen="bank", seed=12),
    "bank3": dict(pairs=[("W", "S"), ("S", "G")], gen="bank", seed=15, extra=True),
    "road": dict(pairs=[("G", "R")], gen="road", seed=13),
    "lush2": dict(pairs=[("G", "D")], gen="lush", seed=16, extra=True),
    "lush": dict(pairs=[("G", "D")], gen="lush", seed=14),
}
NEED = {"straight": 4, "round": 2, "chord": 2}


def targets(pairs):
    t = {}
    for p in pairs:
        for s in TL.STRAIGHT: t[(p, s, "straight")] = NEED["straight"]
        for s in list(TL.OUTER) + list(TL.INNER):
            t[(p, s, "round")] = NEED["round"]
            t[(p, s, "chord")] = NEED["chord"]
        t[(p, "fill_b")] = 4
        if p[0] != "W": t[(p, "fill_a")] = 4
    return t


def count(info):
    c = {}
    for d in info.values():
        if "fill" in d: continue
        k = (d["pair"], d["state"], d["family"])
        c[k] = c.get(k, 0) + 1
    return c


def fills(info, pairs):
    c = {}
    for d in info.values():
        if "fill" not in d: continue
        for p in pairs:
            if d["fill"] == p[1]: c[(p, "fill_b")] = c.get((p, "fill_b"), 0) + 1
            if d["fill"] == p[0]: c[(p, "fill_a")] = c.get((p, "fill_a"), 0) + 1
    return c


def box(m, rng, w_rng, h_rng):
    H, W = m.shape
    w, h = rng.integers(*w_rng), rng.integers(*h_rng)
    x0, y0 = rng.integers(-1, W - w + 2), rng.integers(-1, H - h + 2)
    m[max(y0, 0):max(y0 + h, 0), max(x0, 0):max(x0 + w, 0)] = True


def diamond(m, rng, r_rng):
    H, W = m.shape
    r = rng.integers(*r_rng)
    cx, cy = rng.integers(0, W), rng.integers(0, H)
    yy, xx = np.mgrid[0:H, 0:W]
    m |= (np.abs(xx - cx) + np.abs(yy - cy)) <= r


def derive(kind, m):
    """底层掩码（水／土路／深草）→ 数据格类别图；岸边：离水一格以内（含斜角）是沙滩，再外是草。"""
    if kind == "bank":
        s1 = ndimage.binary_dilation(m, np.ones((3, 3), bool))
        return np.where(m, "W", np.where(s1, "S", "G"))
    return np.where(m, "R" if kind == "road" else "D", "G")


def seed_mask(kind, rng):
    H, W = NY + 1, NX + 1
    m = np.zeros((H, W), bool)
    if kind == "bank":
        for _ in range(rng.integers(2, 4)):
            (box(m, rng, (3, 8), (3, 6)) if rng.random() < 0.5 else diamond(m, rng, (2, 5)))
        if rng.random() < 0.7:                                   # 湖心岛：凸出的沙角、草角
            isl = np.zeros_like(m)
            (box(isl, rng, (3, 5), (3, 4)) if rng.random() < 0.5 else diamond(isl, rng, (1, 3)))
            m &= ~isl
    elif kind == "road":
        for _ in range(rng.integers(3, 6)):
            r = rng.random()
            if r < 0.45: box(m, rng, (1, 3), (3, 9)) if rng.random() < 0.5 else box(m, rng, (3, 9), (1, 3))
            elif r < 0.75: diamond(m, rng, (2, 4))
            else: box(m, rng, (3, 6), (3, 5))
    else:
        for _ in range(rng.integers(3, 6)):
            (box(m, rng, (2, 5), (2, 4)) if rng.random() < 0.5 else diamond(m, rng, (1, 3)))
    return m


def evaluate(kind, m, spec, tg, have):
    cls = derive(kind, m)
    info, bad = TL.tile_grid(cls, spec["pairs"])
    if bad: return -1.0, cls
    sc = score(info, bad, tg, have)
    f = fills(info, spec["pairs"])
    fk = [(k, v) for k, v in tg.items() if len(k) == 2]
    fill_ok = sum(min(f.get(k, 0) + have.get(k, 0), v) for k, v in fk) / max(sum(v for _, v in fk), 1)
    return sc + 0.1 * fill_ok, cls


def mutate(m, rng):
    m = m.copy()
    H, W = m.shape
    r = rng.random()
    x, y = rng.integers(0, W), rng.integers(0, H)
    if r < 0.5: m[y, x] = ~m[y, x]
    elif r < 0.8: m[y:y + 2, x:x + 2] = ~m[y, x]
    else:
        d = np.zeros_like(m)
        diamond(d, rng, (1, 3))
        m = (m | d) if rng.random() < 0.5 else (m & ~d)
    return m


def score(info, bad, tg, have):
    if bad: return -1.0
    c = count(info)
    tot = got = 0.0
    for k, v in tg.items():
        need = max(v - have.get(k, 0), 0)
        if need == 0: continue
        n = c.get(k, 0) if len(k) == 3 else 0
        tot += need
        got += min(n, need)
    return got / tot if tot else 1.0


def search(spec, have, restarts=10, steps=2000):
    """随机起点＋逐格爬山：每步翻一格、一个 2×2 或加减一个小菱形，得分不降就留下。"""
    rng = np.random.default_rng(spec["seed"])
    tg = targets(spec["pairs"])
    best = (-2.0, None)
    for _ in range(restarts):
        m = seed_mask(spec["gen"], rng)
        sc, cls = evaluate(spec["gen"], m, spec, tg, have)
        for _ in range(steps):
            m2 = mutate(m, rng)
            sc2, cls2 = evaluate(spec["gen"], m2, spec, tg, have)
            if sc2 >= sc: m, sc, cls = m2, sc2, cls2
        if sc > best[0]: best = (sc, cls)
    return best


def render(name, cls, pairs, seed):
    info, bad = TL.tile_grid(cls, pairs)
    assert not bad, bad
    rng = np.random.default_rng(seed + 1000)
    img = np.zeros((NY * G, NX * G, 3), np.uint8)
    tiles = []
    for j in range(NY):
        for i in range(NX):
            d = info[(i, j)]
            if "fill" in d:
                img[j * G:(j + 1) * G, i * G:(i + 1) * G] = COL[d["fill"]]
                tiles.append(dict(i=i, j=j, fill=d["fill"]))
                continue
            m, _ = TL.tile_mask(d["state"], d["family"], rng, G)
            a, b = d["pair"]
            img[j * G:(j + 1) * G, i * G:(i + 1) * G] = np.where(m[..., None], np.array(COL[b], np.uint8), np.array(COL[a], np.uint8))
            tiles.append(dict(i=i, j=j, pair="".join(d["pair"]), state=d["state"], kind=d["kind"], family=d["family"]))
    RAW.mkdir(parents=True, exist_ok=True)
    Image.fromarray(img).save(RAW / f"guide_{name}.png")
    json.dump(dict(name=name, nx=NX, ny=NY, g=G, cls=["".join(r) for r in cls], tiles=tiles),
              open(RAW / f"guide_{name}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    # 自查用：叠格线和块号（不给网页）
    dbg = Image.fromarray(img).resize((NX * 64, NY * 64), Image.NEAREST)
    dr = ImageDraw.Draw(dbg)
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 11)
    except OSError:
        font = None
    for t in tiles:
        x, y = t["i"] * 64, t["j"] * 64
        dr.rectangle([x, y, x + 63, y + 63], outline=(60, 60, 60))
        if "state" in t:
            dr.text((x + 3, y + 2), f"{t['pair']}{t['state']}{ {'straight': '直', 'round': '圆', 'chord': '斜'}[t['family']]}", fill=(0, 0, 0), font=font)
    dbg.save(RAW / f"guide_{name}_自查.png")
    return count(info), fills(info, pairs)


def main():
    have_bank = {}
    for name, spec in SHEETS.items():
        if spec.get("extra"): continue
        have = have_bank if spec["gen"] == "bank" else {}
        sc, cls = search(spec, have)
        c, f = render(name, cls, spec["pairs"], spec["seed"])
        if spec["gen"] == "bank":
            for k, v in list(c.items()) + list(f.items()): have_bank[k] = have_bank.get(k, 0) + v
        tg = targets(spec["pairs"])
        tot = dict(have_bank) if spec["gen"] == "bank" else {**c, **f}
        short = {f"{''.join(k[0])}{k[1]}{k[2] if len(k) == 3 else ''}": f"{tot.get(k, 0)}/{v}" for k, v in tg.items() if tot.get(k, 0) < v}
        print(name, "得分", round(sc, 3), "\n".join("  " + r for r in cls.astype(object).sum(1)), "\n  还缺", short or "无")


def extra(name):
    """按已切好、验收合格的块数（tiles.json）补一张样板：每种拐角凑到 3 块、直边凑到 5 块。"""
    cat = json.load(open(Path(__file__).parent / "assets/spring/tiles.json", encoding="utf-8"))
    spec = SHEETS[name]
    have = {}
    for p, st in cat["pairs"].items():
        for s, fam in st.items():
            for f, v in fam.items():
                have[((p[0], p[1]), int(s), f)] = len(v)
    for k in list(have):
        pass
    NEED.update(straight=5, round=3, chord=3)
    sc, cls = search(spec, have, restarts=12, steps=2500)
    c, f = render(name, cls, spec["pairs"], spec["seed"])
    tg = targets(spec["pairs"])
    short = {f"{''.join(k[0])}{k[1]}{k[2] if len(k) == 3 else ''}": f"{have.get(k, 0)}+{c.get(k, 0)}/{v}" for k, v in tg.items() if len(k) == 3 and have.get(k, 0) + c.get(k, 0) < v}
    print(name, "得分", round(sc, 3), "\n".join("  " + r for r in cls.astype(object).sum(1)), "\n  还缺", short or "无")


def rerender():
    """只按已存的布局重画（改了弯法时用，不重新搜索）。"""
    for name, spec in SHEETS.items():
        if not (RAW / f"guide_{name}.json").exists(): continue
        d = json.load(open(RAW / f"guide_{name}.json", encoding="utf-8"))
        cls = np.array([list(r) for r in d["cls"]])
        render(name, cls, spec["pairs"], spec["seed"])
    print("重画好了")


if __name__ == "__main__":
    if "render" in sys.argv[1:]: rerender()
    elif "extra" in sys.argv[1:]: extra(sys.argv[-1])
    else: main()
