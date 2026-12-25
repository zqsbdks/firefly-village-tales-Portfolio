extends RefCounted
## 斗虫解说和战报（2026-11-09《斗虫场景与特效》第六节，句子暂定）：
## 斗虫馆和斗虫大会上片山文在关键时刻喊一句解说；打完榊怜司按对局记录（battle_log.gd）给一份战报；
## 村民切磋由对手村民自己说两句；试炼之窟由石台提示。句子在 data/battle_commentary.json。

const Loc = preload("res://runtime/localization.gd")
const DATA_PATH := "res://data/battle_commentary.json"
const FUMI := "片山文"
const REIJI := "榊怜司"
## 哪些场地有解说和战报。
const ANNOUNCED := ["hall", "festival"]
const MIN_GAP := 2.6 ## 两句解说至少隔几秒，免得刷屏

var data: Dictionary = {}
var venue := "hall"
var _rng := RandomNumberGenerator.new()
var _last_at := -99.0
var _used: Dictionary = {}


func _init(venue_kind: String = "hall", seed_value: int = 1) -> void:
	venue = venue_kind
	_rng.seed = seed_value
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var parsed = JSON.parse_string(text) if not text.is_empty() else null
	data = parsed if parsed is Dictionary else {}


func announced() -> bool: return venue in ANNOUNCED


## 从一组句子里挑一句（同一组轮着用，不连着重复），替换 {a}{b}{n}{m}{x}。
func pick(group: String, key: String, fill: Dictionary = {}) -> String:
	var lines: Array = data.get(group, {}).get(key, [])
	if lines.is_empty(): return ""
	var used: int = _used.get(key, -1)
	var i := _rng.randi() % lines.size()
	if lines.size() > 1 and i == used: i = (i + 1) % lines.size()
	_used[key] = i
	if group == "fumi": return Loc.format(str(lines[i]),fill) # 已停用的旁白
	return Loc.t("insect.comment.%s.%s.%d" % [group,key,i],fill)



## 片山文的一句解说；时机太密或这个场地没有解说时返回空。key 见数据文件 fumi 下的分组。
func shout(key: String, now: float, fill: Dictionary = {}, force: bool = false) -> String:
	if not announced(): return ""
	if not force and now - _last_at < MIN_GAP: return ""
	var line := pick("fumi", key, fill)
	if not line.is_empty(): _last_at = now
	return line


## 开打前、打完时对手说的话：村民切磋是对手村民，试炼之窟是石台的提示，其余场地没有。
func rival_line(moment: String, fill: Dictionary = {}) -> String:
	match venue:
		"spar": return pick("rival", moment, fill)
		"trial": return pick("trial", moment, fill)
	return ""


## 榊怜司的战报（record 是 battle_log.gd 的对局记录）：开头一句、伤害、闪躲、会心、掀翻、断肢、克制、一条建议、结尾一句。names = [我方虫名, 对方虫名]。
func report(record, names: Array) -> Array[String]:
	var me: Dictionary = record.sides[0]
	var them: Dictionary = record.sides[1]
	var fill := {"a": names[0] if names.size() > 0 else Loc.t("insect.comment.mine"), "b": names[1] if names.size() > 1 else Loc.t("insect.comment.rival")}
	var out: Array[String] = []
	out.append(pick("reiji", "intro", fill))
	fill.n = "%d" % roundi(float(me.damage)); fill.m = "%d" % roundi(float(them.damage))
	out.append(pick("reiji", "damage_more" if float(me.damage) >= float(them.damage) else "damage_less", fill))
	if int(me.dodges) > 0:
		fill.n = str(me.dodges); out.append(pick("reiji", "dodges", fill))
	else: out.append(pick("reiji", "no_dodge", fill))
	if int(me.crits) > 0:
		fill.n = str(me.crits); out.append(pick("reiji", "crits", fill))
	if int(me.flips) > 0:
		fill.n = str(me.flips); out.append(pick("reiji", "flips", fill))
	if int(me.flipped_them) > 0:
		fill.n = str(me.flipped_them); out.append(pick("reiji", "flipped_them", fill))
	if not me.severed.is_empty():
		fill.x = "、".join(me.severed); out.append(pick("reiji", "severed_mine", fill))
	if not them.severed.is_empty():
		fill.x = "、".join(them.severed); out.append(pick("reiji", "severed_theirs", fill))
	if int(me.adv_hits) > 0:
		fill.x = Loc.t("insect.comment.matchup", {"a":Loc.insect_element(record.elements[0]), "b":Loc.insect_element(record.elements[1])}); out.append(pick("reiji", "advantage_mine", fill))
	if int(me.adv_taken) > 0:
		fill.x = Loc.t("insect.comment.matchup", {"a":Loc.insect_element(record.elements[1]), "b":Loc.insect_element(record.elements[0])}); out.append(pick("reiji", "advantage_theirs", fill))
	out.append(Loc.t("insect.comment.tip." + tip_key(record), {"n": str(me.misses)}))
	out.append(pick("reiji", "outro", fill))
	var clean: Array[String] = []
	for line in out:
		if not line.is_empty(): clean.append(line)
	return clean


## 下次该怎么打：按最该改的那一条给建议。
static func tip_key(record) -> String:
	var me: Dictionary = record.sides[0]
	var won: bool = record.winner == 0
	if not won and int(me.adv_taken) > int(me.adv_hits) and int(me.adv_taken) >= 2: return "lost_disadvantage"
	if int(me.misses) >= 4 and int(me.misses) > int(me.hits): return "many_misses"
	if float(me.tired) > 4.0: return "tired"
	if int(me.flips) >= 2: return "flipped"
	if int(me.teases) == 0 and not won: return "used_no_tease"
	if won: return "won_close" if float(record.hp_ratio[0]) < 0.2 else "won_clean"
	return "lost"
