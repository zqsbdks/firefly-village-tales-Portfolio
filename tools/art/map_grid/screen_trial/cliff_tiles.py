# 商店街全图 · 土崖按格拼（2026-11-23 第十版，照星露谷的图块套件做法）。
# 件是 cliff_kit.py 从网页样板切的（assets/cliffkit/），每件高 6 行（崖沿行 E 上两行到下三行），按列摆：
#   石阶：左帮列（石阶路左边一列）放 SLM（左帮＋第一级），中间放 SM，最后一级和右帮放 SMR；路是石板用石阶，土路用木桩台阶。
#   错台：E 往东变一格的两列放 JD / JU；东头到河边放 END；其余放直崖 S（不和左边那件重复）。
# 挡路格：每列的崖面两行（E、E+1），石阶中间那几列不挡。
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import full_layout as FL  # noqa: E402

KIT = HERE / "assets/cliffkit"
T = 64


def render(W, H):
    kit = json.load(open(KIT / "kit.json", encoding="utf-8"))
    P, w0 = kit["pieces"], kit["win0"]
    cache = {}
    canvas = np.zeros((H * T, W * T, 4), np.float32)
    cls = FL.build_cls()
    feet, tops, block, used, ends = {}, {}, [], [], []
    last = {}

    def pick(typ, x):
        lst = P[typ]
        k = (x * 7 + len(used) * 3) % len(lst)
        if len(lst) > 1 and lst[k] == last.get(typ): k = (k + 1) % len(lst)
        last[typ] = lst[k]
        return lst[k]

    def put(typ, x, e):
        fn = pick(typ, x)
        used.append((typ, fn, x, e))
        if fn not in cache: cache[fn] = np.asarray(Image.open(KIT / fn).convert("RGBA"), np.float32)
        a = cache[fn]
        h, w = a.shape[:2]
        px, py = x * T, (e + w0) * T
        xa, ya, xb, yb = max(0, px), max(0, py), min(W * T, px + w), min(H * T, py + h)
        sub = a[ya - py:yb - py, xa - px:xb - px]
        dst = canvas[ya:yb, xa:xb]
        al = sub[..., 3:4] / 255
        da = dst[..., 3:4] / 255
        oa = al + da * (1 - al)
        dst[..., :3] = np.where(oa > 0, (sub[..., :3] * al + dst[..., :3] * da * (1 - al)) / np.maximum(oa, 1e-6), 0)
        dst[..., 3:4] = oa * 255

    def mark(name, x, e, wall=True):
        tops[(name, x)] = e * T
        if wall:
            feet[(name, x)] = (e + 2) * T
            block.extend([(x, e), (x, e + 1)])

    for cd in FL.CLIFFS:
        name = cd["name"]
        E = FL.cliff_edges()[name]
        sl = {a - 1: (a, b) for a, b in cd["stairs"]}
        x = cd["x0"]
        while x <= cd["x1"]:
            e = E[x]
            if x in sl:
                a, b = sl[x]
                kind = "stone" if cls[e - 1, a] == "P" else "log"
                put(f"SLM_{kind}", x, e)
                for xx in range(a + 1, b): put(f"SM_{kind}", xx, e)
                put(f"SMR_{kind}", b, e)
                mark(name, x, e)
                mark(name, b + 1, e)
                for xx in range(a, b + 1): mark(name, xx, e, wall=False)
                x = b + 2
                continue
            if x == cd["x1"] and cd.get("east") == "river" and "END" in P:
                put("END", x, e)
                mark(name, x, e)
                ends.append((x, e))
                x += 1
                continue
            if x + 1 <= cd["x1"] and E[x + 1] != E[x]:
                put("JD" if E[x + 1] > E[x] else "JU", x, e)
                mark(name, x, e)
                mark(name, x + 1, E[x + 1])
                x += 2
                continue
            put("S", x, e)
            mark(name, x, e)
            x += 1
    from collections import Counter
    print("崖件用了", dict(Counter(u[0] for u in used)), "种数", len({u[1] for u in used}))
    return canvas.clip(0, 255).astype(np.uint8), feet, tops, block, ends
