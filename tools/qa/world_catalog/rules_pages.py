# -*- coding: utf-8 -*-
"""全物品总览里规则表的几页和数据指纹（2026-11-15 规则表统一）。

- data_fingerprint()：表目录 config/rules_index.json 里带 overview 的表，内容合起来的哈希（换行统一成 \\n 再算）。
  总览把它写进网页；测试 tests/tools/test_rules_overview.py 重算一遍，对不上就是数据改了、总览没重跑。
- rule_rows(d, imgs, row)：天气节日、基础数值、矿洞、奖励四页的行（列和别的页一样，见 build_overview.COLS）。
  只读表，不另算；每行最后一列写出处。
不依赖 PIL，测试可以直接导入。
"""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
INDEX = "config/rules_index.json"
SEASONS = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
SKILLS = {"farming": "种田", "foraging": "采集", "ranching": "畜牧", "catching": "捕虫", "raising": "养虫", "fishing": "钓鱼", "mining": "采矿"}
ACTIONS = {"till": "锄地", "water": "浇水", "sow": "播种", "forage": "采集", "turn_stone": "翻石块", "shake_tree": "摇树",
           "animal_touch": "摸动物", "animal_product": "收畜产品", "pet_care": "照顾宠物", "insect_feed": "喂虫", "insect_mature": "虫长成",
           "insect_breed": "繁殖成功", "insect_teach": "传艺", "battle_won": "斗虫赢", "mine_rock": "敲石头", "mine_mineral": "敲矿",
           "new_floor": "下到新的一层"}
NODES = {"stone": "石头", "amber_stone": "琥珀石", "ore1": "矿石1", "ore2": "矿石2", "ore3": "矿石3", "ore4": "矿石4", "ore5": "矿石5",
         "ore6": "矿石6", "ore": "矿石点", "coal": "煤石", "gem": "宝石点", "geode": "晶洞", "big_stone": "大石头", "fossil": "化石石"}
ORES = ["铜", "铁", "银", "金", "钨", "钛"]
WISH_KINDS = {"talk": "商量", "meet": "约定", "home": "在家", "give": "交物"}


def index():
    return json.loads((ROOT / INDEX).read_text(encoding="utf-8"))


def overview_tables():
    return [t for t in index()["tables"] if t.get("overview")]


def data_fingerprint():
    """表目录里带 overview 的表，内容合起来的哈希。"""
    h = hashlib.sha256()
    for t in sorted(overview_tables(), key=lambda t: t["id"]):
        raw = (ROOT / t["file"]).read_bytes().replace(b"\r\n", b"\n")
        h.update(t["id"].encode("utf-8") + b"\0" + hashlib.sha256(raw).hexdigest().encode("ascii") + b"\n")
    return h.hexdigest()


def summary():
    """网页“数据来源”里列的规则表目录。"""
    return [{"id": t["id"], "file": t["file"], "title": t["title"], "manages": t["manages"], "reader": t["reader"],
             "overview": t.get("overview", []), "kind": t["kind"]} for t in index()["tables"]]


def _load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def _pct(weights):
    total = sum(weights.values()) or 1
    return "、".join("%s %g%%" % (k, round(v * 100.0 / total, 1)) for k, v in weights.items() if v)


def rule_rows(d, imgs, row):
    out = []
    out += weather_rows(d, row)
    out += balance_rows(d, imgs, row)
    out += mine_rows(d, imgs, row)
    out += reward_rows(d, imgs, row)
    out += battle_rows(d, imgs, row)
    out += insect_rows(d, imgs, row)
    out += section_rows(row, "game_rules", "游戏汇总规则", "config/game_rules.json", _load("config/game_rules.json"))
    out += section_rows(row, "game_rules", "船商", "config/boat_trader.json", _load("config/boat_trader.json"))
    out += gear_rows(d, imgs, row)
    story = _load("config/story_rules.json")
    for part, label in (("main_story", "主线"), ("achievements", "成就"), ("museum", "博物馆"), ("grandparents", "祖父母线"), ("letters", "来信附件")):
        out += section_rows(row, "story", label, "config/story_rules.json", story[part])
    return out


# ---------------------------------------------------------------- 渔具
def gear_rows(d, imgs, row):
    path = "config/fishing_gear.json"
    g = _load(path)
    out = []
    labels = {"rods": "钓竿", "baits": "饵", "tackles": "浮漂钓具", "charms": "竿饰"}
    for part, label in labels.items():
        for r in g[part]:
            how = "、".join("%s %s" % (k, _compact(v)) for k, v in r.items() if k not in ("id", "name", "note"))
            out.append(row(cat="gear", sub=label, name=d.item_name(r["id"]), id="fishing_gear.%s.%s" % (part, r["id"]), kind="规则", how=how,
                           drops=r.get("note", ""), note=g["sections"][part] if not out or out[-1]["sub"] != label else "", src="%s → %s" % (path, part),
                           img=_icon(d, imgs, r["id"])))
    out += section_rows(row, "gear", "其他", path, g, skip=tuple(labels))
    return out


# ---------------------------------------------------------------- 通用：一节一行（2026-11-15 规则表统一第二轮）
def _compact(v, limit=600):
    """表里一节的值写成一行短文字（字典写“键：值”，数组用顿号连）。"""
    if isinstance(v, dict):
        s = "；".join("%s：%s" % (k, _compact(x, 200)) for k, x in v.items())
    elif isinstance(v, list):
        s = "、".join(_compact(x, 200) for x in v)
        s = "[" + s + "]" if any(isinstance(x, (dict, list)) for x in v) or len(v) <= 3 else s
    elif isinstance(v, float):
        s = "%g" % v
    else:
        s = str(v)
    return s if len(s) <= limit else s[:limit] + "……"


def section_rows(row, cat, sub, path, doc, skip=(), names=None):
    """一张表按节出行：每节一行，how 写表里的说明（sections 里有就用），drops 写内容。"""
    notes = doc.get("sections", {})
    out = []
    for key, v in doc.items():
        if key in ("schema", "note", "sections", "float_fields") or key in skip:
            continue
        out.append(row(cat=cat, sub=sub, name=(names or {}).get(key, key), id="%s.%s" % (Path(path).stem, key), kind="规则",
                       how=notes.get(key, ""), drops=_compact(v), note=doc.get("note", "") if not out else "", src="%s → %s" % (path, key)))
    return out


# ---------------------------------------------------------------- 虫子养成
def insect_rows(d, imgs, row):
    path = "config/insect_rules.json"
    t = _load(path)
    src = path
    out = []
    per = {}
    for key, label in (("INSECT_DIETS", "食性"), ("LENGTHS_MM", "体长"), ("RARE_CONDITIONS", "稀有条件"), ("SONGS", "叫声"),
                       ("ANCIENT_WEIGHTS", "复苏权重"), ("ANCIENT_PIECES", "碎块"), ("SUPERNATURAL", "超自然虫")):
        for name, v in t[key].items():
            per.setdefault(name, []).append((key, label, v))
    for name, bits in per.items():
        how, drops, where = [], [], []
        for key, label, v in bits:
            if key == "LENGTHS_MM":
                how.append("体长 %g～%g 毫米" % (v[0], v[1]))
            elif key == "INSECT_DIETS":
                how.append("食性 %s（吃%s）" % (v, "、".join(t["DIETS"].get(v, []))))
            elif key == "RARE_CONDITIONS":
                where.append("稀有：%s才出现" % t["CONDITION_TEXT"].get(v, v))
            elif key == "SONGS":
                how.append("鸣虫，叫声 %s" % v)
            elif key == "ANCIENT_WEIGHTS":
                drops.append("琥珀复苏权重 %s" % v)
            elif key == "ANCIENT_PIECES":
                drops.append("%s：%s" % ("化石块" if v["fossil"] else "含虫琥珀", "、".join(v["parts"])))
            elif key == "SUPERNATURAL":
                item = "，要带%s%s" % (_name(d, v["item"]), "（用掉）" if v.get("use") else "") if v.get("item") else ""
                where.append("超自然虫：%s%s" % (v.get("text", ""), item))
        out.append(row(cat="insect_life", sub="每种虫", name=name, id="insect_rules.%s" % name, kind="规则", how="；".join(how),
                       drops="；".join(drops), where="；".join(where), note=t["note"] if not out else "",
                       src=src + " → " + "、".join(dict.fromkeys(k for k, _, _ in bits)), img=_icon(d, imgs, name)))
    out += section_rows(row, "insect_life", "整体规则", path, t,
                        skip=("INSECT_DIETS", "LENGTHS_MM", "RARE_CONDITIONS", "SONGS", "ANCIENT_WEIGHTS", "ANCIENT_PIECES", "SUPERNATURAL"))
    return out


# ---------------------------------------------------------------- 斗虫
POOLS = {"common": "孩子抓来的普通虫", "mixed": "一只一种打法的花哨阵容", "normal": "照打法挑", "rare": "冷门虫种", "ancient": "远古虫"}
WEEKDAYS = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]


def _clock(m):
    return "%d:%02d" % (m // 60, m % 60)


_BATTLE_DECOR = {}


def _name(d, item):
    """物品名；斗虫器材、奖杯这些系统物品（runtime/item_catalog.gd 的 BATTLE_DECOR）不在物品表里，从那里取。"""
    if not _BATTLE_DECOR:
        from map_rules import gd_const
        _BATTLE_DECOR.update(gd_const((ROOT / "runtime/item_catalog.gd").read_text(encoding="utf-8"), "BATTLE_DECOR") or {})
    return _BATTLE_DECOR.get(item) or d.item_name(item)


def _items_text(d, items):
    return "、".join("%s×%d" % (_name(d, k), v) for k, v in items.items())


def _rule_text(rule):
    parts = []
    if "element" in rule:
        parts.append("只用%s系" % rule["element"])
    if "size_max" in rule:
        parts.append("体型不超过 %g 倍" % rule["size_max"])
    if "size_min" in rule:
        parts.append("体型至少 %g 倍" % rule["size_min"])
    if rule.get("kinds"):
        parts.append("只用" + "、".join({"normal": "普通虫", "fused": "融合虫", "ancient": "远古虫"}.get(k, k) for k in rule["kinds"]))
    if rule.get("same_species"):
        parts.append("同一种虫")
    parts.append("出 %d 只" % rule.get("count", 3))
    return "，".join(parts)


def battle_rows(d, imgs, row):
    b = _load("config/battle_rules.json")["dojo"]
    src = "config/battle_rules.json → dojo"
    f = b["fields"]
    out = [row(cat="battle", sub="斗虫塔", name="斗虫塔", id="dojo", kind="规则",
               how="%s～%s 开，%s休息；每套阵容 %d 只，%d 胜晋级" % (_clock(b["OPEN_MINUTE"]), _clock(b["CLOSE_MINUTE"]), WEEKDAYS[b["CLOSED_WEEKDAY"]], b["TEAM_SIZE"], b["SERIES_WINS"]),
               note=b["note"], src=src)]
    for i, k in enumerate(b["KEEPERS"]):
        floor = i + 1
        rw = b["REWARDS"][i]
        extra = []
        if k.get("smart"):
            extra.append("总挑克制")
        if k.get("favorite"):
            extra.append("一定有%s阵容" % b["ARCHETYPES"][k["favorite"]]["name"])
        if k.get("star_floor"):
            extra.append("属性至少按 %s 星" % k["star_floor"])
        if k.get("star_cap"):
            extra.append("属性最多按 %s 星、等级低 %d 级" % (k["star_cap"], k.get("level_drop", 0)))
        gate = b["GATES"].get(str(floor), "")
        out.append(row(cat="battle", sub="斗虫塔·守关人", name="第 %d 层 %s" % (floor, k["name"]), id="dojo.KEEPERS.%d" % i, kind="规则",
                       how="虫：%s%s" % (POOLS.get(k["pool"], k["pool"]), "；" + "，".join(extra) if extra else ""),
                       drops="%dG%s；称号“%s”" % (rw["money"], "、" + _items_text(d, rw["items"]) if rw["items"] else "", rw["title"]),
                       where="要先修好惊蛰宫 %s" % gate if gate else "", note=k.get("note", ""), src=src + ".KEEPERS[%d]、REWARDS[%d]" % (i, i)))
    for key, a in b["ARCHETYPES"].items():
        out.append(row(cat="battle", sub="斗虫塔·阵容", name="%s阵容" % a["name"], id="dojo.ARCHETYPES.%s" % key, kind="规则",
                       how="打法 %s" % a["tactic"], drops="、".join(a["species"]), note=f.get("ARCHETYPES", ""), src=src + ".ARCHETYPES.%s" % key))
    for key, c in b["CHALLENGES"].items():
        out.append(row(cat="battle", sub="限定挑战", name=c["name"], id="dojo.CHALLENGES.%s" % key, kind="规则", how=_rule_text(c["rule"]),
                       drops="打通给%s、称号“%s”" % (_name(d, c["trophy"]), c["title"]), where="斗虫塔普通段位到第 %d 层开放" % b["CHALLENGE_OPEN_RANK"],
                       note=f.get("CHALLENGES", ""), src=src + ".CHALLENGES.%s" % key, img=_icon(d, imgs, c["trophy"])))
    out.append(row(cat="battle", sub="周六擂台赛", name="周六擂台赛", id="dojo.ARENA", kind="规则",
                   how="%s %s～%s，切磋档位 %d 档以上的村民参加" % (WEEKDAYS[b["ARENA_WEEKDAY"]], _clock(b["ARENA_OPEN"]), _clock(b["ARENA_CLOSE"]), b["ARENA_MIN_TIER"]),
                   drops="积分 " + "、".join("第 %s 名 %d" % (k, v) for k, v in b["ARENA_POINTS"].items()) + "；赛季前三名 " + "、".join("%dG" % x for x in b["SEASON_PRIZES"]),
                   src=src + ".ARENA_*、SEASON_PRIZES"))
    out.append(row(cat="battle", sub="斗虫大会", name="斗虫大会", id="dojo.CUP", kind="规则",
                   how="8 人签、三轮单败，每人报 %d 只；对手：%s" % (b["CUP_TEAM"], "、".join(b["CUP_ENTRANTS"])),
                   drops="；".join("第 %s 名 %dG、%s" % (k, v["money"], _items_text(d, v["items"])) for k, v in b["CUP_PRIZES"].items()),
                   where="按解锁进度的对手档位 " + "、".join("%d～%d" % (x[0], x[1]) for x in b["CUP_STAGE_TIERS"]),
                   note="连霸称号“%s”。%s" % (b["CUP_STREAK_TITLE"], f.get("CUP_STAGE_TIERS", "")), src=src + ".CUP_*"))
    for fl, t in b["TRIALS"].items():
        extra = []
        if t.get("blind"):
            extra.append("盲派")
        if t.get("no_grass"):
            extra.append("不能引草、不能收虫")
        if t.get("series"):
            extra.append("三局两胜")
        out.append(row(cat="battle", sub="试炼之窟斗虫台", name="第 %s 层 %s" % (fl, t["name"]), id="dojo.TRIALS.%s" % fl, kind="规则",
                       how=_rule_text(t["rule"]) + ("；" + "、".join(extra) if extra else ""), note=f.get("TRIALS", ""), src=src + ".TRIALS.%s" % fl))
    out.append(row(cat="battle", sub="斗虫塔", name="星级属性总值", id="dojo.STAR_TOTAL", kind="规则",
                   how="、".join("%s 星 %d" % (k, v) for k, v in b["STAR_TOTAL"].items()), note=f.get("STAR_TOTAL", ""), src=src + ".STAR_TOTAL"))
    br = _load("config/battle_rules.json")
    rt = br["rival_tiers"]
    out.append(row(cat="battle", sub="对手分级", name="对手能用的虫", id="rival_tiers", kind="规则",
                   how="修好 %s 前只有普通虫；修好 %s 前没有远古虫；修好 %s 前没有超自然虫" % (rt["FUSED_REGION"], rt["ANCIENT_REGION"], rt["SUPER_REGION"]),
                   drops="超自然虫：" + "、".join(rt["SUPERNATURAL"]), note=rt["note"], src="config/battle_rules.json → rival_tiers"))
    pc = br["pace"]
    out.append(row(cat="battle", sub="对局节奏", name="对局节奏", id="pace", kind="规则",
                   how="开头 %g 秒直接伤害从 %g 倍匀速升到满（试探期），招牌招、专属招开头最低 %g 倍；伤害整体 ×%g、出手间隔 ×%g；%g 秒后每秒再加 %g%%（越打越急）；"
                       "体力低于 %g%% 的一方出手间隔 ×%g；开打 %g 秒内打不倒（留 5%% 体力）；一场最多 %g 秒；攻防比取 %g 次方；开场类效果（鸣唱、炫光、耐寒、朝生暮死）时长 ×%g" % (
                           pc["pace_open_for"], pc["pace_open"], pc["pace_special_floor"], pc["pace_damage"], pc["pace_tempo"], pc["pace_late_from"], pc["pace_late_rate"] * 100,
                           pc["pace_brink_hp"] * 100, pc["pace_brink"], pc["pace_min_ko"], pc["time_limit"], pc["ratio_curve"], pc["pace_entry_scale"]),
                   note=pc["note"], src="config/battle_rules.json → pace"))
    fam = {}
    for sp, k in br["families"]["FAMILY"].items():
        fam.setdefault(k, []).append(sp)
    for k, members in fam.items():
        out.append(row(cat="battle", sub="斗虫类别", name=k, id="families.%s" % k, kind="规则", drops="、".join(members),
                       note=br["families"]["note"] if k == next(iter(fam)) else "", src="config/battle_rules.json → families.FAMILY"))
    sk = br["skills"]
    learners = {}
    for sp, moves in sk["SPECIES"].items():
        for mv in moves:
            learners.setdefault(mv, []).append(sp)
    kinds = {"physical": "近身", "magic": "远程", "buff": "增益", "debuff": "减益", "poison": "毒", "heal": "回复", "special": "特殊"}
    for name, s in sk["SKILLS"].items():
        head = "%s%s" % (kinds.get(s.get("kind"), s.get("kind", "")), "·%s系" % s["element"] if s.get("element") else "")
        rest = "、".join("%s %s" % (k, v) for k, v in s.items() if k not in ("kind", "element"))
        tags = [t for t, ok in (("秘传", name in sk["SECRET"]), ("远程", name in sk["RANGED"])) if ok]
        who = learners.get(name, [])
        out.append(row(cat="battle", sub="斗虫招式", name=name, id="skills.SKILLS.%s" % name, kind="规则", how=head + ("（%s）" % "、".join(tags) if tags else ""),
                       drops=rest, where=("能学的虫：" + "、".join(who)) if who else "", note=sk["note"] if not out or out[-1]["sub"] != "斗虫招式" else "",
                       src="config/battle_rules.json → skills.SKILLS.%s；逐种招单 skills.SPECIES" % name))
    ps = br["passives"]
    for sp, p in ps["species"].items():
        params = "、".join("%s %g" % (k, p[k]) for k in ("p", "t") if k in p)
        out.append(row(cat="battle", sub="习性被动", name="%s：%s" % (sp, p["name"]), id="passives.species.%s" % sp, kind="规则",
                       how="机制 %s%s" % (p["kind"], "（%s）" % params if params else "（默认参数）"),
                       note=ps["note"] if out[-1]["sub"] != "习性被动" else "", src="config/battle_rules.json → passives.species", img=_icon(d, imgs, sp)))
    return out


def _icon(d, imgs, item):
    k = d.item_key(item)
    it = d.items.get(k, {}) if k else {}
    return imgs.key(it.get("icon") or it.get("map") or "")


# ---------------------------------------------------------------- 天气节日
def weather_rows(d, row):
    w = _load("config/weather.json")
    vil = _load("config/villagers.json")
    names = {k: d.loc.get(v, k) for k, v in w["weathers"].items()}
    out = []
    for season, weights in w["weights"].items():
        out.append(row(cat="weather", sub="天气权重", name="%s天的天气" % SEASONS[season], id="weights.%s" % season, kind="规则",
                       how=_pct({names[k]: v for k, v in weights.items()}), where="%s季每天（固定天气日除外）" % SEASONS[season],
                       note=w["weights_note"], src="config/weather.json → weights.%s" % season))
    for i, f in enumerate(w.get("fixed_days", [])):
        out.append(row(cat="weather", sub="固定天气日", name="%s %d 日固定%s" % (SEASONS[f["season"]], f["day"], names[f["weather"]]),
                       id="fixed_days.%d" % i, kind="规则", how="天气固定：%s" % names[f["weather"]], where="每年%s季第 %d 天" % (SEASONS[f["season"]], f["day"]),
                       note=f.get("why", ""), src="config/weather.json → fixed_days[%d]" % i))
    fest = w["festivals"]
    for fid, f in vil["festivals"].items():
        weather = fest.get("except", {}).get(fid, {}).get("weather", fest["default"])
        why = fest.get("except", {}).get(fid, {}).get("why", fest.get("why", ""))
        venues = "、".join(dict.fromkeys(p.get("venue", "") for p in f.get("phases", []) if p.get("venue")))
        hours = "、".join("%d:%02d～%d:%02d" % (p["from"] // 60, p["from"] % 60, p["to"] // 60, p["to"] % 60) for p in f.get("phases", []) if "from" in p)
        out.append(row(cat="weather", sub="节日", name=f.get("name", fid), id=fid, kind="节日", how="天气固定：%s" % names[weather],
                       where="每年%s季第 %d 天%s" % (SEASONS[f["season"]], int(f["day"]), "（%s）" % venues if venues else ""),
                       again=hours, note=why,
                       src="日期 config/villagers.json → festivals.%s（原件 docs/design_source/festival_mail_v1_4/）；天气 config/weather.json → festivals" % fid))
    for i, f in enumerate(w.get("fixed_after_festivals", [])):
        out.append(row(cat="weather", sub="固定天气日", name="%s %d 日固定%s" % (SEASONS[f["season"]], f["day"], names[f["weather"]]),
                       id="fixed_after_festivals.%d" % i, kind="规则", how="天气固定：%s" % names[f["weather"]],
                       where="每年%s季第 %d 天" % (SEASONS[f["season"]], f["day"]), note=f.get("why", ""),
                       src="config/weather.json → fixed_after_festivals[%d]" % i))
    return out


# ---------------------------------------------------------------- 基础数值（含钓鱼手感）
def balance_rows(d, imgs, row):
    b = _load("config/balance.json")
    ff = _load("config/fishing_feel.json")
    out = []
    st = b["STAMINA"]
    src = "config/balance.json → STAMINA"
    out.append(row(cat="balance", sub="体力", name="体力上限", id="STAMINA", kind="规则",
                   how="开局 %d，封顶 %d；技能每升一级 +%d，惊蛰宫每修好一处 +%d，第一次吃到每道滋补料理 +%d" % (st["start"], st["cap"], st["per_skill_level"], st["per_ruin"], st["per_tonic"]),
                   note=st["note"], src=src))
    out.append(row(cat="balance", sub="体力", name="滋补料理（第一次吃 +%d 上限）" % st["per_tonic"], id="STAMINA.tonic_dishes", kind="规则",
                   drops="、".join(d.item_name(x) for x in st["tonic_dishes"]), note="料理回的体力 ×%d（体力上限 100→300 时同比放大）" % st["food_scale"],
                   src=src + ".tonic_dishes"))
    sk = b["SKILLS"]
    out.append(row(cat="balance", sub="技能经验", name="技能等级要的经验", id="SKILLS.thresholds", kind="规则",
                   how="、".join("%d 级 %d" % (i + 1, x) for i, x in enumerate(sk["thresholds"])), where="七项技能都一样",
                   note=sk["note"], src="config/balance.json → SKILLS.thresholds"))
    for act, (skill, n) in sk["xp_actions"].items():
        out.append(row(cat="balance", sub="技能经验", name="%s" % ACTIONS.get(act, act), id="SKILLS.xp_actions.%s" % act, kind="规则",
                       how="%s经验 +%d" % (SKILLS.get(skill, skill), n), src="config/balance.json → SKILLS.xp_actions.%s" % act))
    h = sk["xp_harvest"]
    out.append(row(cat="balance", sub="技能经验", name="收获作物", id="SKILLS.xp_harvest", kind="规则",
                   how="种田经验 +%d，品质每高一档 +%d，变异 +%d；果树每个果子 +%d" % (h["base"], h["per_quality"], h["mutated"], sk["xp_orchard_per_fruit"]),
                   src="config/balance.json → SKILLS.xp_harvest、xp_orchard_per_fruit"))
    a = sk["xp_animal_collected"]
    out.append(row(cat="balance", sub="技能经验", name="收牲畜产物", id="SKILLS.xp_animal_collected", kind="规则",
                   how="畜牧经验 +%d，当天摸过 +%d" % (a["base"], a["touched"]), src="config/balance.json → SKILLS.xp_animal_collected"))
    f, i = sk["xp_fish"], sk["xp_insect"]
    out.append(row(cat="balance", sub="技能经验", name="钓到鱼", id="SKILLS.xp_fish", kind="规则",
                   how="钓鱼经验 +%d，每颗星 +%d，完美 +%d" % (f["base"], f["per_star"], f["perfect"]), src="config/balance.json → SKILLS.xp_fish"))
    out.append(row(cat="balance", sub="技能经验", name="捉到虫", id="SKILLS.xp_insect", kind="规则",
                   how="捕虫经验 +%d，每颗星 +%d，第一次捉到这种 +%d" % (i["base"], i["per_star"], i["first"]), src="config/balance.json → SKILLS.xp_insect"))
    tr = b["INSECT_TRAINING"]
    out.append(row(cat="balance", sub="虫子锻炼", name="锻炼一次", id="INSECT_TRAINING", kind="规则",
                   how="这种打法熟练度 +%d（满 100），虫子经验 +%d；每只每天一次" % (tr["gain"], tr["xp"]), note=tr["note"], src="config/balance.json → INSECT_TRAINING"))
    fsrc = "config/fishing_feel.json"
    out.append(row(cat="balance", sub="钓鱼手感", name="咬钩", id="bite", kind="规则",
                   how="等 %g～%g 秒，试探 %d～%d 次，每次间隔 %g～%g 秒（最多 %d 次）；挂饵没写特别效果的等待 ×%g；%d:%02d 以后算夜里" % (
                       ff["bite_wait"][0], ff["bite_wait"][1], ff["bite_teases"][0], ff["bite_teases"][1], ff["bite_gap"][0], ff["bite_gap"][1], ff["bite_gaps"],
                       ff["bait_default_wait"], ff["night_minute"] // 60, ff["night_minute"] % 60),
                   note=ff["bite_note"], src=fsrc + " → bite_*"))
    b3 = ff["bite3"]
    out.append(row(cat="balance", sub="钓鱼手感", name="上钩开头", id="bite3", kind="规则",
                   how="鱼从远处（深度 %g）开始，开头 %g 秒不会逃，宝箱进度退回速度 ×%g" % (b3["start_depth"], b3["escape_grace"], b3["treasure_decay"]),
                   note=ff["bite3_note"], src=fsrc + " → bite3"))
    for ver, tug in ff["tug"].items():
        out.append(row(cat="balance", sub="钓鱼手感", name="拉扯（bite %s）" % ver, id="tug.%s" % ver, kind="规则",
                       how="、".join("%s %s" % (k, v) for k, v in tug.items()), note=ff["tug_note"], src=fsrc + " → tug.%s" % ver))
    out.append(row(cat="balance", sub="钓鱼手感", name="宝箱出现", id="treasure_chance", kind="规则",
                   how="每次上钩 %g%%（bite 1 的旧记录 %g%%），寻宝天赋 ×%g" % (ff["treasure_chance"] * 100, ff["treasure_chance_bite1"] * 100, ff["treasure_seeker_scale"]),
                   note=ff["treasure_note"], src=fsrc + " → treasure_*"))
    out.append(row(cat="balance", sub="钓鱼手感", name="鱼竿等级", id="rod", kind="规则",
                   how="每升一级收线和提竿窗口 +%g%%，大鱼二抽的机会 +%g%%" % (ff["rod_boost_per_level"] * 100, ff["rod_big_per_level"] * 100),
                   src=fsrc + " → rod_*"))
    out.append(row(cat="balance", sub="钓鱼手感", name="引擎通用值", id="baseline", kind="规则",
                   how="、".join("%s %s" % (k, v) for k, v in ff["baseline"].items()), note=ff["baseline_note"], src=fsrc + " → baseline"))
    # 打击手感（2026-11-15）：砍、敲、割每类被打的东西一行，[普通一下, 最后一下]
    hf = _load("config/hit_feel.json")
    hsrc = "config/hit_feel.json"
    for tid, t in hf["targets"].items():
        out.append(row(cat="balance", sub="打击手感", name="打%s" % "、".join(t["kinds"]), id="targets.%s" % tid, kind="规则",
                       how="顿帧 %d／%d 帧，震屏 %g／%g，回弹 %g／%g，材料声 %s／%s，碎屑 %s %d／%d 片" % (
                           t["hitstop"][0], t["hitstop"][1], t["shake"][0], t["shake"][1], t["recoil"][0], t["recoil"][1],
                           t["sound"][0], t["sound"][1], t["chips"][0], t["chips"][1], t["chips"][2]),
                       where="普通一下／最后一下", note=hf["note"], src=hsrc + " → targets.%s" % tid))
    # 操作手感（2026-11-15 玩家体验）
    cf = _load("config/control_feel.json")
    csrc = "config/control_feel.json"
    out.append(row(cat="balance", sub="操作手感", name="跑、走的速度", id="control_feel.speed", kind="规则",
                   how="跑 %g、走 %g 单位/秒（一格 16 单位，约 %.1f、%.1f 格/秒），不跟镜头缩放变" % (cf["run_speed"], cf["walk_speed"], cf["run_speed"] / 16, cf["walk_speed"] / 16),
                   note=cf.get("speed_note", cf["note"]), src=csrc + " → run_speed、walk_speed"))
    out.append(row(cat="balance", sub="操作手感", name="擦角滑入、顶墙", id="control_feel.nudge", kind="规则",
                   how="直着走被挡、往旁边 %g 单位内能过就自动滑过去（速度 ×%g）；顶墙停在离墙 %g 单位内" % (cf["corner_nudge"], cf["corner_nudge_speed"], cf["wall_contact"]),
                   src=csrc + " → corner_nudge、corner_nudge_speed、wall_contact"))
    out.append(row(cat="balance", sub="操作手感", name="挥工具的输入缓冲", id="control_feel.tool_buffer", kind="规则",
                   how="挥的过程中按下用工具键，播完补挥，最多攒 %d 下" % cf["tool_buffer"], src=csrc + " → tool_buffer"))
    # 村民头顶气泡（2026-11-16）
    ve = _load("config/villager_emotes.json")
    vsrc = "config/villager_emotes.json"
    lim = ve["limits"]
    out.append(row(cat="balance", sub="村民头顶气泡", name="上限和间隔", id="villager_emotes.limits", kind="规则",
                   how="同屏最多 %d 个气泡；同一个人两次之间至少隔 %g 秒；离主角 %g 单位（约 %.0f 格）内才冒；每个显示 %g 秒；进图后头一次等 %g～%g 秒" % (
                       lim["max_bubbles"], lim["actor_gap"], lim["reach"], lim["reach"] / 16, lim["seconds"], lim["first_delay"][0], lim["first_delay"][1]),
                   note=ve["note"], src=vsrc + " → limits"))
    for r in ve["activities"]["rows"]:
        cond = ("睡着；" if r.get("asleep") else "") + ("姿势 %s；" % r["stance"] if r.get("stance") else "")
        out.append(row(cat="balance", sub="村民头顶气泡", name="在做的事：%s" % r["name"], id="villager_emotes.activities.%s" % r["id"], kind="规则",
                       how="%s在做的事里带这些词：%s → 每 %g～%g 秒冒一次：%s" % (cond, "、".join(r["words"]), r["every"][0], r["every"][1], _pct(r["emotes"])),
                       note=ve["activities"]["note"], src=vsrc + " → activities.rows"))
    for m in ve["moods"]["rows"]:
        cond = ("在户外；" if m.get("outdoors") else "") + ("季节 %s；" % "、".join(m["seasons"]) if m.get("seasons") else "") + (
            "%02d:%02d～%02d:%02d；" % (m["minutes"][0] // 60, m["minutes"][0] % 60, m["minutes"][1] // 60, m["minutes"][1] % 60) if m.get("minutes") else "")
        out.append(row(cat="balance", sub="村民头顶气泡", name="顺带的感觉：%s" % m["name"], id="villager_emotes.moods.%s" % m["id"], kind="规则",
                       how="%s轮到冒气泡时 %g%% 的机会换成 %s（这些活动不换：%s）" % (cond, m["chance"] * 100, m["emote"], "、".join(m["skip"])),
                       note=ve["moods"]["note"], src=vsrc + " → moods.rows"))
    out.append(row(cat="balance", sub="村民头顶气泡", name="专用气泡的后备", id="villager_emotes.fallback", kind="规则",
                   how="；".join("%s→%s" % (k, _pct(v)) for k, v in ve["fallback"].items() if isinstance(v, dict)),
                   note=ve["fallback"]["note"], src=vsrc + " → fallback"))
    ch = ve["chat"]
    out.append(row(cat="balance", sub="村民头顶气泡", name="两人闲聊", id="villager_emotes.chat", kind="规则",
                   how="离得 %g 单位内、站定的两人，在做同一件事、或在做的事带 %s 或以 %s 开头；面朝对方，每 %g～%g 秒换一个人冒，%d～%d 句后歇 %g～%g 秒：%s；%g%% 的机会冒自己在做的事的气泡" % (
                       ch["distance"], "、".join(ch["words"]), "、".join(ch["with"]), ch["turn"][0], ch["turn"][1], ch["turns"][0], ch["turns"][1],
                       ch["pause"][0], ch["pause"][1], _pct(ch["emotes"]), ch.get("own_activity", 0) * 100),
                   note=ch["note"], src=vsrc + " → chat"))
    for wid, w in ve["weather"].items():
        if not isinstance(w, dict):
            continue
        out.append(row(cat="balance", sub="村民头顶气泡", name=w["name"], id="villager_emotes.weather.%s" % wid, kind="规则",
                       how="%s每 %g～%g 秒冒一次：%s" % ("天气 %s、在户外走着；" % "、".join(w["weather"]) if w.get("weather") else "", w["every"][0], w["every"][1], _pct(w["emotes"])),
                       note=ve["weather"]["note"], src=vsrc + " → weather.%s" % wid))
    pl = ve["player"]
    out.append(row(cat="balance", sub="村民头顶气泡", name="对着主角的反应", id="villager_emotes.player", kind="规则",
                   how="走近 %g 单位内、好感 %d 星起：%g%% 冒 happy，%d 星起冒 heart（%g 秒内不重复）；拿着送过他的东西走近（%g 单位内）：%s（%g 秒内不重复）；贴着他 %g 单位内超过 %g 秒冒 %s；生日当天每 %g～%g 秒冒 gift" % (
                       pl["friend"]["distance"], pl["friend"]["stars"], pl["friend"]["chance"] * 100, pl["friend"]["heart_stars"], pl["friend"]["again"],
                       pl["held"]["distance"], "、".join("%s→%s" % kv for kv in pl["held"]["tiers"].items()), pl["held"]["again"],
                       pl["blocked"]["distance"], pl["blocked"]["seconds"], pl["blocked"]["emote"], pl["birthday"]["every"][0], pl["birthday"]["every"][1]),
                   note=pl["note"], src=vsrc + " → player"))
    idle_em = ve.get("idle", {})
    if idle_em:
        out.append(row(cat="balance", sub="村民头顶气泡", name="小动作时的气泡", id="villager_emotes.idle", kind="规则",
                       how="；".join("%s→%s" % (k, _pct(v["emotes"])) for k, v in idle_em.items() if isinstance(v, dict)) + "（刚变成这个状态 %g～%g 秒内就冒）" % tuple(idle_em["react"]),
                       note=idle_em["note"], src=vsrc + " → idle"))
    # 村民站着的小动作、让路（2026-11-16）
    vi = _load("config/villager_idle.json")
    isrc = "config/villager_idle.json"
    sk = vi["skip"]
    out.append(row(cat="balance", sub="村民走位", name="不动的（固定动作）", id="villager_idle.skip", kind="规则",
                   how="坐着、泡汤、睡觉、赶路、节日站位不动；在做的事带这些词不动：%s；日程点以这些开头不动：%s" % ("、".join(sk["words"]), "、".join(sk["places"])),
                   note=sk["note"], src=isrc + " → skip"))
    for r in vi["kinds"]["rows"]:
        cond = "日程点以 %s 开头" % "、".join(r["places"]) if r.get("places") else ("在下面几家店的卖场里" if r.get("shop") else ("在做的事带 %s" % "、".join(r["words"]) if r.get("words") else "其余站着的"))
        how = "%s：%s停 %g～%g 游戏分钟，每次 %g%% 的机会走动（%s）、不走时 %g%% 的机会原地转身" % (
            cond, ("原地 %d 格内，" % r["radius"]) if "radius" in r else "", r["pause"][0], r["pause"][1], r.get("move", 0) * 100,
            "%g 格/游戏分钟" % r["speed"] if r.get("speed") else "不走", r.get("turn", 0) * 100)
        if r.get("counter"): how += "；客人（在做的事带 %s）%g%% 的机会去柜台前结账" % ("、".join(r["counter_words"]), r["counter"] * 100)
        if r.get("rest_face"): how += "；平常朝 %s，转身 %g～%g 游戏分钟就转回来" % (r["rest_face"], r["turn_for"][0], r["turn_for"][1])
        out.append(row(cat="balance", sub="村民走位", name=r["name"], id="villager_idle.kinds.%s" % r["id"], kind="规则", how=how,
                       note=vi["kinds"]["note"], src=isrc + " → kinds.rows"))
    for sid, sh in vi["shops"].items():
        if not isinstance(sh, dict):
            continue
        out.append(row(cat="balance", sub="村民走位", name="%s的看货站、结账站" % sh["name"], id="villager_idle.shops.%s" % sid, kind="规则",
                       how="卖场 %s；看货站 %d 处；结账站 (%d,%d) 面朝 %s" % (sh["rect"], len(sh["browse"]), sh["counter"][0], sh["counter"][1], sh["counter"][2]),
                       note=vi["shops"]["note"], src=isrc + " → shops.%s" % sid))
    tf = vi["traffic"]
    out.append(row(cat="balance", sub="村民走位", name="村民让路、不穿人", id="villager_idle.traffic", kind="规则",
                   how="走着的人离主角 %g 单位、离别人 %g 单位内先停下（%g 秒后冒“借过”），停够 %g 秒往旁边让 %d 格绕过去；让不开的赶路人等满 %g 秒穿过去（之后 %g 秒不管挡路），闲逛的不穿人；补回耽误的时间按 %g 倍速，最多落后 %g 游戏分钟" % (
                       tf["player_gap"], tf["gap"], tf["emote_after"], tf["wait"], tf["detour_cells"], tf["pass_after"], tf["pass_for"], 1 + tf["catch_up"], tf["max_delay"]),
                   note=tf["note"], src=isrc + " → traffic"))
    out.append(row(cat="balance", sub="村民走位", name="主角被村民挡住", id="villager_idle.traffic.player", kind="规则",
                   how="往村民身上走、脚底离他 %g 单位内的那一步不走（对话、送礼距离不变）；顶着同一个人走够 %g 秒挤过去" % (tf["player_body"], tf["push_after"]),
                   note=tf["note"], src=isrc + " → traffic.player_body、push_after"))
    return out


# ---------------------------------------------------------------- 矿洞
def mine_rows(d, imgs, row):
    m = _load("config/mine_rules.json")
    out = []
    t = m["trial"]
    tsrc = "config/mine_rules.json → trial"
    out.append(row(cat="mine", sub="试炼之窟", name="试炼之窟", id="trial", kind="规则",
                   how="%d 层，每层 %d 个点，每 %d 层一个休息点（下次能从入口直接下去）" % (t["floors"], t["nodes_per_floor"], t["rest_every"]),
                   note=t["note"], src=tsrc))
    lo = 1
    for i, tier in enumerate(t["tiers"]):
        out.append(row(cat="mine", sub="试炼之窟", name="第 %d～%d 层" % (lo, tier["to"]), id="trial.tiers.%d" % i, kind="规则",
                       how="点：" + _pct({NODES.get(k, k): v for k, v in tier["nodes"].items()}),
                       drops="石头 %d～%d；古物 %g%%、琥珀 %g%%（考古 ×%g）" % (t["stone"]["min"], t["stone"]["max"], tier["relic"] * 100, tier["amber"] * 100, t["archaeologist_scale"]),
                       src=tsrc + ".tiers[%d]" % i))
        lo = tier["to"] + 1
    a = t["amber_stone"]
    out.append(row(cat="mine", sub="试炼之窟", name="琥珀石", id="trial.amber_stone", kind="规则",
                   drops="%s 1（%g%% 是%s；考古一半机会多 1）" % (d.item_name(a["item"]), a["insect_amber_chance"] * 100, d.item_name(a["insect_amber"])),
                   src=tsrc + ".amber_stone", img=_icon(d, imgs, a["item"])))
    for item in t["relics"]:
        out.append(row(cat="mine", sub="试炼之窟·古物", name=d.item_name(item), id=item, kind="背包物品",
                       drops="试炼之窟石头里的古物（%d 种均分）" % len(t["relics"]), note=t["relics_note"], src=tsrc + ".relics", img=_icon(d, imgs, item)))
    o = m["old_mine"]
    osrc = "config/mine_rules.json → old_mine"
    out.append(row(cat="mine", sub="九曲旧矿", name="九曲旧矿", id="old_mine", kind="规则",
                   how="%d 层，每 10 层一段，每层 %d 个点，每 %d 层一个休息点" % (o["floors"], o["nodes_per_floor"], o["rest_every"]), note=o["note"], src=osrc))
    for i, s in enumerate(o["segments"]):
        ores = [k for k in s["nodes"] if k.startswith("ore")]
        out.append(row(cat="mine", sub="九曲旧矿", name="第 %d～%d 层 %s" % (i * 10 + 1, i * 10 + 10, d.loc.get(s["name"], s["name"])), id="old_mine.segments.%d" % i,
                       kind="规则", how="点：" + _pct({NODES.get(k, k): v for k, v in s["nodes"].items()}),
                       drops="矿物：" + "、".join(dict.fromkeys(d.item_name(x) for x in o["minerals"][i])),
                       note="%s；矿石点出%s矿石" % (d.loc.get(s["look"], s["look"]), "、".join(ORES[int(k[3:]) - 1] for k in ores)),
                       src=osrc + ".segments[%d]、minerals[%d]" % (i, i)))
    dr = o["drops"]
    texts = {
        "ore": "矿石 %d～%d（探矿 +%d，采矿每级 %g%% 多 1），%g%% 带一块这一段的矿物" % (dr["ore"]["min"], dr["ore"]["max"], dr["ore"]["prospector_extra"], dr["ore"]["mining_extra_per_level"] * 100, dr["ore"]["mineral_chance"] * 100),
        "stone": "石头 %d～%d；第一段 %g%%、往下 %g%% 带煤，否则 %g%% 带矿物；最后一段 %g%% 带化石（考古 ×%g）" % (dr["stone"]["min"], dr["stone"]["max"], dr["stone"]["coal_chance_first_segment"] * 100, dr["stone"]["coal_chance"] * 100, dr["stone"]["mineral_chance"] * 100, dr["stone"]["last_segment_fossil_chance"] * 100, dr["stone"]["archaeologist_scale"]),
        "big_stone": "石头 %d～%d，%g%% 带这一段的矿石 %d～%d" % (dr["big_stone"]["min"], dr["big_stone"]["max"], dr["big_stone"]["ore_chance"] * 100, dr["big_stone"]["ore_min"], dr["big_stone"]["ore_max"]),
        "coal": "煤 %d～%d（探矿 +%d）" % (dr["coal"]["min"], dr["coal"]["max"], dr["coal"]["prospector_extra"]),
        "gem": "宝石 %d（按下面宝石的权重抽；宝石猎人 %g%% 多一颗）" % (dr["gem"]["count"], dr["gem"]["gem_hunter_extra_chance"] * 100),
        "geode": "%g%% 是宝石，否则这一段的矿物 %d～%d" % (dr["geode"]["gem_chance"] * 100, dr["geode"]["mineral_min"], dr["geode"]["mineral_max"]),
        "fossil": "化石 %d（考古 %g%% 多一块）、石头 %d～%d" % (dr["fossil"]["count"], dr["fossil"]["archaeologist_extra_chance"] * 100, dr["fossil"]["stone_min"], dr["fossil"]["stone_max"]),
    }
    for kind, text in texts.items():
        out.append(row(cat="mine", sub="九曲旧矿·掉落", name=NODES[kind], id="old_mine.drops.%s" % kind, kind="规则", drops=text,
                       note="矿石点要几级镐子、敲几下、图在地上物件表（mine_ 开头的行）" if kind == "ore" else "", src=osrc + ".drops.%s" % kind))
    total = {}
    for g in o["gems"]:
        out.append(row(cat="mine", sub="九曲旧矿·宝石", name=d.item_name(g["item"]), id=g["item"], kind="背包物品",
                       drops="宝石点、晶洞：权重 %d" % g["weight"], where="第 %d 段起（第 %d 层往下）" % (g["from_segment"], (g["from_segment"] - 1) * 10 + 1),
                       note=o["gems_note"], src=osrc + ".gems", img=_icon(d, imgs, g["item"])))
    for item in dict.fromkeys(o["fossils"]):
        out.append(row(cat="mine", sub="九曲旧矿·化石", name=d.item_name(item), id=item, kind="背包物品",
                       drops="化石石、最后一段的石头（%d 种均分）" % len(o["fossils"]), where="第 %d 段" % len(o["segments"]),
                       note=o["fossils_note"], src=osrc + ".fossils", img=_icon(d, imgs, item)))
    for ex in o["stone_extras"]:
        out.append(row(cat="mine", sub="九曲旧矿·石头里顺带", name=d.item_name(ex["item"]), id=ex["item"], kind="背包物品",
                       drops="石头 %g%% 带 %d～%d" % (ex["chance"] * 100, ex["min"], ex["max"]),
                       where="第 %s 段" % "、".join(str(s + 1) for s in ex["segments"]), note=o["stone_extras_note"],
                       src=osrc + ".stone_extras", img=_icon(d, imgs, ex["item"])))
    return out


# ---------------------------------------------------------------- 奖励
def reward_rows(d, imgs, row):
    r = _load("config/reward_rules.json")
    vil = _load("config/villagers.json")
    out = []
    ft = r["fish_treasure"]
    cur = str(ft["version"])
    pool = ft["pools"][cur]
    total = sum(x[2] for x in pool) or 1
    for item, n, w in pool:
        out.append(row(cat="reward", sub="钓鱼宝箱", name=d.item_name(item), id=item, kind="背包物品",
                       drops="×%d，权重 %d（约 %g%%）" % (n, w, round(w * 100.0 / total, 1)), where="钓鱼搏鱼时出的宝箱（第 %s 版）" % cur,
                       note=ft["note"], src="config/reward_rules.json → fish_treasure.pools.%s" % cur, img=_icon(d, imgs, item)))
    for ver, rows in ft["pools"].items():
        if ver == cur:
            continue
        out.append(row(cat="reward", sub="钓鱼宝箱（旧版本）", name="宝箱第 %s 版" % ver, id="fish_treasure.pools.%s" % ver, kind="规则",
                       drops="、".join("%s×%d（%d）" % (d.item_name(x[0]), x[1], x[2]) for x in rows), note="只给记着这一版的旧抛竿记录核对",
                       src="config/reward_rules.json → fish_treasure.pools.%s" % ver))
    pd = r["pet_dig"]
    ptotal = sum(x["weight"] for x in pd["items"]) or 1
    for x in pd["items"]:
        out.append(row(cat="reward", sub="宠物挖宝", name=d.item_name(x["item"]), id=x["item"], kind="背包物品",
                       drops="×1，权重 %d（约 %g%%）" % (x["weight"], round(x["weight"] * 100.0 / ptotal, 1)),
                       where="每张户外图每天 %g%%～%g%% 机会埋一处（看宠物的挖宝训练）" % (pd["chance"][0] * 100, pd["chance"][1] * 100),
                       note=pd["note"], src="config/reward_rules.json → pet_dig", img=_icon(d, imgs, x["item"])))
    for pid, p in vil["people"].items():
        for star, w in p.get("wishes", {}).items():
            rw = w.get("reward", {})
            parts = []
            if rw.get("money"):
                parts.append("%dG" % rw["money"])
            groups = rw.get("items", [])
            if groups:
                first = groups[0] if isinstance(groups, list) else groups
                parts.append("、".join("%s×%s" % (k, v) for k, v in first.items()) + ("（另有 %d 组候选）" % (len(groups) - 1) if isinstance(groups, list) and len(groups) > 1 else ""))
            if rw.get("stamina"):
                parts.append("体力上限 +%d" % rw["stamina"])
            if rw.get("unlock"):
                parts.append("开放 %s" % rw["unlock"])
            out.append(row(cat="reward", sub="心愿谢礼", name="%s %s星：%s" % (p.get("name", pid), star, w.get("title", "")), id="%s.wishes.%s" % (pid, star),
                           kind="规则", drops="；".join(parts), how=WISH_KINDS.get(w.get("kind", ""), w.get("kind", "")), note=w.get("status", ""),
                           src="config/villagers.json → people.%s.wishes.%s.reward" % (pid, star)))
    return out
