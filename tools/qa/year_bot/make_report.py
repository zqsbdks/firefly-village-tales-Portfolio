"""把三条路线的 result.json 合成报告：问题清单、季度数据（表格 + 曲线图）、每日记录 CSV、汇总 JSON。

由 run_year_bot.py 调用，也可以单独：python tools/qa/year_bot/run_year_bot.py --report-only <运行目录>
"""
from __future__ import annotations

import csv
import json
from pathlib import Path

KIND_ORDER = ["卡死或报错", "存档读档不一致", "节日参加不了", "必需物品拿不到", "解锁走不通", "委托心愿主线做不了", "钱或体力不够", "走不到", "有来源但自动玩家没去拿（参考）"]
KIND_INFO = "有来源但自动玩家没去拿（参考）"
ROUTE_NAMES = {"balanced": "均衡生活", "farming": "农业偏重", "explore_social": "探索社交偏重"}
# 分类色固定顺序（dataviz 参考调色板第 1～3 位，浅色底）：路线跟颜色走，不跟名次走。
ROUTE_COLORS = {"balanced": "#2a78d6", "farming": "#eb6834", "explore_social": "#1baf7a"}
SEASONS = ["春", "夏", "秋", "冬"]


def day_text(day: int) -> str:
    return f"第{(day - 1) // 112 + 1}年{SEASONS[((day - 1) // 28) % 4]}{(day - 1) % 28 + 1}日（第{day}天）"


def span_text(played: dict) -> str:
    """试玩跨度：一年（112 天）以内叫“一年”，连玩多年叫“N 年”。"""
    days = max(list(played.values()) + [1])
    return "一年" if days <= 112 else f"{(days + 111) // 112} 年"


def year_of(day: int) -> int:
    return (max(1, day) - 1) // 112 + 1


def repro(route: str, day: int, seed: str) -> str:
    return f"`python tools/qa/year_bot/run_year_bot.py --routes {route} --days {max(day, 1)} --seed {seed}`，看 {day_text(day)}"


class Book:
    def __init__(self) -> None:
        self.items: dict[str, dict] = {}

    def add(self, kind: str, title: str, route: str, day: int, detail: str, how: str, count: int = 1, last_day: int = 0, key: str = "") -> None:
        k = key or (kind + "|" + title)
        e = self.items.setdefault(k, {"kind": kind, "title": title, "routes": {}, "detail": detail, "how": how})
        r = e["routes"].setdefault(route, {"day": day, "count": 0, "last_day": day})
        r["day"] = min(r["day"], day) if r["day"] else day
        r["count"] += count
        r["last_day"] = max(r["last_day"], last_day or day)
        if len(detail) > len(e["detail"]) and len(e["detail"]) < 40:
            e["detail"] = detail

    def sorted(self) -> list[dict]:
        def first_day(e: dict) -> int:
            return min(r["day"] for r in e["routes"].values()) if e["routes"] else 0
        return sorted(self.items.values(), key=lambda e: (KIND_ORDER.index(e["kind"]) if e["kind"] in KIND_ORDER else 99, -len(e["routes"]), first_day(e)))


def _same_number(detail: str) -> bool:
    """“存前 65.0，读后 65” 这种只是整数读回来类型不同，数值一样，不算不一致。"""
    import re
    m = re.search(r"存前 ([-0-9.]+)，读后 ([-0-9.]+)$", detail)
    return bool(m) and abs(float(m.group(1)) - float(m.group(2))) < 1e-4


def derive(results: dict, src_info: dict | None = None) -> Book:
    book = Book()
    seed = next((r.get("seed", "20261109") for r in results.values() if r.get("seed")), "20261109")
    played = {k: int(r.get("days", 0)) for k, r in results.items()}
    for route, r in results.items():
        if r.get("missing"):
            book.add("卡死或报错", "这条路线没跑完（没有结果文件）" + ("，超时被结束" if r.get("timeout") else ""), route, 0,
                     "看运行目录里的 log.txt 最后几行", repro(route, played.get(route, 112) or 112, seed))
        for e in r.get("script_errors", []):
            title = "脚本报错：" + e["text"].replace("SCRIPT ERROR:", "").strip()[:90]
            book.add("卡死或报错", title, route, int(e["day"]), e.get("where", ""), repro(route, int(e["day"]), seed), key="script|" + e["text"][:120])
        for i in r.get("issues", []):
            if i["kind"] == "存档读档不一致" and _same_number(i.get("detail", "")):
                continue
            book.add(i["kind"], i["title"], route, int(i["day"]), i.get("detail", ""), repro(route, int(i["day"]), seed) + ("；" + i["repro"] if i.get("repro") else ""),
                     int(i.get("count", 1)), int(i.get("last_day", i["day"])), key=i["kind"] + "|" + i["title"])
    # 必需物品：某个目标要、三条路线一年里都没拿到过
    needed: dict[str, dict] = {}
    got: dict[str, int] = {}
    sources: dict[str, list] = {}
    names: dict[str, str] = {}
    for r in results.values():
        names.update({k: v for k, v in r.get("item_names", {}).items() if v})
    for route, r in results.items():
        for item, n in r.get("needs", {}).items():
            # 风物志各章是长期收集（M2），只有带解锁的章（山野之章→温室钥匙）算首年必需
            goals_needed = [g for g in n["goals"] if not (g.startswith("风物志·") and "解锁" not in g)]
            if not goals_needed:
                continue
            n = dict(n, goals=goals_needed)
            e = needed.setdefault(item, {"first_day": n["first_day"], "goals": [], "routes": []})
            e["first_day"] = min(e["first_day"], n["first_day"])
            e["routes"].append(route)
            for g in n["goals"]:
                if g not in e["goals"]:
                    e["goals"].append(g)
        for item, d in r.get("obtained", {}).items():
            got[item] = min(got.get(item, 10 ** 6), int(d))
        for item, s in r.get("sources", {}).items():
            sources.setdefault(item, [])
            for x in s:
                if x not in sources[item]:
                    sources[item].append(x)
    for item, e in sorted(needed.items(), key=lambda kv: kv[1]["first_day"]):
        if item in got:
            continue
        src = [x for x in sources.get(item, []) if not x.startswith("类别")]
        cat = [x for x in sources.get(item, []) if x.startswith("类别")]
        hint = ("可能的来源：" + "、".join(src[:4])) if src else "商店、作物、采集点里都没找到它（可能只能挖矿、钓鱼、捉虫、做出来，或者没有来源）"
        easy = any(("作物" in x or "有卖" in x or "采集点" in x) for x in src)
        info = (src_info or {}).get(item)
        if info:
            # 来源分析（source_check.gd）比试玩时的现场查找全：按它分“参考”和“拿不到”
            if info["level"] == "常规":
                hint = f"来源分析：第一年有常规来源（{info['via']}），是自动玩家没去做"
            elif info["level"] == "难":
                hint = f"来源分析：只有难拿的来源（{info['via']}）"
            elif info["level"] == "不算":
                hint = f"来源分析：不是要拿的物品（{info['via']}）"
            else:
                hint = "来源分析：第一年没有任何来源（" + ("；".join(info["blocked"][:2]) if info["blocked"] else "游戏里没有任何产出途径") + "）"
            easy = info["level"] == "常规"
        label = f"{names[item]}（{item}）" if item in names else item
        title = f"{label} {span_text(played)}里没拿到"
        detail = f"要它的目标：{'；'.join(e['goals'][:6])}。{hint}。{cat[0] if cat else ''}"
        for route in e["routes"]:
            book.add(KIND_INFO if easy else "必需物品拿不到", title, route, int(e["first_day"]), detail,
                     f"三条路线都没拿到；新档按任一路线玩一年，看背包里有没有出现过 {label}", key="item|" + item)
    # 目标进度：修复、关卡、工具、背包、温室、房子、季节订单、心愿、委托
    for route, r in results.items():
        goals = r.get("goals", {})
        first_repair = True
        wish_total = wish_done = quest_total = quest_done = 0
        wish_reasons: dict[str, int] = {}
        for key, g in sorted(goals.items(), key=lambda kv: kv[0]):
            done = int(g.get("done_day", 0)) > 0
            reason = g.get("last_reason", "")
            kind = key.split("|")[0]
            if kind == "wish":
                wish_total += 1
                wish_done += 1 if done else 0
                if not done and reason:
                    wish_reasons[reason] = wish_reasons.get(reason, 0) + 1
                continue
            if kind == "quest":
                quest_total += 1
                quest_done += 1 if done else 0
                continue
            if done:
                continue
            last = int(g.get("last_day", g.get("first_day", 0)))
            if kind == "repair":
                if first_repair:
                    first_repair = False
                    book.add("委托心愿主线做不了", f"主线：{g['title']} 到年底没修成", route, int(g["first_day"]),
                             f"最后一次的原因：{reason}（试了 {g['tries']} 次）", repro(route, last, seed), key="repair|" + key)
            elif kind in ("gate", "tool", "backpack", "greenhouse", "house", "animal"):
                book.add("解锁走不通", f"{g['title']} 到年底没做成", route, int(g["first_day"]), f"最后一次的原因：{reason}（试了 {g['tries']} 次）",
                         repro(route, last, seed), key="unlock|" + key)
            elif kind == "order":
                book.add("委托心愿主线做不了", f"{g['title']} 没交齐", route, int(g["first_day"]), f"最后：{reason}", repro(route, last, seed), key="order|" + key + route)
            elif kind == "money":
                book.add("钱或体力不够", "钱不够买种子", route, int(g["first_day"]), f"共 {g['tries']} 次", repro(route, last, seed), count=int(g["tries"]), key="money|" + key)
        if wish_total and wish_done < wish_total:
            top = sorted(wish_reasons.items(), key=lambda kv: -kv[1])[:6]
            book.add("委托心愿主线做不了", f"心愿：能做的 {wish_total} 件里年底完成 {wish_done} 件", route, 1,
                     "没完成的原因（件数）：" + "；".join(f"{k} ×{v}" for k, v in top), "见季度数据里的心愿完成数", key="wishsum|" + route)
        if quest_total and quest_done < quest_total:
            book.add("委托心愿主线做不了", f"委托板：接了 {quest_total} 件、完成 {quest_done} 件", route, 1, "没完成的多半是到期前没凑齐东西", "见各路线 result.json 的 goals", key="questsum|" + route)
    # 节日：日历上每场都应该能参加
    for route, r in results.items():
        recs = {int(f["day"]): f for f in r.get("festivals", [])}
        for f in r.get("festival_calendar", []):
            d = int(f["day"])
            if d > played.get(route, 0):
                continue
            rec = recs.get(d)
            if rec is None:
                book.add("节日参加不了", f"{f['name']}：这一天没参加上", route, d, "自动玩家这天没走到节日流程（多半前一天晕倒或卡住）", repro(route, d, seed), key=f"festmiss|{f['id']}")
    # 钱、体力、背包
    for route, r in results.items():
        if r.get("passed_out_days", 0):
            book.add("钱或体力不够", f"熬过 26:00 晕倒 {r['passed_out_days']} 天", route, 1, "自动玩家每晚 22:00 往回走，仍有晕倒说明一天的事情排不下或路上太远", "看每日记录里 end_stamina 为 -1 的天", count=int(r["passed_out_days"]), key="passout|" + route)
        if r.get("exhausted_days", 0):
            book.add("钱或体力不够", f"体力用到 0 的天数 {r['exhausted_days']}", route, 1, "睡前体力为 0", "看每日记录 end_stamina", count=int(r["exhausted_days"]), key="exhaust|" + route)
        full = r.get("bag_full_days", [])
        if full:
            book.add("钱或体力不够", f"背包装满、活动被迫中断 {len(full)} 天", route, int(min(full)), "开局背包 24 格，6 格是工具，挖矿、采集半路就满", repro(route, int(min(full)), seed), count=len(full), key="bagfull|" + route)
        for what, n in r.get("money_short", {}).items():
            if n >= 5:
                book.add("钱或体力不够", f"钱不够：{what}", route, 1, f"想做却因为钱不够没做 {n} 次", "看季度数据的钱曲线", count=int(n), key="moneyshort|" + what + route)
        low = 0
        worst = 0
        for row in r.get("daily", []):
            low = low + 1 if int(row["money"]) < 200 else 0
            worst = max(worst, low)
        if worst >= 14:
            book.add("钱或体力不够", f"钱连续 {worst} 天少于 200", route, 1, "长期没钱买种子和升级", "看季度数据的钱曲线", key="poor|" + route)
    return book


# ---------------------------------------------------------------- 图

def svg_lines(title: str, unit: str, series: dict[str, list[tuple[int, float]]], days: int) -> str:
    w, h, left, right, top, bottom = 720, 300, 56, 120, 36, 36
    pw, ph = w - left - right, h - top - bottom
    vals = [v for pts in series.values() for _, v in pts]
    vmax = max(vals) if vals else 1
    vmin = min(0, min(vals)) if vals else 0
    if vmax == vmin:
        vmax = vmin + 1
    nice = _nice(vmax)
    def x(d: int) -> float:
        return left + (d - 1) / max(1, days - 1) * pw
    def y(v: float) -> float:
        return top + ph - (v - vmin) / (nice - vmin) * ph
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" font-family="sans-serif" font-size="12">',
           f'<rect width="{w}" height="{h}" fill="#fcfcfb"/>',
           f'<text x="{left}" y="20" fill="#0b0b0b" font-size="14" font-weight="600">{title}</text>']
    for k in range(5):
        v = vmin + (nice - vmin) * k / 4
        out.append(f'<line x1="{left}" y1="{y(v):.1f}" x2="{left + pw}" y2="{y(v):.1f}" stroke="#e4e3df" stroke-width="1"/>')
        out.append(f'<text x="{left - 6}" y="{y(v) + 4:.1f}" fill="#52514e" text-anchor="end">{_fmt(v)}</text>')
    # 一年以内按季分隔，连玩多年按年分隔
    marks = [(si * 28 + 1, SEASONS[si]) for si in range(4)] if days <= 112 else [(yi * 112 + 1, f"第{yi + 1}年") for yi in range((days + 111) // 112)]
    for d, text in marks:
        if d <= days:
            out.append(f'<line x1="{x(d):.1f}" y1="{top}" x2="{x(d):.1f}" y2="{top + ph}" stroke="#d6d5d0" stroke-width="1" stroke-dasharray="3 3"/>')
            out.append(f'<text x="{x(d) + 4:.1f}" y="{top + ph + 16}" fill="#52514e">{text}</text>')
    out.append(f'<text x="{left + pw}" y="{top + ph + 30}" fill="#52514e" text-anchor="end">天数（{unit}）</text>')
    labels = []
    for route, pts in series.items():
        if not pts:
            continue
        color = ROUTE_COLORS.get(route, "#52514e")
        path = " ".join(f"{'M' if i == 0 else 'L'}{x(d):.1f},{y(v):.1f}" for i, (d, v) in enumerate(pts))
        out.append(f'<path d="{path}" fill="none" stroke="{color}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>')
        d, v = pts[-1]
        out.append(f'<circle cx="{x(d):.1f}" cy="{y(v):.1f}" r="4" fill="{color}" stroke="#fcfcfb" stroke-width="2"><title>{ROUTE_NAMES.get(route, route)}：{_fmt(v)}</title></circle>')
        labels.append([y(v), route, v])
    labels.sort()
    last = -99.0
    for ly, route, v in labels:
        ly = max(ly, last + 14)
        last = ly
        out.append(f'<text x="{left + pw + 8}" y="{ly + 4:.1f}" fill="#0b0b0b">{ROUTE_NAMES.get(route, route)} {_fmt(v)}</text>')
    lx = left + 160
    for i, route in enumerate(series):
        out.append(f'<rect x="{lx + i * 120}" y="10" width="14" height="3" rx="1.5" fill="{ROUTE_COLORS.get(route, "#52514e")}"/>')
        out.append(f'<text x="{lx + i * 120 + 18}" y="16" fill="#52514e">{ROUTE_NAMES.get(route, route)}</text>')
    out.append("</svg>")
    return "\n".join(out)


def _nice(v: float) -> float:
    import math
    if v <= 0:
        return 1
    e = 10 ** math.floor(math.log10(v))
    for m in (1, 2, 2.5, 5, 10):
        if v <= m * e:
            return m * e
    return 10 * e


def _fmt(v: float) -> str:
    return f"{v:,.0f}" if abs(v) >= 100 else (f"{v:.0f}" if float(v).is_integer() else f"{v:.1f}")


METRICS = [
    ("money", "钱（每天早上）", "G", lambda r: r["money"]),
    ("max_stamina", "体力上限", "点", lambda r: r["max_stamina"]),
    ("skill_sum", "七项技能等级合计", "级", lambda r: r["skill_sum"]),
    ("friend_points", "好感点数合计（56 人）", "点", lambda r: r["friend_points"]),
    ("unlock", "解锁进度（修复处数＋关卡＋工具等级＋功能＋背包升级＋温室）", "项", lambda r: r["regions"] + r["gates"] + r["tool_sum"] + r["unlocks_open"] + max(0, (r["bag"] - 12) // 12) + (1 if r["greenhouse"] else 0)),
]


## 本工具查明过根因的问题：标题里出现关键字就在“情况”后面补上原因和建议（2026-11-09）。
KNOWN_CAUSES = {
    "invalid_acquisition_outcome": "2026-11-10 已修（ba517a3f，已进 main）；再出现说明修复失效。原根因：心愿谢礼和要交的东西是同一种物品时（如森田哲夫 1 心交木材 20、谢礼木材 100），"
    "`runtime/game_acquisition.gd` 的 plan() 按交前→交后的净增算获得记录（+80），`runtime/game_session.gd` 的 _acquisition_source_matches() 却按谢礼全数（100）核对，"
    "对不上就整条命令拒绝。全表这样的心愿 12 个（森田哲夫 1/5 心、森田真帆 1/5 心、森田文枝 5 心、柏木信彦/美纪/纱穗 5 心、田所澄江 5 心、浦田岩男 1 心、浦田实 5 心、三枝登志 5 心），"
    "心愿不完成好感会一直卡在这一心。建议：核对时把本次命令的花费里同物品的数量从谢礼里减掉再比，或者改资料让谢礼不和交物同物品。",
    "legacy_metamorphosis_unavailable": "根因已查明：`runtime/game_session.gd` 的 metamorphose 只认捕虫网捉到的虫（origin=capture），"
    "翻土、翻石头、拨草丛找到的幼虫来源是 found，命令一律拒绝；视图 insects[].metamorphosis.available 不看来源，照样显示能蜕变。"
    "这类幼虫一辈子变不成成虫，夏斗虫大会也就没有成虫可派。要确认 found 来源的幼虫该不该能蜕变，再统一视图和命令。",
    "琥珀（amber）": "2026-11-10 起九曲旧矿上两层石头 3% 带琥珀（3570ce61），另有试炼之窟琥珀石、宠物挖宝；还拿不到要看自动玩家在旧矿敲了多少石头。",
    "主线：惊蛰宫修复·本殿 到年底没修成": "本殿要琥珀 2；琥珀来源见“琥珀（amber）”那条。",
    "没有作物可参展": "自动玩家的问题，不是游戏问题：农业路线参加成了；另两条路线没把作物留到秋 8 日（展品只从背包里找，作物卖掉或放进了箱子）。",
    "冬物产与工艺展：没能参加成（没有料理或加工品可参展）": "游戏能参加：开局会的家常菜在家里灶台就能做（不用厨具），做一道就能参展；花井餐馆的菜买来当场吃、拿不到手。"
    "自动玩家不会做料理，所以没参加成。",
    "商店没有现成的料理、加工品卖": "游戏侧情况：一年里商店没有现成的料理或加工品卖，要参展只能自己做（装厨具做料理或用加工机器）；自动玩家不会做料理，所以没参加成。需人工确认首年玩家能否在冬 14 日前自然做出一件。",
}


def _head() -> str:
    import subprocess
    try:
        return subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=Path(__file__).resolve().parent, capture_output=True, text=True, check=True).stdout.strip()
    except Exception:
        return ""


## 来源分析里不看的类别：工具（开局自带或升级得来）、旧档物件、遗物（深层矿洞和试炼之窟）、界面图标。
SOURCE_SKIP = {"tool", "legacy", "relic", "ui_icon"}


def write_sources(src: dict, out: Path) -> None:
    """把 source_check.gd 的结果写成能读的 物品来源.md：根源缺失、连带缺失、只有难来源。"""
    rows = {k: v for k, v in src.items() if v["cls"] not in SOURCE_SKIP}
    count = {lv: sum(1 for v in rows.values() if v["level"] == lv) for lv in ("常规", "难", "无")}
    root = [v for v in rows.values() if v["level"] == "无" and not v["blocked"]]
    chain = [v for v in rows.values() if v["level"] == "无" and v["blocked"]]
    hard = [v for v in rows.values() if v["level"] == "难"]
    lines = ["# 物品来源分析", "",
             "由 `tools/qa/year_bot/source_check.gd` 静态推出（不跑游戏）：从商店、作物、四季采集点、清障砍树、旧矿第 1 段、钓鱼、捉虫、"
             "鸡牛羊、果树、4 心以内心愿谢礼出发，按机器、合成、料理配方反复往下推。“难”是只能靠宠物好感 1000 挖宝、5 心以上心愿谢礼或试炼之窟拿到。"
             "没算委托、信件附件、节日和主线奖励；工具、旧档物件、遗物、界面图标不在统计里。完整结果在 `物品来源.json`。", "",
             f"共 {len(rows)} 件：常规来源 {count['常规']} 件，只有难来源 {count['难']} 件，第一年推不出来源 {count['无']} 件"
             f"（其中根源 {len(root)} 件、连带 {len(chain)} 件）。", "",
             "## 根源：游戏里没有任何产出途径", "",
             "这些物品在商店、采集、矿洞、钓鱼、牲畜、机器、合成、料理、心愿谢礼里都找不到产出（代码里按编号和名字全局搜过）。", "",
             "| 物品 | 编号 | 类别 |", "|---|---|---|"]
    lines += [f"| {v['name']} | `{k}` | {v['cls']} |" for k, v in rows.items() if v["level"] == "无" and not v["blocked"]]
    lines += ["", "## 连带：要用到上面那些或锭，推不出来", "", "| 物品 | 类别 | 卡在哪 |", "|---|---|---|"]
    lines += [f"| {v['name']} | {v['cls']} | {v['blocked'][0]} |" for v in chain]
    lines += ["", "## 只有难拿的来源", "", "| 物品 | 类别 | 最近的来源 |", "|---|---|---|"]
    lines += [f"| {v['name']} | {v['cls']} | {v['via']} |" for v in hard]
    (out / "物品来源.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def _cmd_delta(now: dict, before: dict) -> tuple[int, int, dict]:
    """两次累计命令统计相减：这一年的成功数、失败数、各失败原因次数。"""
    ok = fail = 0
    errors: dict[str, int] = {}
    for act, s in now.items():
        b = before.get(act, {})
        ok += int(s.get("ok", 0)) - int(b.get("ok", 0))
        fail += int(s.get("fail", 0)) - int(b.get("fail", 0))
        for e, n in s.get("errors", {}).items():
            k = f"{act}:{e}"
            d = int(n) - int(b.get("errors", {}).get(e, 0))
            if d > 0:
                errors[k] = errors.get(k, 0) + d
    return ok, fail, errors


def _main_text(y: dict) -> str:
    seen = y.get("seen", {})
    parts = [f"修复 {y.get('regions', 0)}/11 处"]
    if int(y.get("restored_day", -1)) > 0:
        parts.append(f"11 处修完于{day_text(int(y['restored_day']))}" + ("（期限内）" if y.get("on_time") else "（超期）"))
    if "joint" in seen:
        parts.append(f"联合祭典过场 第{int(seen['joint'])}天")
    if y.get("normal_ending"):
        parts.append("普通结局已记")
    if "hidden" in seen or y.get("hidden_ending"):
        parts.append("隐藏结局已演" + (f"（第{int(seen['hidden'])}天）" if "hidden" in seen else ""))
    ev = y.get("evaluation", {})
    if "evaluation" in seen:
        parts.append(f"三年评价 第{int(seen['evaluation'])}天演过，{ev.get('last', '?')} 分，第 {ev.get('tier', '?')} 档" + ("，纪念品存在村务所" if ev.get("stored") else ""))
    return "；".join(parts)


def write_years(results: dict, out: Path, issues: list) -> list[str]:
    """连玩多年时每年末单列：主线、结局与三年评价、节日逐年变化、村民中午位置、心愿委托、来信、商店、卡住报错、越玩越慢。返回要放进回复的要点。"""
    lines = ["# 连玩多年：每年末检查", "",
             "每年最后一天睡下后（下一年第 1 天早上）记一次；三年评价在第 4 年春 1 日回农场时演（`MainStory.EVALUATION_DAY`），修复期限是第 3 年冬 28 日（第 336 天）。",
             "“村民中午”是每年第 1 天（那天中午前就睡了则顺延一天）12:00 时 56 人在不在图上；“平均每命令”是命令本身的耗时（不含走路过时间），看有没有越玩越慢。", ""]
    notes: list[str] = []
    for route, r in results.items():
        years = r.get("years", [])
        if not years:
            continue
        name = ROUTE_NAMES.get(route, route)
        lines += [f"## {name}", "",
                  "| 年 | 主线与结局 | 节日（参加/场次，版本） | 心愿/委托完成（当年） | 来信（当年） | 商店（家数/货品） | 村民中午 | 新问题/报错 | 平均每天毫秒 | 平均每命令毫秒 | 命令失败率 |",
                  "|---|---|---|---|---|---|---|---|---|---|---|"]
        rows = {int(x["day"]): x for x in r.get("daily", [])}
        final = r.get("final") or {}
        prev_stats: dict = {}
        prev_shops: dict = {}
        prev_row: dict = rows.get(1, {})
        speed: list[float] = []
        for y in years:
            yi = int(y["year"])
            lo, hi = (yi - 1) * 112 + 1, yi * 112
            end_row = rows.get(hi + 1, final)
            fest = [f for f in r.get("festivals", []) if lo <= int(f["day"]) <= hi]
            vs = sorted({str(f.get("variant", "")) for f in fest if f.get("variant")})
            bad = [f"{f['name']}（{f['reason']}）" for f in fest if not f["ok"]]
            fest_txt = f"{sum(1 for f in fest if f['ok'])}/{len(fest)}" + (f"，{''.join(vs)} 年" if vs else "") + ("；没参加成：" + "、".join(bad[:3]) if bad else "")
            wish = int(end_row.get("wishes_done", 0)) - int(prev_row.get("wishes_done", 0))
            quest = int(end_row.get("quests_done", 0)) - int(prev_row.get("quests_done", 0))
            letters = sum(1 for d in y.get("letter_days", []) if lo <= int(d) <= hi)
            shops = y.get("shops", {})
            shop_txt = f"{len(shops)}/{sum(shops.values())}"
            if prev_shops:
                changed = [f"{k} {prev_shops.get(k, 0)}→{v}" for k, v in shops.items() if v != prev_shops.get(k, 0)]
                changed += [f"{k} 没了" for k in prev_shops if k not in shops]
                if changed:
                    shop_txt += "（" + "、".join(changed[:4]) + "）"
            noon = [n for n in r.get("npc_noon", []) if lo <= int(n["day"]) <= hi]
            noon_txt = "；".join(f"{n['visible']}/{n['total']} 人在图上，{n['areas']} 张图" + ("，不在图上：" + "、".join(n["not_on_map"][:5]) if n["not_on_map"] else "") for n in noon) or "没记到"
            new_issues = sum(1 for e in issues if route in e["routes"] and lo <= int(e["routes"][route]["day"] or 1) <= hi)
            errs = sum(1 for e in r.get("script_errors", []) if lo <= int(e["day"]) <= hi)
            stuck = [e for e in issues if e["kind"] == "卡死或报错" and route in e["routes"] and lo <= int(e["routes"][route]["day"] or 1) <= hi]
            day_rows = [rows[d] for d in range(lo, hi + 1) if d in rows]
            ms_day = sum(int(x.get("day_ms", 0)) for x in day_rows) / max(1, len(day_rows))
            cmd_ms = sum(int(v) for x in day_rows for k, v in x.get("perf", {}).items() if k.startswith("cmd:"))
            cmd_n = sum(int(x.get("cmds", 0)) for x in day_rows)
            ok, fail, errors = _cmd_delta(y.get("cmd_stats", {}), prev_stats)
            per_cmd = cmd_ms / max(1, cmd_n)
            speed.append(per_cmd)
            top = sorted(errors.items(), key=lambda e: -e[1])[:2]
            fail_txt = f"{fail * 100 / max(1, ok + fail):.0f}%" + ("（" + "、".join(f"{k} {n}" for k, n in top) + "）" if top else "")
            part = "（没满一年）" if y.get("partial") else ""
            lines.append(f"| 第{yi}年{part} | {_main_text(y)} | {fest_txt} | {wish}/{quest} | {letters} | {shop_txt} | {noon_txt} | {new_issues}/{errs}" + (f"，卡住或报错 {len(stuck)} 条" if stuck else "") +
                         f" | {ms_day:,.0f} | {per_cmd:.0f} | {fail_txt} |")
            prev_stats, prev_shops, prev_row = y.get("cmd_stats", {}), shops, end_row
        lines.append("")
        # 要点：评价、结局、变慢
        seen_eval = any("evaluation" in y.get("seen", {}) for y in years)
        last_year = max(int(y["year"]) for y in years)
        if last_year >= 4 and not seen_eval:
            notes.append(f"{name}：玩到第 {last_year} 年，三年评价没演")
        if not any(int(y.get("restored_day", -1)) > 0 for y in years):
            notes.append(f"{name}：{last_year} 年里惊蛰宫没修完（最后 {years[-1].get('regions', 0)}/11 处），普通结局、联合祭典没触发")
        if len(speed) >= 2 and speed[0] > 0 and speed[-1] / speed[0] >= 1.5:
            notes.append(f"{name}：命令越玩越慢，平均每命令从第 1 年 {speed[0]:.0f} 毫秒到第 {last_year} 年 {speed[-1]:.0f} 毫秒")
        for n in r.get("npc_noon", []):
            if n["not_on_map"]:
                notes.append(f"{name}：{day_text(int(n['day']))}中午有 {len(n['not_on_map'])} 人不在任何图上（{'、'.join(n['not_on_map'][:5])}）")
    if notes:
        lines += ["## 要点", ""] + [f"- {n}" for n in notes] + [""]
    (out / "每年检查.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return notes


def write(results: dict, out: Path, run_dir: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)  # 阶段报告目录第一次出报告时还没有
    src_path = run_dir / "物品来源.json"
    src = json.loads(src_path.read_text(encoding="utf-8")) if src_path.exists() else None
    if src:
        (out / "物品来源.json").write_text(json.dumps(src, ensure_ascii=False, indent=1), encoding="utf-8")
        write_sources(src, out)
    book = derive(results, src)
    issues = book.sorted()
    # 报告不是游戏资源：Godot 会把 .csv 当翻译表、.svg 当图片导入，生成文件让冻结回归判“源码多出文件”。放 .gdignore 跳过整个目录。
    (out / ".gdignore").write_text("", encoding="utf-8")
    for e in issues:
        for k, cause in KNOWN_CAUSES.items():
            if k in e["title"] and cause not in e["detail"]:
                e["detail"] = e["detail"] + "。" + cause
    charts = out / "图"
    charts.mkdir(parents=True, exist_ok=True)
    days = max([int(r.get("days", 0)) for r in results.values()] + [1])
    for key, title, unit, f in METRICS:
        series = {route: [(int(row["day"]), float(f(row))) for row in r.get("daily", [])] for route, r in results.items() if not r.get("missing")}
        (charts / f"{key}.svg").write_text(svg_lines(title, unit, series, days), encoding="utf-8")
    for route, r in results.items():
        rows = r.get("daily", [])
        if not rows:
            continue
        with open(out / f"每日记录_{route}.csv", "w", newline="", encoding="utf-8-sig") as fh:
            cols = ["day", "season", "weather", "money", "stamina", "end_stamina", "max_stamina", "hp", "skill_sum", "met", "friend_points", "stars_sum", "max_stars",
                    "regions", "gates", "tool_sum", "house", "greenhouse", "unlocks_open", "bag", "planted", "animals", "insects", "catalog", "items_seen",
                    "festivals", "footprints", "quests_done", "wishes_done", "shipped_total", "cmds", "day_ms"]
            wr = csv.writer(fh)
            wr.writerow(cols + ["skills"])
            for row in rows:
                wr.writerow([row.get(c, "") for c in cols] + [json.dumps(row.get("skills", {}), ensure_ascii=False)])
    meta = next(iter(results.values()), {})
    head = [f"# 整年自动试玩报告（{out.name}）", "",
            f"- 游戏代码提交 `{meta.get('commit', '')}`（出报告时工具所在提交 `{_head()}`），种子 `{meta.get('seed', '')}`，每条路线 {days} 天；运行目录 `{run_dir.as_posix()}`（日志、result.json、季末存档位置都在那里）。",
            "- 三条路线：" + "；".join(f"{ROUTE_NAMES.get(k, k)}（`{k}`）用时 {r.get('seconds', 0):.0f} 秒、命令 {sum(v['ok'] + v['fail'] for v in r.get('cmd_stats', {}).values())} 条" for k, r in results.items()),
            "- 自动玩家只用玩家能做的命令（走路按正常速度过时间），不改档、不给物品；做法和局限见 `tools/README.md` 的“整年自动试玩”。", ""]
    lines = list(head)
    lines.append("## 问题清单")
    lines.append("")
    counts: dict[str, int] = {}
    for e in issues:
        counts[e["kind"]] = counts.get(e["kind"], 0) + 1
    lines.append("| 类别 | 条数 |")
    lines.append("|---|---|")
    for k in KIND_ORDER:
        if counts.get(k):
            lines.append(f"| {k} | {counts[k]} |")
    lines.append("")
    lines.append("“走不到”一类可能是自动玩家寻路的局限，需要人工进游戏确认；最后的“参考”一类是种子店有卖、能种或能采的东西，自动玩家这一年没去拿，不算问题。其余各类按出现的路线数排序，三条路线都出现的最可能是真问题。")
    lines.append("")
    n = 0
    for kind in KIND_ORDER:
        group = [e for e in issues if e["kind"] == kind]
        if not group:
            continue
        lines.append(f"### {kind}")
        lines.append("")
        for e in group:
            n += 1
            routes = "、".join(f"{ROUTE_NAMES.get(k, k)}（{day_text(v['day']) if v['day'] else '开局'}" + (f"起，共 {v['count']} 次" if v["count"] > 1 else "") + "）" for k, v in e["routes"].items())
            lines.append(f"{n}. **{e['title']}**")
            lines.append(f"   - 在哪：{routes}")
            lines.append(f"   - 情况：{e['detail']}")
            lines.append(f"   - 怎么复现：{e['how']}")
        lines.append("")
    (out / "问题清单.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    # 季度数据
    q = list(head)
    q[0] = f"# 整年自动试玩：每季关键数据（{out.name}）"
    q.append("第一年每季末（第 28、56、84、112 天早上）和之后每年末的数值；曲线是每天早上的值，颜色固定：蓝＝均衡生活、橙＝农业偏重、青＝探索社交偏重。")
    q.append("")
    for key, title, unit, _f in METRICS:
        q.append(f"![{title}](图/{key}.svg)")
        q.append("")
    cols = [("money", "钱"), ("max_stamina", "体力上限"), ("skill_sum", "技能合计"), ("met", "认识的人"), ("friend_points", "好感点数"), ("max_stars", "最高心数"),
            ("regions", "修复处数"), ("gates", "关卡"), ("tool_sum", "工具等级合计"), ("bag", "背包格"), ("unlocks_open", "功能解锁"), ("festivals", "参加节日"),
            ("footprints", "去过的图"), ("wishes_done", "心愿完成"), ("quests_done", "委托完成"), ("items_seen", "拿到过的物品种类"), ("catalog", "图鉴")]
    for route, r in results.items():
        rows = {int(x["day"]): x for x in r.get("daily", [])}
        if not rows:
            continue
        q.append(f"## {ROUTE_NAMES.get(route, route)}")
        q.append("")
        q.append("| 时间 | " + " | ".join(c[1] for c in cols) + " |")
        q.append("|---|" + "---|" * len(cols))
        picks = [d for d in (1, 28, 56, 84, 112) + tuple(range(224, days + 1, 112)) if d in rows]
        final = r.get("final")
        for d in picks:
            row = rows[d]
            q.append(f"| {day_text(d)} | " + " | ".join(str(row.get(c[0], "")) for c in cols) + " |")
        if final:
            q.append(f"| 试玩结束后（{day_text(int(final['day']))}） | " + " | ".join(str(final.get(c[0], "")) for c in cols) + " |")
        skills = (final or {}).get("skills", {})
        q.append("")
        q.append("年底技能等级：" + "，".join(f"{k} {v}" for k, v in skills.items()))
        fest = r.get("festivals", [])
        q.append("")
        q.append("节日：" + "；".join(f"{f['name']}（{day_text(int(f['day']))}）{'参加了' if f['ok'] else '没参加成：' + f['reason']}" for f in fest))
        q.append("")
    # 命令耗时参考（无界面、单线程、和别的测试同机跑，只作量级参考，不代替性能验收）
    q.append("## 命令耗时参考")
    q.append("")
    q.append("自动玩家记下的每类命令总耗时除以次数（含失败的）；同机还有别的测试在跑，只看量级。界面里每按一次键就是一条命令，超过 100 毫秒的值得在性能任务里复查。")
    q.append("")
    agg: dict[str, list] = {}
    for r in results.values():
        for row in r.get("daily", []):
            for k, ms in row.get("perf", {}).items():
                if k.startswith("cmd:"):
                    agg.setdefault(k[4:], [0, 0])[0] += int(ms)
        for act, s in r.get("cmd_stats", {}).items():
            if act in agg:
                agg[act][1] += int(s.get("ok", 0)) + int(s.get("fail", 0))
    rows = sorted(((k, v[0] / max(1, v[1]), v[1]) for k, v in agg.items() if v[1] >= 20), key=lambda e: -e[1])
    q.append("| 命令 | 平均毫秒 | 次数（三条路线合计） |")
    q.append("|---|---|---|")
    for k, avg, n in rows[:20]:
        q.append(f"| {k} | {avg:.0f} | {n} |")
    q.append("")
    (out / "季度数据.md").write_text("\n".join(q) + "\n", encoding="utf-8")
    if days > 112:
        write_years(results, out, issues)
    summary = {"routes": {k: {"route_name": ROUTE_NAMES.get(k, k), "seconds": r.get("seconds"), "final": r.get("final"), "festivals": r.get("festivals"),
                              "exhausted_days": r.get("exhausted_days"), "passed_out_days": r.get("passed_out_days"), "cmd_stats": r.get("cmd_stats"),
                              "missing": r.get("missing", False), "years": r.get("years", []), "npc_noon": r.get("npc_noon", [])} for k, r in results.items()},
               "issues": issues, "run_dir": run_dir.as_posix()}
    (out / "汇总.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")
