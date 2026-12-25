# -*- coding: utf-8 -*-
"""汇总 tools/test/battle_species_sim.gd 的输出（2026-11-11 斗虫会话）。
用法：python tools/test/battle_species_report.py <虫种资料.meta.tsv> <结果1.tsv> [结果2.tsv ...] [--pairs 甲:乙,丙:丁] [--only 另一份结果.tsv]
  多份结果（分几个进程跑的）合在一起算。--only：只统计另一份结果里也有的那些配对（抽样对比用）。
打印：对局时长分布（不到 8 秒、8～25 秒、超过 25 秒、打满 60 秒）、各星级和各体型的平均胜率、系对系、胜率最高最低的虫、点名的配对。"""
import io, sys
from collections import defaultdict


def load(paths):
    rows = {}
    for p in paths:
        for line in io.open(p, encoding="utf-8"):
            c = line.rstrip("\n").split("\t")
            if len(c) < 9: continue
            rows[(c[0], c[1])] = (int(c[2]), int(c[3]), int(c[4]), float(c[5]), int(c[6]), float(c[7]), float(c[8]))
    return rows


def main():
    args = sys.argv[1:]
    pairs_arg = ""; only = None; files = []
    i = 0
    while i < len(args):
        if args[i] == "--pairs": pairs_arg = args[i + 1]; i += 2
        elif args[i] == "--only": only = load([args[i + 1]]); i += 2
        else: files.append(args[i]); i += 1
    meta = {}
    for line in io.open(files[0], encoding="utf-8"):
        c = line.rstrip("\n").split("\t")
        if len(c) >= 4: meta[c[0]] = {"el": c[1], "size": float(c[2]), "stars": int(c[3]), "kind": c[4] if len(c) > 4 else ""}
    rows = load(files[1:])
    if only is not None: rows = {k: v for k, v in rows.items() if k in only}
    games = sum(v[0] + v[1] + v[2] for v in rows.values())
    bins = [0, 0, 0, 0]; secs = 0.0
    wins = defaultdict(float); played = defaultdict(float)
    star_w = defaultdict(float); star_n = defaultdict(float)
    size_w = defaultdict(float); size_n = defaultdict(float)
    el_w = defaultdict(float); el_n = defaultdict(float)
    for (a, b), (wa, wb, dr, avg, full, lo, hi) in rows.items():
        n = wa + wb + dr
        if n == 0: continue
        secs += avg * n
        # 时长按每对的平均秒数分档，打满的单独数
        bins[3] += full
        rest = n - full
        if avg < 8: bins[0] += rest
        elif avg <= 25: bins[1] += rest
        else: bins[2] += rest
        for me, other, w in ((a, b, wa + dr * 0.5), (b, a, wb + dr * 0.5)):
            wins[me] += w; played[me] += n
            if me in meta and other in meta:
                star_w[meta[me]["stars"]] += w; star_n[meta[me]["stars"]] += n
                size_w[meta[me]["size"]] += w; size_n[meta[me]["size"]] += n
                if meta[me]["el"] != meta[other]["el"]:
                    key = meta[me]["el"] + "打" + meta[other]["el"]
                    el_w[key] += w; el_n[key] += n
    print("配对 %d，对局 %d，平均 %.1f 秒" % (len(rows), games, secs / max(1, games)))
    print("时长：不到 8 秒 %.1f%% · 8～25 秒 %.1f%% · 超过 25 秒 %.1f%% · 打满 60 秒 %.1f%%" % tuple(100.0 * x / max(1, games) for x in bins))
    print("星级平均胜率：" + " · ".join("%d★ %.0f%%" % (k, 100 * star_w[k] / star_n[k]) for k in sorted(star_n)))
    print("体型平均胜率：" + " · ".join("%.2f %.0f%%" % (k, 100 * size_w[k] / size_n[k]) for k in sorted(size_n)))
    print("系对系：" + " · ".join("%s %.0f%%" % (k, 100 * el_w[k] / el_n[k]) for k in sorted(el_n)))
    rank = sorted(played, key=lambda k: -wins[k] / played[k])
    show = lambda k: "%s %.0f%%" % (k, 100 * wins[k] / played[k])
    print("最高：" + " · ".join(show(k) for k in rank[:10]))
    print("最低：" + " · ".join(show(k) for k in rank[-10:]))
    for item in [x for x in pairs_arg.split(",") if x]:
        a, b = item.split(":")
        if (a, b) in rows: wa, wb, dr, avg, full, lo, hi = rows[(a, b)]
        elif (b, a) in rows: wb, wa, dr, avg, full, lo, hi = rows[(b, a)]
        else:
            print("点名 %s 对 %s：没有数据" % (a, b)); continue
        print("点名 %s 对 %s：%d 胜 %d 负 %d 平，平均 %.1f 秒（%.1f～%.1f），打满 %d 局" % (a, b, wa, wb, dr, avg, lo, hi, full))


if __name__ == "__main__":
    main()
