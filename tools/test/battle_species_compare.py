# -*- coding: utf-8 -*-
"""斗虫虫种模拟的前后对比（2026-11-12 斗虫会话）：两批 battle_species_sim.gd 的结果放在一起看。

用法：python tools/test/battle_species_compare.py <meta.tsv> --before <改前结果…> --after <改后结果…> [--pairs 甲:乙,…]
  meta.tsv：battle_species_sim.gd 第 0 份顺手写出的虫种资料（名字、系、体型、星级、种类）。
输出：时长分布、各星级和体型的平均胜率、系对系、各虫种胜率（改前 → 改后）里变化最大的、同星级里明显偏高偏低的、点名的配对。
"""
import io
import sys


def read_meta(path):
    meta = {}
    for line in io.open(path, encoding="utf-8"):
        c = line.rstrip("\n").split("\t")
        if len(c) >= 4:
            meta[c[0]] = {"el": c[1], "size": c[2], "stars": int(c[3])}
    return meta


def read_rows(paths):
    rows = []
    for p in paths:
        for line in io.open(p, encoding="utf-8"):
            c = line.rstrip("\n").split("\t")
            if len(c) >= 9:
                rows.append((c[0], c[1], int(c[2]), int(c[3]), int(c[4]), float(c[5]), int(c[6]), float(c[7]), float(c[8])))
    return rows


def summary(rows, meta):
    games = sum(r[2] + r[3] + r[4] for r in rows)
    secs = [r[5] for r in rows]
    out = {"pairs": len(rows), "games": games, "mean": sum(secs) / max(1, len(secs)),
           "fast": sum(1 for s in secs if s < 8) / max(1, len(secs)), "ok": sum(1 for s in secs if 8 <= s <= 25) / max(1, len(secs)),
           "slow": sum(1 for s in secs if s > 25) / max(1, len(secs)), "full": sum(r[6] for r in rows) / max(1, games)}
    wins, played = {}, {}
    cross = {}
    for a, b, wa, wb, d, *_ in rows:
        n = wa + wb + d
        for who, w in ((a, wa), (b, wb)):
            wins[who] = wins.get(who, 0) + w
            played[who] = played.get(who, 0) + n
        ea, eb = meta[a]["el"], meta[b]["el"]
        if ea != eb:
            for x, y, w in ((ea, eb, wa), (eb, ea, wb)):
                k = x + "打" + y
                cross.setdefault(k, [0, 0])
                cross[k][0] += w; cross[k][1] += n
    out["rate"] = {n: wins[n] / played[n] for n in played if played[n]}
    out["cross"] = {k: v[0] / v[1] for k, v in cross.items() if v[1]}
    for key in ("stars", "size"):
        groups = {}
        for n, r in out["rate"].items():
            groups.setdefault(meta[n][key], []).append(r)
        out[key] = {g: sum(v) / len(v) for g, v in groups.items()}
    return out


def pct(x):
    return "%.0f%%" % (x * 100)


def main():
    args = sys.argv[1:]
    meta = read_meta(args[0])
    before, after, pairs, mode = [], [], [], ""
    for a in args[1:]:
        if a in ("--before", "--after", "--pairs"):
            mode = a
        elif mode == "--before": before.append(a)
        elif mode == "--after": after.append(a)
        elif mode == "--pairs": pairs = [p.split(":") for p in a.split(",")]
    rb, ra = read_rows(before), read_rows(after)
    sb, sa = summary(rb, meta), summary(ra, meta)
    print("| 项目 | 改前 | 改后 |\n|---|---|---|")
    print("| 配对、对局 | %d 对 %d 局 | %d 对 %d 局 |" % (sb["pairs"], sb["games"], sa["pairs"], sa["games"]))
    print("| 平均一场 | %.1f 秒 | %.1f 秒 |" % (sb["mean"], sa["mean"]))
    for key, label in (("fast", "不到 8 秒"), ("ok", "8～25 秒"), ("slow", "超过 25 秒"), ("full", "打满 60 秒")):
        print("| %s | %.1f%% | %.1f%% |" % (label, sb[key] * 100, sa[key] * 100))
    for s in sorted(sb["stars"]):
        print("| %d★ 平均胜率 | %s | %s |" % (s, pct(sb["stars"][s]), pct(sa["stars"].get(s, 0))))
    for s in sorted(sb["size"]):
        print("| 体型 %s 平均胜率 | %s | %s |" % (s, pct(sb["size"][s]), pct(sa["size"].get(s, 0))))
    for k in sorted(sb["cross"]):
        print("| %s | %s | %s |" % (k, pct(sb["cross"][k]), pct(sa["cross"].get(k, 0))))
    moved = sorted(sa["rate"], key=lambda n: sa["rate"][n] - sb["rate"].get(n, 0))
    print("\n胜率降得最多：" + "、".join("%s %s→%s" % (n, pct(sb["rate"].get(n, 0)), pct(sa["rate"][n])) for n in moved[:12]))
    print("胜率升得最多：" + "、".join("%s %s→%s" % (n, pct(sb["rate"].get(n, 0)), pct(sa["rate"][n])) for n in moved[-12:][::-1]))
    odd = []
    for n, r in sorted(sa["rate"].items(), key=lambda kv: kv[1]):
        avg = sa["stars"][meta[n]["stars"]]
        if abs(r - avg) >= 0.3:
            odd.append("%s（%d★ %s，同星级平均 %s）" % (n, meta[n]["stars"], pct(r), pct(avg)))
    print("改后和同星级平均差 30 个百分点以上的：" + ("、".join(odd) if odd else "没有"))
    index_b = {(r[0], r[1]): r for r in rb}; index_a = {(r[0], r[1]): r for r in ra}
    for a, b in pairs:
        line = []
        for idx in (index_b, index_a):
            r = idx.get((a, b)); flip = False
            if r is None:
                r = idx.get((b, a)); flip = True
            if r is None:
                line.append("没有这一对"); continue
            wa, wb = (r[3], r[2]) if flip else (r[2], r[3])
            line.append("%d 胜 %d 负，%.1f 秒" % (wa, wb, r[5]))
        print("点名 %s 对 %s：改前 %s；改后 %s" % (a, b, line[0], line[1]))


if __name__ == "__main__":
    main()
