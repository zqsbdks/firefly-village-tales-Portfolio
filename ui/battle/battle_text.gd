extends RefCounted
## 斗虫画面里必须写的字（2026-11-11 用户：游戏以后出多语言版）：虫名、招名、提示条、按钮上的字都从文本表取
## （config/localization/battle.json，由 tools/data/build_battle_text.py 生成；规定见 docs/systems/文本与输入接口.md 第七节）。
## 招名、虫名在数据里本来就是中文名：键是 battle.skill.u<名字的 UTF-8 十六进制>、battle.insect.u<…>，简中直接用原名，别的语言查表。

const Loc = preload("res://runtime/localization.gd")
const Insight = preload("res://core/battle_insight.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")
const BodyMotion = preload("res://ui/components/insect_motion.gd") ## 虫名 → 体形（招名按体形显示用）


static func _hex(text: String) -> String: return text.to_utf8_buffer().hex_encode()


## 界面上的字：battle.ui.<键>。
static func ui(key: String, args: Dictionary = {}) -> String: return Loc.t("battle.ui." + key, args)


## 招名（普通攻击没有名字）。
static func skill(id: String) -> String:
	if id == "" or id == "basic": return ""
	return Loc.wrap("battle.skill.u" + _hex(id), id)


## 招式卡上的主要效果，读取实战使用的招式条目（含旧招和改名招）。
static func skill_effect(id: String) -> String:
	var entries := InsectLife.battle_skills([id])
	if entries.is_empty(): return ""
	var entry: Dictionary = entries[0]
	var move := Tactics.move(entry)
	var lines := PackedStringArray()
	var kind := str(entry.kind)
	var prefix := "battle.effect."
	match kind:
		"special":
			lines.append(Loc.t(prefix + "special." + str(entry.special)))
		"buff", "debuff":
			lines.append(_stat_effect(entry, kind))
		"poison":
			lines.append(Loc.t("battle.effect.poison", {"seconds": entry.duration}))
		"heal":
			lines.append(Loc.t("battle.effect.heal"))
		_:
			lines.append(Loc.t("battle.effect.power_ranged" if move.get("ranged", false) else "battle.effect.power", {"power": int(entry.get("power", 0))}))
	if entry.has("on_hit_poison"):
		lines.append(Loc.t("battle.effect.poison", {"seconds": entry.on_hit_poison}))
	if entry.has("on_hit_debuff"):
		lines.append(_stat_effect(entry.on_hit_debuff, "debuff"))
	if float(move.hold) > 0.0:
		lines.append(Loc.t("battle.effect.hold", {"seconds": move.hold}))
	if float(move.get("knock", 0)) > 1.0:
		lines.append(Loc.t("battle.effect.knock"))
	if entry.has("flip_mult"):
		lines.append(Loc.t("battle.effect.flip_sure" if float(entry.flip_mult) >= 99.0 else "battle.effect.flip"))
	if entry.has("def_pierce"):
		lines.append(Loc.t("battle.effect.pierce", {"percent": roundi(float(entry.def_pierce) * 100)}))
	if entry.has("lifesteal"):
		lines.append(Loc.t("battle.effect.lifesteal", {"percent": roundi(float(entry.lifesteal) * 100)}))
	if entry.get("always_back", false):
		lines.append(Loc.t("battle.effect.back"))
	if entry.get("retreat", false):
		lines.append(Loc.t("battle.effect.retreat"))
	if entry.has("stun"):
		lines.append(Loc.t("battle.effect.stun", {"seconds": entry.stun}))
	if entry.has("wall_stun"):
		lines.append(Loc.t("battle.effect.wall_stun", {"seconds": entry.wall_stun}))
	if entry.has("self_energy"):
		lines.append(Loc.t("battle.effect.energy", {"amount": entry.self_energy}))
	if entry.get("last_stand", false):
		lines.append(Loc.t("battle.effect.last_stand"))
	return "\n".join(lines)


static func _stat_effect(effect: Dictionary, kind: String) -> String:
	var attrs: Array = effect.get("attrs", [effect.attribute])
	var names := PackedStringArray()
	for attr in attrs:
		var key := str({"攻击":"attack", "防御":"defense", "速度":"speed", "敏捷":"agility", "命中":"hit", "耐久":"endurance", "精力":"energy", "血量":"hp"}[attr])
		names.append(Loc.t("battle.effect.stat." + key))
	var stats := Loc.t("battle.effect.separator").join(names)
	if effect.has("rate"):
		return Loc.t("battle.effect.drain", {"stats": stats, "seconds": effect.time})
	var args := {"stats": stats, "percent": roundi(absf(float(effect.multiplier) - 1.0) * 100)}
	if effect.has("time"):
		args["seconds"] = effect.time
		return Loc.t("battle.effect." + kind, args)
	return Loc.t("battle.effect." + kind + "_short", args)


## 虫名。
static func insect(name: String) -> String:
	return Loc.insect(name)


## 本性（虫种的打法倾向）和打法（练出来的）的叫法。
static func style(id: String) -> String:
	return Loc.wrap("battle.style." + id, str(Tactics.STYLES.get(id, {}).get("name", ""))) if Tactics.STYLES.has(id) else ""
static func playstyle(id: String) -> String:
	return Loc.wrap("battle.playstyle." + id, str(Tactics.PLAYSTYLES.get(id, {}).get("name", id))) if id != "" else ""


## 闪开的原因叫什么（提示条用）：被动的名字；专属招、专属特性、常态飞行各有各的名字（2026-11-12）。
const EVADE_SKILL := {"slip": "扁身潜行", "lure": "灯笼光", "decoy": "抖足迷惑", "submerged": "憋气", "burrowed": "钻地", "twig": "化枝"}
static func evade_name(id: String) -> String:
	if EVADE_SKILL.has(id): return skill(str(EVADE_SKILL[id]))
	if id == "cruise": return Loc.t("battle.ui.evade_cruise")
	if id in ["slender", "many_legs", "feelers"]: return Loc.t("battle.trait." + id + ".name")
	return passive_name(id)
static func passive_name(id: String) -> String: return Insight.passive_name(id, Loc.t)


static func habit_text(bug: Dictionary) -> String:
	var id := str(bug.get("passive_kind", bug.get("passive", "")))
	if not Insight.PASSIVES.has(id): return ""
	return Insight.passive_text(id, float(bug.get("passive_p", -1)), float(bug.get("passive_t", -1)), Loc.t)


## 哪一方：0 我方、1 对手。
static func side(i: int) -> String: return Loc.t("battle.side.mine" if i == 0 else "battle.side.theirs")


## 关键事件的提示条（核心事件 → {text, good}；没有要说的返回空）。good：对我方有利。
static func callout(event: Dictionary) -> Dictionary:
	if event.has("passive_trigger"):
		var owner := clampi(int(event.get("owner", 0)), 0, 1); var p := str(event.passive_trigger)
		var what := ""
		if Loc.has("battle.callout.passive_" + p): what = Loc.t("battle.callout.passive_" + p, {"other": side(1 - owner)})
		else: what = habit_text({"passive": p})
		return {"text": Loc.t("battle.callout.passive", {"who": side(owner), "name": passive_name(p), "what": what}), "good": owner == 0}
	if event.has("fatigue"):
		var who := clampi(int(event.get("target", 0)), 0, 1)
		return {"text": Loc.t("battle.callout.tired" if event.fatigue else "battle.callout.rested", {"who": side(who)}), "good": (who == 1) == bool(event.fatigue)}
	if event.get("last_stand", false):
		var t := clampi(int(event.get("target", 0)), 0, 1)
		return {"text": Loc.t("battle.callout.last_stand", {"who": side(t)}), "good": t == 0}
	var a := clampi(int(event.get("attacker", 0)), 0, 1); var b := 1 - a
	var mine := a == 0
	var names := {"a": side(a), "b": side(b)}
	var cut: Dictionary = event.get("sever", {}) if event.get("sever", {}) is Dictionary else {}
	if not cut.is_empty():
		var part := str(cut.get("part", ""))
		return {"text": Loc.t("battle.callout.sever_" + (part if part in ["legs", "wings", "jaws"] else "other"), names), "good": mine}
	if event.has("flip"): return {"text": Loc.t("battle.callout.flip_overpower" if event.get("overpower", false) else "battle.callout.flip", names), "good": mine}
	if event.get("jaw", false): return {"text": Loc.t("battle.callout.jaw", names), "good": mine}
	if event.get("flight", false): return {"text": Loc.t("battle.callout.flight", names), "good": not mine}
	if event.get("ambush", false): return {"text": Loc.t("battle.callout.ambush", names), "good": mine}
	if event.get("scythe", false): return {"text": Loc.t("battle.callout.scythe", names), "good": mine}
	if event.get("counter", false): return {"text": Loc.t("battle.callout.counter", names), "good": not mine}
	if event.has("evade"):
		var how := names.duplicate(); how["name"] = evade_name(str(event.evade))
		return {"text": Loc.t("battle.callout.evade", how), "good": not mine}
	if event.get("venom", false): return {"text": Loc.t("battle.callout.venom", names), "good": mine}
	if event.get("back", false) and float(event.get("damage", 0)) > 0: return {"text": Loc.t("battle.callout.back", names), "good": mine}
	if event.get("critical", false): return {"text": Loc.t("battle.callout.critical", names), "good": mine}
	return {}


## 招名按体形（2026-11-17，用户 11-16 定：招名贴合真实打法，数值不变）：同一招不同体形显示不同的名字。只改显示，
## 招表键名、数值、存档都不动；先查虫名（个别外形特别的虫），再查体形（insect_motion.gd 的 KINDS），都没有就用原名。
## 翻译键 battle.skill_body.<体形或 u虫名十六进制>.u<招名十六进制>（由 tools/data/build_battle_text.py 从 BODY_NAMES 生成），缺译回退这里的中文。
static var BODY_NAMES: Dictionary = preload("res://runtime/rule_tables.gd").battle().body_names


static func _body_key(key: String) -> String: return key if key.is_valid_ascii_identifier() else "u" + _hex(key)
static func skill_body_key(key: String, id: String) -> String: return "battle.skill_body.%s.u%s" % [_body_key(key), _hex(id)]


## 这只虫用这一招时显示的名字（species 是虫种名，不带异色）。
static func skill_as(id: String, species: String) -> String:
	if id == "" or id == "basic": return ""
	var sp := species.replace("（异色）", "")
	for key in [sp, BodyMotion.kind_for(sp)]:
		var own: Dictionary = BODY_NAMES.get(key, {})
		if own.has(id): return Loc.wrap(skill_body_key(key, id), str(own[id]))
	return skill(id)
