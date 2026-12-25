# -*- coding: utf-8 -*-
"""斗虫对局节奏的改前改后对比（2026-11-16 节奏会话）。

吃 tools/test/battle_species_sim.gd 的输出（口径和 2026-11-12 一样：7 级野生个体、全部成虫种两两各 1 局），
比 battle_species_compare.py 多出：时长的中位、最短、最长和按秒分档，16 类对 16 类的胜率梯度对比。

用法：python tools/qa/battle_pace/summary.py <meta.tsv> --before <改前结果…> [--after <改后结果…>] [--bugs 虫名,虫名]
  每对局数是 1 时每行就是一局；多于 1 局时时长按每对的平均算，最短最长取每对记下的最短最长。
  只给 --before 就只出一列。两边配对不一样多时只比两边都有的配对。
"""
import io, json, os, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))


def read_meta(path):
    meta = {}
    for line in io.open(path, encoding="utf-8"):
        c = line.rstrip("\n").split("\t")
        if len(c) >= 4:
            meta[c[0]] = {"el": c[1], "size": c[2], "stars": int(c[3])}
    fam = json.load(io.open(os.path.join(ROOT, "config", "battle_rules.json"), encoding="utf-8"))["families"]["FAMILY"]
    for name in meta:
        meta[name]["fam"] = str(fam.get(name, "没归类"))
    return meta


def read_rows(paths):
    rows = {}
    for p in paths:
        for line in io.open(p, encoding="utf-8"):
            c = line.rstrip("\n").split("\t")
            if len(c) >= 9:
                rows[(c[0], c[1])] = (int(c[2]), int(c[3]), int(c[4]), float(c[5]), int(c[6]), float(c[7]), float(c[8]))
    return rows


def median(v):
    v = sorted(v)
    if not v: return 0.0
    m = len(v) // 2
    return v[m] if len(v) % 2 else (v[m - 1] + v[m]) / 2.0


def summary(rows, meta):
    secs = [r[3] for r in rows.values()]
    games = sum(r[0] + r[1] + r[2] for r in rows.values())
    n = max(1, len(secs))
    out = {"pairs": len(rows), "games": games, "mean": sum(secs) / n, "median": median(secs),
           "lo": min(r[5] for r in rows.values()), "hi": max(r[6] for r in rows.values()),
           "lt25": sum(1 for s in secs if s < 25) / n, "25_45": sum(1 for s in secs if 25 <= s < 45) / n,
           "45_100": sum(1 for s in secs if 45 <= s <= 100) / n, "gt100": sum(1 for s in secs if s > 100) / n,
           "full": sum(r[4] for r in rows.values()) / max(1, games), "draw": sum(r[2] for r in rows.values()) / max(1, games)}
    wins, played, cross, fam = {}, {}, {}, {}
    for (a, b), (wa, wb, d, *_rest) in rows.items():
        total = wa + wb + d
        for who, w in ((a, wa + d * 0.5), (b, wb + d * 0.5)):
            wins[who] = wins.get(who, 0) + w; played[who] = played.get(who, 0) + total
        for key, store in (("el", cross), ("fam", fam)):
            ka, kb = meta[a][key], meta[b][key]
            if ka == kb: continue
            for x, y, w in ((ka, kb, wa + d * 0.5), (kb, ka, wb + d * 0.5)):
                store.setdefault((x, y), [0.0, 0])
                store[(x, y)][0] += w; store[(x, y)][1] += total
    out["rate"] = {k: wins[k] / played[k] for k in played if played[k]}
    out["cross"] = {k: v[0] / v[1] for k, v in cross.items() if v[1]}
    out["fam"] = {k: (v[0] / v[1], v[1]) for k, v in fam.items() if v[1]}
    for key in ("stars", "size", "fam"):
        groups = {}
        for name, r in out["rate"].items():
            groups.setdefault(meta[name][key], []).append(r)
        out["by_" + key] = {g: sum(v) / len(v) for g, v in groups.items()}
    return out


def pct(x):
    return "%.0f%%" % (x * 100)


def main():
    args = sys.argv[1:]
    meta = read_meta(args[0])
    before, after, bugs, mode = [], [], [], ""
    for a in args[1:]:
        if a in ("--before", "--after", "--bugs"): mode = a
        elif mode == "--before": before.append(a)
        elif mode == "--after": after.append(a)
        elif mode == "--bugs": bugs = a.split(",")
    rb = read_rows(before); ra = read_rows(after) if after else None
    if ra is not None:
        both = set(rb) & set(ra)
        rb = {k: rb[k] for k in both}; ra = {k: ra[k] for k in both}
    cols = [summary(rb, meta)] + ([summary(ra, meta)] if ra is not None else [])
    head = ["改前", "改后"][:len(cols)]
    row = lambda label, cells: print("| %s | %s |" % (label, " | ".join(cells)))
    row("项目", head); print("|---" * (len(cols) + 1) + "|")
    row("配对、对局", ["%d 对 %d 局" % (s["pairs"], s["games"]) for s in cols])
    for key, label in (("mean", "平均"), ("median", "中位"), ("lo", "最短"), ("hi", "最长")):
        row(label + "（秒）", ["%.1f" % s[key] for s in cols])
    for key, label in (("lt25", "不到 25 秒"), ("25_45", "25～45 秒"), ("45_100", "45～100 秒"), ("gt100", "超过 100 秒"), ("full", "打满上限"), ("draw", "平局")):
        row(label, ["%.1f%%" % (s[key] * 100) for s in cols])
    for g in sorted(cols[0]["by_stars"]):
        row("%d★ 平均胜率" % g, [pct(s["by_stars"].get(g, 0)) for s in cols])
    for g in sorted(cols[0]["by_size"], key=float):
        row("体型 %s 平均胜率" % g, [pct(s["by_size"].get(g, 0)) for s in cols])
    for k in sorted(cols[0]["cross"]):
        row("%s打%s" % k, [pct(s["cross"].get(k, 0)) for s in cols])
    for g in sorted(cols[0]["by_fam"], key=lambda g: -cols[0]["by_fam"][g]):
        row("类 %s 平均胜率" % g, [pct(s["by_fam"].get(g, 0)) for s in cols])
    for name in bugs:
        row("%s（%d★）" % (name, meta[name]["stars"]), [pct(s["rate"].get(name, 0)) for s in cols])
    if len(cols) == 2:
        sb, sa = cols
        diffs = []; flips = []
        for k, (r, n) in sb["fam"].items():
            if n < 8 or k not in sa["fam"]: continue
            r2 = sa["fam"][k][0]
            diffs.append(abs(r2 - r))
            if (r >= 0.6 and r2 < 0.5) or (r <= 0.4 and r2 > 0.5): flips.append("%s打%s %s→%s（%d 局）" % (k[0], k[1], pct(r), pct(r2), n))
        print("\n16 类对 16 类（每格至少 8 局的 %d 格）：胜率平均差 %.1f 个百分点、最大差 %.1f；克制方向翻过来的格：%s" % (
            len(diffs), 100 * sum(diffs) / max(1, len(diffs)), 100 * max(diffs or [0]), "、".join(flips) if flips else "没有"))
        star_gap = max(abs(sa["by_stars"][g] - sb["by_stars"][g]) for g in sb["by_stars"])
        print("各星级平均胜率最多差 %.1f 个百分点" % (star_gap * 100))
        moved = sorted(sa["rate"], key=lambda k: sa["rate"][k] - sb["rate"].get(k, 0))
        print("胜率降得最多：" + "、".join("%s %s→%s" % (k, pct(sb["rate"].get(k, 0)), pct(sa["rate"][k])) for k in moved[:10]))
        print("胜率升得最多：" + "、".join("%s %s→%s" % (k, pct(sb["rate"].get(k, 0)), pct(sa["rate"][k])) for k in moved[-10:][::-1]))


if __name__ == "__main__":
    main()
