"""系统检查·静态经济核算（2026-11-15 全面检查）：只读 config/items_v2.json，列出明显不合理的数值。
不改任何数据。用法（项目根目录）：python -X utf8 tools/qa/system_audit/economy_audit.py [--out 文件]
查的东西：
  一、商店卖价不高于出货价（买进马上出货就赚，白送钱）；
  二、作物：阶段天数和成熟天数对不上、一季长不熟、种子比收成还贵、每天收益离群；
  三、果树：树苗回本天数；
  四、料理：材料出货价合计高于成品（做了亏）、体力每金币离群；
  五、机器：产出价 < 投入价、加工时间 0；
  六、牲畜：买价回本天数；
  七、配方、合成、机器、建筑里写到的物品是不是表里有、有没有任何来源（商店、作物、果树、机器、合成、料理、牲畜产出、采集、鱼、虫、矿石）。
出货价 = 表里的 price（economy_rules.gd quote_price：出货按 price，店里当场卖是一半）。
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    d = json.loads((ROOT / "config/items_v2.json").read_text(encoding="utf-8"))
    wo = json.loads((ROOT / "config/world_objects.json").read_text(encoding="utf-8"))
    it = d["items"]
    rid2key = {v.get("rid", k): k for k, v in it.items()}
    out: list[str] = []
    P = lambda k: int(it.get(k, {}).get("price", 0) or 0)  # noqa: E731
    N = lambda k: it.get(k, {}).get("name", k)  # noqa: E731

    # 一、商店
    out.append("## 一、商店卖价 ≤ 出货价（买来直接出货不亏甚至赚）")
    for sid, shop in d["shops"].items():
        for k, price in shop.get("offers", {}).items():
            sell = P(k)
            if sell > 0 and price <= sell:
                out.append(f"- {shop.get('name', sid)}：{N(k)}（{k}）买 {price}，出货 {sell}，差 {sell - price}")
    # 二、作物
    out.append("\n## 二、作物")
    rows = []
    for k, v in it.items():
        c = v.get("crop")
        if not c:
            continue
        days = int(c.get("days", 0))
        st = c.get("stage_days", [])
        seeds = c.get("seasons", [])
        price = int(v.get("price", 0))
        seed = int(c.get("seed_price", 0))
        regrow = int(c.get("regrow", 0))
        if st and sum(st) != days:
            out.append(f"- {N(k)}（{k}）阶段天数 {st} 合计 {sum(st)} ≠ 成熟 {days}")
        if days > 28 * max(1, len(seeds)) - 1:
            out.append(f"- {N(k)}（{k}）成熟要 {days} 天，季节 {seeds}，第 1 天种也来不及")
        harvests = 1 if regrow <= 0 else 1 + max(0, (28 * len(seeds) - 1 - days) // regrow)
        gain = price * harvests - seed
        per_day = gain / max(1, min(28 * len(seeds) - 1, days + (harvests - 1) * regrow))
        rows.append((per_day, k, days, regrow, seed, price, harvests))
        if regrow <= 0 and seed >= price:
            out.append(f"- {N(k)}（{k}）种子 {seed} ≥ 收成单价 {price}，种了亏（不算多收一个）")
        if seed == 0:
            out.append(f"- {N(k)}（{k}）没有种子价（seed_price=0），商店是否有卖待查")
    rows.sort()
    import statistics
    vals = [r[0] for r in rows]
    med = statistics.median(vals) if vals else 0
    out.append(f"\n作物共 {len(rows)} 种，一季整季种一格每天净赚中位数 {med:.1f}G；最低 5、最高 5：")
    for r in rows[:5] + rows[-5:]:
        out.append(f"  - {N(r[1])}（{r[1]}）{r[0]:.1f}G/天（{r[2]} 天熟、再长 {r[3]}、种子 {r[4]}、单价 {r[5]}、一季收 {r[6]} 次）")
    # 三、果树
    out.append("\n## 三、果树（长成后每天 1 个）")
    for k, v in it.items():
        t = v.get("tree")
        if not t:
            continue
        sp = int(t.get("sapling_price", 0))
        pr = int(v.get("price", 0))
        payback_days = sp / max(1, pr)
        out.append(f"- {N(k)}：树苗 {sp}、长成 {t.get('grow_days')} 天、果 {pr}G、季节 {t.get('seasons')}，结果 {payback_days:.0f} 天回本")
    # 四、料理
    out.append("\n## 四、料理：材料出货价合计 > 成品出货价（做了亏），或缺材料价")
    eff = []
    for k, r in d["recipes"].items():
        cost = 0
        unknown = []
        for ik, n in r.get("in", {}).items():
            if ik.startswith("@"):
                unknown.append(ik)
                continue
            if ik not in it:
                out.append(f"- 料理 {N(k)}（{k}）材料 {ik} 不在物品表")
            cost += P(ik) * int(n)
        pr = P(k)
        en = int(it.get(k, {}).get("energy", 0) or 0)
        if pr and cost > pr and not unknown:
            out.append(f"- {N(k)}（{k}）材料 {cost}G → 成品 {pr}G")
        if en:
            eff.append((en / max(1, pr), k, en, pr))
    eff.sort()
    out.append("料理体力/售价比 最高 5（买来或做来回体力最划算）：")
    for e in eff[-5:]:
        out.append(f"  - {N(e[1])} 体力 {e[2]}（实际回 ×3）售价 {e[3]}")
    # 五、机器
    out.append("\n## 五、机器")
    for mk, lst in d["machines"].items():
        for m in lst:
            h = m.get("hours", 0)
            if not h:
                out.append(f"- {N(mk)}（{mk}）一条加工 hours={h}")
            o = m.get("out")
            if o and o not in it and not str(o).startswith("@"):
                out.append(f"- {N(mk)} 产出 {o} 不在物品表")
            ins = {ik: n for ik, n in m.get("in", {}).items() if not ik.startswith("@")}
            cost = sum(P(ik) * int(n) for ik, n in ins.items())
            if o and not m.get("price") and P(o) and cost > P(o):
                out.append(f"- {N(mk)}：{ins} 出货 {cost}G → {N(o)} {P(o)}G（加工了亏）")
    # 六、牲畜
    out.append("\n## 六、牲畜回本（只算产出出货价，不算干草）")
    for name, l in d["livestock"].items():
        pr = P(l.get("product", ""))
        every = max(1, int(l.get("every_days", 1)))
        days = l["buy"] / max(1, pr) * every
        out.append(f"- {name}：买 {l['buy']}，{every} 天出 1 个 {N(l.get('product',''))}（{pr}G），约 {days:.0f} 天回本")
    # 七、来源
    out.append("\n## 七、配方、合成、机器、建筑写到的材料有没有来源")
    sources: dict[str, set] = {}
    def add(k, s):
        sources.setdefault(k, set()).add(s)
    for sid, shop in d["shops"].items():
        for k in shop.get("offers", {}):
            add(k, "商店")
    for k, v in it.items():
        if v.get("crop"):
            add(k, "作物")
        if v.get("tree"):
            add(k, "果树")
        if v.get("cls") in ("fish",):
            add(k, "钓鱼")
        if v.get("cls") == "insect":
            add(k, "捉虫")
        if v.get("forage"):
            add(k, "采集")
        if v.get("grows"):
            pass
    for k in d["recipes"]:
        add(k, "料理")
    for k in d["craft"]:
        add(k, "合成")
    for mk, lst in d["machines"].items():
        for m in lst:
            if m.get("out"):
                add(m["out"], "机器")
    for l in d["livestock"].values():
        add(l.get("product", ""), "牲畜")
    for ob in wo["objects"].values():
        for dr in ob.get("drops", []):
            add(rid2key.get(dr[0], dr[0]), "地上物件")
    for k, v in it.items():
        if v.get("cls") in ("ore", "mineral", "gem"):
            add(k, "矿洞(按类别假定)")
    missing = {}
    def need(where, ik):
        if ik.startswith("@"):
            return
        key = ik if ik in it else rid2key.get(ik, ik)
        if key not in it:
            out.append(f"- {where} 用到 {ik}，物品表里没有")
            return
        if key not in sources:
            missing.setdefault(key, []).append(where)
    for k, r in d["recipes"].items():
        for ik in r.get("in", {}):
            need(f"料理 {N(k)}", ik)
    for k, r in d["craft"].items():
        for ik in r.get("in", {}):
            need(f"合成 {N(k)}", ik)
    for mk, lst in d["machines"].items():
        for m in lst:
            for ik in m.get("in", {}):
                need(f"机器 {N(mk)}", ik)
    for bk, b in d["buildings"].items():
        for ik in b.get("in", {}):
            need(f"建筑 {bk}", ik)
        for u in b.get("upgrades", []):
            for ik in u.get("in", {}):
                need(f"建筑扩建 {bk}", ik)
    for lv, t in d["tool_upgrades"].items():
        need(f"工具升级 {lv} 级", t["ingot"])
    for k, w in sorted(missing.items()):
        out.append(f"- {N(k)}（{k}，类别 {it[k].get('cls')}）表里查不到来源（可能是代码里算的掉落），用在：{'；'.join(w[:4])}{' 等' if len(w) > 4 else ''}")
    text = "\n".join(out)
    if a.out:
        Path(a.out).write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
