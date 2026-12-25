extends RefCounted
## 斗虫的“看得懂”（2026-11-09，开发定（用户 2026-11-09 授权））：被动和打法的名字与说明、战后“为什么赢/输”
## （用户 2026-11-09 定：赛前不看对手，所以没有开打前的侦察）。只读斗虫核心的快照（属性、被动、战况统计、关键时刻），不改任何结算；
## 统计在核心里每一步累计，所以加速、跳过、正常播放得到同一段说明。
const Tactics = preload("battle_tactics.gd")
## 习性被动（用户 2026-11-09 改定）的通用名和效果说明；%p、%t 换成这只虫自己的参数（几率、倍率按百分比，时间按秒）。
const PASSIVES := {
	"hard_shell": ["硬壳", "受到的物理伤害 -%p"], "play_dead": ["装死", "一场一次，致命伤留 1 点体力并装死 %t 秒，这期间打不着它"],
	"scales": ["鳞粉", "近身攻击它有 %p 打偏"], "crystal_armor": ["晶甲", "受到的所有伤害 -%p（中毒除外）"],
	"grit": ["坚忍", "体力低于三成时防御 +%p"], "venom": ["毒刺", "近身打中 %p 让对方中毒 %t 秒"],
	"scythe": ["镰刀", "背击时会心率 +%p"], "horn_toss": ["角挑", "更容易把对手掀翻（×1+%p），掀翻多躺 0.3 秒"],
	"jaw_lock": ["大颚", "近身打中 %p 夹住对方 %t 秒"], "colony": ["群居", "每只还能战斗的同伴攻击 +%p"],
	"song": ["鸣唱", "开场让对方攻击降一级 %t 秒"], "flash": ["炫光", "开场让对方 %q 的出手打偏，%t 秒"],
	"frenzy": ["狂暴", "体力低于一半时敏捷 +%p"], "bounce": ["弹跳", "%p 闪开攻击，闪开后马上反击"],
	"flight": ["飞行", "贴身挨打或被夹住时 %p 飞起脱离，%t 秒内近身打不着；被丝缠住飞不了"],
	"ambush": ["伏击", "打中的第一击必定算背击"], "spines": ["刺毛", "近身攻击它的对手受 %p 反伤"],
	"vigor": ["耐力", "精力恢复 +%p"], "cold_resist": ["耐寒", "中毒伤害 -%p"],
	"ancient_power": ["远古之力", "所有属性 +8%，非远古对手攻击、速度 -5%"], "golden_molt": ["金蝉脱壳", "一场一次，倒下时以 %p 血量复活"],
	"last_stand": ["不死", "一场一次，血量归零时留 1 点"],
	"grass_rally": ["引草·斗志", "开打前撩一下，前 10 秒出手更快"], "grass_flip": ["引草·翻身", "被掀翻时撩一下，立刻翻身"],
	"grass_rest": ["引草·回气", "累了撩一下，回一截精力"]}
const STYLES := {"brawler": ["硬拼", "正面顶、角力、掀翻"], "skirmisher": ["游走", "绕着打、远程、打了就走"],
	"ambusher": ["伏击", "守着等你送上门，背后一刀"], "pouncer": ["跳扑", "蓄势扑击，抢先手"], "scrapper": ["缠斗", "贴身连咬不松口"]}
const SIDE := ["我方", "对手"]
## 属性克制环（档案 §15）：甲克刃、刃克翅、翅克毒、毒克甲；BEATEN_BY[x] 是克 x 的属性。
const BEATEN_BY := {"甲": "毒", "刃": "甲", "翅": "刃", "毒": "翅"}
const MAGIC_SKILLS := ["疾风", "流光", "酸液"]

## 领域模块也可独立运行；正式界面传入文本表查询，其他调用保留原始中文说明。
static func _word(translate: Callable, key: String, source: String, args: Dictionary = {}) -> String:
	return translate.call(key, args) if translate.is_valid() else source.format(args)


static func passive_name(id: String, translate := Callable()) -> String:
	if not PASSIVES.has(id): return ""
	return _word(translate, "battle.passive.%s.name" % id, PASSIVES[id][0])
## p、t 小于 0 时用默认参数。
static func passive_text(id: String, p: float = -1.0, t: float = -1.0, translate := Callable()) -> String:
	if not PASSIVES.has(id): return ""
	var template := _word(translate, "insect.effect." + id, PASSIVES[id][1])
	var defaults: Dictionary = Tactics.FLIGHT.default if id == "flight" else Tactics.PASSIVE_DEFAULTS.get(id, {})
	var pv: float = p if p >= 0.0 else float(defaults.get("p", 0.0))
	var tv: float = t if t >= 0.0 else float(defaults.get("t", 0.0))
	return template.replace("%p", "%d%%" % int(round(pv * 100.0))).replace("%q", "%d%%" % int(round((1.0 - pv) * 100.0))).replace("%t", ("%.1f" % tv).trim_suffix(".0"))
## 一只虫的被动说明（带它自己的叫法和参数）：叫法「效果」。
static func actor_passive_text(actor: Dictionary) -> String:
	var id := str(actor.get("passive", "none"))
	if not PASSIVES.has(id): return ""
	return "%s：%s" % [str(actor.get("passive_name", passive_name(id))), passive_text(id, Tactics.passive_arg(actor, "p"), Tactics.passive_arg(actor, "t"))]
static func style_name(id: String) -> String: return str(STYLES.get(id, ["", ""])[0])

static func _budget(stats: Dictionary) -> float:
	return float(stats["血量"]) * 0.2 + float(stats["攻击"]) + float(stats["防御"]) + float(stats["耐久"]) + float(stats["速度"]) + float(stats["敏捷"])

static func _element(source: String, translate: Callable) -> String:
	if source.is_empty(): return ""
	return _word(translate, "insect.element.u" + source.to_utf8_buffer().hex_encode(), source)


static func _pct(value: float, translate: Callable) -> String:
	return (_word(translate, "insect.report.less_percent", "不到 1%%") if value > 0.0 else _word(translate, "insect.report.zero_percent", "0%%")) if value < 0.005 else "%d%%" % int(round(value * 100.0))

## 一方取胜的原因：每个因素折算成“相当于对方血量的多少”，挑最大的几个。
static func _factors(snap: Dictionary, w: int, translate: Callable) -> Array:
	var l := 1 - w
	var actors: Array = snap.actors
	var t: Dictionary = snap.tally[w]; var u: Dictionary = snap.tally[l]
	var hl := maxf(1.0, float(actors[l].stats["血量"])); var hw := maxf(1.0, float(actors[w].stats["血量"]))
	var out := []
	var add := func(kind: String, value: float, text: String) -> void:
		if value > 0.0: out.append({"kind": kind, "value": value, "text": text})
	add.call("element", float(t.adv_bonus) / hl, _word(translate, "insect.report.element", "属性克制：{a}克{b}，{n} 下多打了对方 {hp} 血", {"a":_element(actors[w].element,translate), "b":_element(actors[l].element,translate), "n":int(t.adv_hits), "hp":_pct(float(t.adv_bonus) / hl, translate)}))
	add.call("crit", float(t.crit_bonus) / hl, _word(translate, "insect.report.crit", "{n} 次暴击多打了 {hp} 血", {"n":int(t.crits), "hp":_pct(float(t.crit_bonus) / hl, translate)}))
	add.call("back", float(t.back_bonus) / hl, _word(translate, "insect.report.back", "绕到背后打中 {n} 次，多打了 {hp} 血", {"n":int(t.backs), "hp":_pct(float(t.back_bonus) / hl, translate)}))
	add.call("poison", float(t.poison) / hl, _word(translate, "insect.report.poison", "中毒让对方掉了 {hp} 血（不看防御）", {"hp": _pct(float(t.poison) / hl, translate)}))
	add.call("flip", float(t.flip_bonus) / hl + 0.04 * float(t.flips), (_word(translate, "insect.report.size_edge", "体型压制，") if float(t.size_flips) > 0.0 else "") + _word(translate, "insect.report.flips", "{n} 次把对方掀翻", {"n": int(t.flips)}) + (_word(translate, "insect.report.on_ground", "，趁它翻倒多打了 {hp} 血", {"hp": _pct(float(t.flip_bonus) / hl, translate)}) if float(t.flip_bonus) / hl >= 0.01 else ""))
	add.call("sever", 0.05 * float(t.severs), _word(translate, "insect.report.severs", "打断了对方 {n} 处肢体（断足变慢、断翅不灵、断颚没劲）", {"n": int(t.severs)}))
	var miss := float(u.whiffs) + float(u.evaded) + float(u.blinded)
	var avg := float(u.dealt) / maxf(1.0, float(u.hits))
	add.call("dodge", miss * avg / hw + 0.5 * miss / maxf(1.0, float(u.attacks)), _word(translate, "insect.report.dodge", "对方出手 {n} 次有 {miss} 下没打中（{details}）", {"n":int(u.attacks), "miss":int(miss), "details":"、".join(_miss_parts(u, actors[w], translate))}))
	# 攻防比（伤害按“攻击÷防御”成比例，档案 §15）：我的攻击÷它的防御，比它的攻击÷我的防御高多少。
	var sw: Dictionary = actors[w].stats; var sl: Dictionary = actors[l].stats
	var edge := (float(sw["攻击"]) / maxf(1.0, float(sl["防御"]))) / maxf(0.01, float(sl["攻击"]) / maxf(1.0, float(sw["防御"])))
	if edge > 1.3: add.call("ratio", (edge - 1.0) * 0.25, _word(translate, "insect.report.ratio", "攻防比占优：同样的招，打对方比对方打回来重 {ratio} 倍（攻击÷防御）", {"ratio": "%.1f" % edge}))
	var pace := float(t.attacks) / maxf(1.0, float(u.attacks))
	if pace > 1.3: add.call("pace", (pace - 1.0) * 0.2, _word(translate, "insect.report.pace", "出手次数是对方的 {ratio} 倍（敏捷高出手快）", {"ratio": "%.1f" % pace}))
	if float(t.magic_dealt) > 0.0 and str(actors[l].get("passive", "")) == "hard_shell":
		add.call("magic", float(t.magic_dealt) / hl * 0.4, _word(translate, "insect.report.magic", "用法术打，对方的「{habit}」挡不住（法术打掉 {hp} 血）", {"habit": passive_name("hard_shell", translate), "hp": _pct(float(t.magic_dealt) / hl, translate)}))
	add.call("heal", float(t.heal) / hw, _word(translate, "insect.report.heal", "回了 {hp} 血", {"hp": _pct(float(t.heal) / hw, translate)}))
	var own := str(actors[w].get("passive", "none"))
	if float(t.prevented) > 0.0: add.call("guard", float(t.prevented) / hw, _word(translate, "insect.report.guard", "被动「{habit}」挡掉了 {hp} 血", {"habit": passive_name(own, translate), "hp": _pct(float(t.prevented) / hw, translate)}))
	if float(t.passive_bonus) > 0.0: add.call("power", float(t.passive_bonus) / hl, _word(translate, "insect.report.power", "被动「{habit}」多打了 {hp} 血", {"habit": passive_name(own, translate), "hp": _pct(float(t.passive_bonus) / hl, translate)}))
	if float(t.reflect) > 0.0: add.call("reflect", float(t.reflect) / hl, _word(translate, "insect.report.reflect", "被动「{habit}」反伤 {hp} 血", {"habit": _word(translate, "insect.habit.ue78694e5b2a9", "熔岩"), "hp": _pct(float(t.reflect) / hl, translate)}))
	var revive := 0.5 if t.passives.has("golden_molt") else (0.15 if t.passives.has("play_dead") or actors[w].get("stood", false) else 0.0)
	if revive > 0.0: add.call("revive", revive, _word(translate, "insect.report.revive", "被动「{habit}」救了一命", {"habit": passive_name("golden_molt" if t.passives.has("golden_molt") else ("play_dead" if t.passives.has("play_dead") else "last_stand"), translate)}))
	for p in ["song", "flash", "grit", "frenzy", "ambush", "scythe", "jaw_lock", "flight", "venom"]:
		if t.passives.has(p):
			var effect := passive_text(p, Tactics.passive_arg(actors[w], "p"), Tactics.passive_arg(actors[w], "t"), translate) if p == "flight" else passive_text(p, -1, -1, translate)
			add.call("passive_" + p, 0.03, _word(translate, "insect.report.habit", "被动「{habit}」生效了（{effect}）", {"habit": passive_name(p, translate), "effect": effect}))
	var ratio := _budget(actors[w].stats) / maxf(1.0, _budget(actors[l].stats))
	if ratio > 1.08: add.call("stats", (ratio - 1.0) * 1.2, _word(translate, "insect.report.stats", "属性总量高出 {percent}（等级、喂养、个体）", {"percent": _pct(ratio - 1.0, translate)}))
	if float(actors[w].get("size", 1.0)) > float(actors[l].get("size", 1.0)) * 1.1: add.call("size", 0.06, _word(translate, "insect.report.size_bonus", "体型大一档：出手更远、更重、不容易被掀翻"))
	out.sort_custom(func(x, y): return x.value > y.value)
	return out

static func _miss_parts(u: Dictionary, defender: Dictionary, translate: Callable) -> Array[String]:
	var parts: Array[String] = []
	if float(u.whiffs) > 0.0: parts.append(_word(translate, "insect.report.whiff", "扑空 {n}", {"n": int(u.whiffs)}))
	if float(u.evaded) > 0.0: parts.append(_word(translate, "insect.report.evade", "被「{habit}」闪开 {n}", {"habit": passive_name(str(defender.get("passive", "")), translate), "n": int(u.evaded)}))
	if float(u.blinded) > 0.0: parts.append(_word(translate, "insect.report.blind", "命中降低打偏 {n}", {"n": int(u.blinded)}))
	return parts

## 对付某个因素的办法（输了时给一句）。
static func _answer(kind: String, rival: Dictionary, translate: Callable) -> String:
	match kind:
		"element": return _word(translate, "insect.report.tip_element", "换一只属性不吃亏的虫（{strong}克{weak}），或带{strong}属性技能的", {"strong":_element(BEATEN_BY.get(str(rival.element), ""),translate), "weak":_element(rival.element,translate)})
		"crit": return _word(translate, "insect.report.tip_crit", "暴击看好感：多喂、多陪自己的虫，好感高了你也更容易暴击")
		"back": return _word(translate, "insect.report.tip_back", "被绕到背后：派转身快的小虫，或防御高、硬壳的虫正面顶住")
		"poison": return _word(translate, "insect.report.tip_poison", "中毒按血量掉：带耐寒、会“休息”的虫，或派爆发高的速战速决")
		"flip": return _word(translate, "insect.report.tip_flip", "被掀翻：别和更重的虫角力；喂防御、血量能变重，或派会闪的虫")
		"sever": return _word(translate, "insect.report.tip_sever", "断肢越打越亏：喂耐久（越高越难断），回家用再生液养好伤再来")
		"dodge": return _word(translate, "insect.report.tip_dodge", "老打空：派敏捷高、出手快的虫，或先拖过对方的开场削弱")
		"guard": return _word(translate, "insect.report.tip_guard", "它的被动挡伤害：{tip}", {"tip": _word(translate, "insect.report.range", "换远程招或毒") if str(rival.get("passive", "")) == "hard_shell" else _word(translate, "insect.report.use_poison", "用中毒（不吃减伤）")})
		"reflect": return _word(translate, "insect.report.tip_reflect", "刺毛反伤近身：用远程招或毒")
		"revive": return _word(translate, "insect.report.tip_revive", "它会留一口气：派耐久高、能打持久战的虫")
		"stats": return _word(translate, "insect.report.tip_stats", "属性差太多：先升级、按打法喂养（硬拼喂防御血量，游走喂速度敏捷，毒刺喂耐久）")
		"size": return _word(translate, "insect.report.tip_size", "体型差一档：同体型对决更公平，或用毒、法术这些不看体型的打法")
		"heal": return _word(translate, "insect.report.tip_heal", "它会回血：带毒或连续进攻，别给它喘息")
		"power": return _word(translate, "insect.report.tip_power", "它的被动加攻击：派防御高或会闪的虫")
		"ratio": return _word(translate, "insect.report.tip_ratio", "攻防比吃亏：喂防御、换防御高的虫，或用中毒（按血量掉，不看防御）")
		"pace": return _word(translate, "insect.report.tip_pace", "它出手比你快得多：喂敏捷，或派会闪、血厚的虫")
		"magic": return _word(translate, "insect.report.tip_magic", "硬壳挡不住法术：带休息回血、或派抗法术的虫（鳞翅、虹彩、晶甲）")
	return ""

## 战后说明：一句结论＋最多三条原因＋（输了时）一句建议，另附几条关键时刻。names 给双方显示名。
static func report(snap: Dictionary, me: int = 0, names: Array = ["我方", "对手"], translate := Callable()) -> Dictionary:
	var result: Dictionary = snap.get("result", {})
	if result.is_empty() or snap.get("tally", []).size() != 2: return {}
	var actors: Array = snap.actors
	var winner := str(result.get("winner", "draw"))
	var w := -1
	for i in 2:
		if str(actors[i].id) == winner: w = i
	var out := {"won": w == me, "draw": w == -1, "reasons": [], "tip": "", "moments": []}
	var ratios: Array = result.get("remaining_ratios", [0.0, 0.0])
	match str(result.get("reason", "")):
		"timeout": out.headline = _word(translate, "insect.report.timeout", "60 秒到时按剩余血量判：{a}剩 {ah}，{b}剩 {bh}", {"a": names[0], "ah": _pct(float(ratios[0]), translate), "b": names[1], "bh": _pct(float(ratios[1]), translate)})
		"conceded": out.headline = _word(translate, "insect.report.conceded", "{name}认输了", {"name": names[1 - w]}) if w >= 0 else "认输"
		_: out.headline = (_word(translate, "insect.report.ko", "{a}把{b}打倒了，用时 {s} 秒", {"a": names[w], "b": names[1 - w], "s": "%.1f" % float(result.get("seconds", 0.0))})) if w >= 0 else _word(translate,"battle.ui.result_draw","平局")
	if w < 0: return out
	var factors := _factors(snap, w, translate)
	out.why = _word(translate, "insect.report.why", "{name}赢在：", {"name": names[w]})
	for f in factors.slice(0, 3):
		if float(f.value) >= 0.03: out.reasons.append(str(f.text).replace("对方", str(names[1 - w])))
	if out.reasons.is_empty():
		var gap := maxf(0.0, float(snap.tally[w].dealt) / maxf(1.0, float(actors[1 - w].stats["血量"])) - float(snap.tally[1 - w].dealt) / maxf(1.0, float(actors[w].stats["血量"])))
		out.reasons.append((_word(translate, "insect.report.close", "双方相差不大，") if gap < 0.25 else "") + _word(translate, "insect.report.damage_gap", "{who}多打出相当于 {hp} 血量的伤害", {"who":names[w], "hp":_pct(gap, translate)}))
	if w != me:
		for f in factors:
			var answer := _answer(str(f.kind), actors[w], translate)
			if answer != "": out.tip = answer; break
	for m in snap.get("moments", []).slice(0, 4): out.moments.append(moment_text(m, names, translate))
	return out

static func moment_text(m: Dictionary, names: Array = ["我方", "对手"], translate := Callable()) -> String:
	var who := str(names[int(m.side)])
	var what := ""
	match str(m.kind):
		"sever": what = _word(translate, "insect.report.sever", "{who}被打断了{part}", {"who": who, "part": _word(translate, "insect.report.sever_" + (str(m.detail) if m.detail in ["legs","wings","jaws"] else "other"), {"legs":"一条足", "wings":"一只翅", "jaws":"一边颚"}.get(str(m.detail),"一处肢体"))})
		"flip": what = (_word(translate, "insect.report.size_edge", "体型压制，") if str(m.detail) == "overpower" else "") + _word(translate, "insect.report.flipped", "{who}被掀翻", {"who": who})
		"lead": what = _word(translate, "insect.report.lead", "{who}反超", {"who": who})
		"passive": what = _word(translate, "insect.report.moment", "{who}的「{habit}」生效", {"who": who, "habit": passive_name(str(m.detail), translate)})
		_: what = who + str(m.kind)
	return _word(translate, "insect.report.time", "{s} 秒 {event}", {"s":"%.1f" % float(m.t), "event":what})

## 一段文字（界面直接显示）。
static func report_text(r: Dictionary) -> String:
	if r.is_empty(): return ""
	var lines: Array[String] = [("胜利" if r.won else ("平局" if r.draw else "落败")) + "：" + str(r.headline)]
	if str(r.get("why", "")) != "": lines.append(str(r.why))
	for reason in r.reasons: lines.append("· " + str(reason))
	if str(r.tip) != "": lines.append("下次试试：" + str(r.tip))
	return "\n".join(lines)
