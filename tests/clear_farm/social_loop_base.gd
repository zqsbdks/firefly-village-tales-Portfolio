extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 社交闭环两组测试（test_clear_farm_social_loop、test_clear_farm_social_ties，路线图 M1-06）共用的做法。
## 会话的 view() 每次要整份深拷贝，一年走下来调几千次太慢：这里自己记当前是第几天、几点（睡觉回到 6:00，advance_time 走多少算多少），
## 好感、钱、背包直接读账本。
const Audit = preload("res://tools/data/social_loop_audit.gd")
const Villagers = preload("res://runtime/villagers.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const Config = preload("res://runtime/game_config.gd")
const SocialCore = preload("res://core/social_progression.gd")
const ItemNames = preload("res://runtime/item_names.gd")

var _base_slots: Array = []
var _day := 1
var _minute := 360
var _started := 0


func _begin(s) -> void:
	_base_slots = JSON.parse_string(s.ledger.to_json()).state.slots
	_day = 1
	_minute = 360


func _lap(label: String) -> void:
	print("  [%s] %.1f 秒" % [label, (Time.get_ticks_msec() - _started) / 1000.0])
	_started = Time.get_ticks_msec()


## 背包换成：开局那几格加 extra（上一轮收到的谢礼不留）。
func _restock(s, extra: Array) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = _base_slots.duplicate(true) + extra
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "背包放好要交的东西")
	s.ledger = candidate


func _patch_social(s, fields_by_id: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for id in fields_by_id:
		for k in fields_by_id[id]: doc.state.domains.game.social.npcs[id][k] = fields_by_id[id][k]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "好感状态放好")
	s.ledger = candidate


func _npc(s, id: String) -> Dictionary:
	return s._snapshot().social.npcs[id]


func _money(s) -> int:
	return int(s.ledger.resource_snapshot().money)


func _who(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id) == id: return c
	return {}


func _approach(s, c: Dictionary) -> void:
	goto(s, str(c.area), Vector2(c.position[0], c.position[1]))


func _to_minute(s, minute: int) -> void:
	if _minute < minute:
		var r: Dictionary = s.advance_time(float(minute - _minute), false)
		check(r.get("ok", false), "第 %d 天时间走到 %d:%02d：%s" % [_day, minute / 60, minute % 60, str(r.get("error", ""))])
		_minute = minute


func _next_day(s) -> void:
	home(s)
	run(s, "sleep")
	_day += 1
	_minute = 360


func _to_day(s, day: int) -> void:
	while _day < day: _next_day(s)


## 这个心愿要交的东西：{编号: 数量}。
func _wish_need(id: String, star: int) -> Dictionary:
	var out := {}
	var need: Dictionary = Config.social().npcs[id].wishes[str(star)]
	for item in need:
		if not str(item).begins_with("wish_"): out[str(item)] = int(need[item])
	return out


static func _slots_of(bundle: Dictionary) -> Array:
	var out := []
	for item in bundle: out.append({"id": str(item), "quantity": int(bundle[item]), "quality": 0})
	return out
