extends RefCounted
## 投递只遍历现役表。旧模板只供读档、待领和配方补买查询。
const HeartEvents = preload("heart_events.gd")
const World = preload("clear_world.gd")
const Social = preload("../core/social_progression.gd")
const Village = preload("villagers.gd")
const PATH = "res://config/npc_mail.json"
static var _cfg := {}
static var _by_id := {}
static var _system := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cfg = parsed if parsed is Dictionary and parsed.get("letters") is Array else {"letters": [], "per_day": 2, "season_cap": 5}
		_index_templates()
	return _cfg


static func _index_templates() -> void:
	_by_id.clear()
	_system.clear()
	for l in _cfg.get("archive", []) + _cfg.letters: _by_id[str(l.id)] = l
	for l in _cfg.letters:
		if l.get("new_format",false) and l.has("trigger"): _system[l.trigger]=l



static func system_priority(key: String) -> int:
	var scores: Dictionary = config().system_priority
	if scores.has(key): return int(scores[key])
	return int(scores.festival if key.begins_with("festival_") else scores.other)


static func system_template(key: String) -> Dictionary:
	config()
	return _system.get(key,{})


## 实例编号（可带“/y第几年”）对应的信，没有为空。
static func letter(instance: String) -> Dictionary:
	config()
	return _by_id.get(instance.split("/")[0], {})


static func instance_of(l: Dictionary, year: int) -> String:
	return "%s/y%d" % [str(l.id), year] if str(l.kind) == "seasonal_letter" else str(l.id)


static func _year_season(day: int) -> String:
	return "%d|%d" % [(day - 1) / 112, ((day - 1) / 28) % 4]


## 季节与年度信共享季配额，并按发件人的历史寄送次数轮换。
const POOL := ["seasonal_letter", "annual_letter"]

static func instance(l: Dictionary, f: Dictionary) -> String:
	if l.kind in ["random_gift","rescue","anniversary"] or l.get("trigger","") in ["fish_shop_weather","talent_5","talent_10","craft_recipe","spring_stock"]:
		return "%s/d%d" % [l.id, int(f.day)]
	return instance_of(l, int(f.year))


static func _roll(seed_id: String, id: String, day: int) -> int:
	return ("%s|%s|%d" % [seed_id, id, day]).sha256_text().left(8).hex_to_int()


static func pool_index(l: Dictionary, seed_id: String, day: int) -> int:
	var total := 0
	for entry in l.pool: total += int(entry.weight)
	var n := _roll(seed_id, "attachment|" + str(l.id), day) % total
	for i in l.pool.size():
		n -= int(l.pool[i].weight)
		if n < 0: return i
	return -1


static func priority(l: Dictionary) -> int:
	if l.kind=="service_notice": return int(config().notice_priority.get(l.get("trigger",""),l.priority))
	return int(l.priority)


static func priority_order(a: Dictionary, b: Dictionary) -> bool:
	return priority(a) > priority(b) if priority(a) != priority(b) else str(a.id) < str(b.id)


static func due(f: Dictionary) -> Array:
	var cfg := config()
	var out := []
	var box: Dictionary = f.get("box", {})
	var day := int(f.day)
	var seasonal := 0
	var sent := {}
	var senders := {}
	var ordinary := 0
	var latest := {}
	for inst in box:
		var l := letter(str(inst))
		var on := int(box[inst])
		if l.is_empty(): continue
		if l.kind == "random_gift": latest[l.npc] = maxi(on, int(latest.get(l.npc,0)))
		if on == day and not l.kind in cfg.timely:
			ordinary += 1
			senders[l.npc] = int(senders.get(l.npc,0)) + 1
		if not l.kind in POOL: continue
		sent[l.npc] = int(sent.get(l.npc, 0)) + 1
		if _year_season(on) == _year_season(day): seasonal += 1
	var ready := []
	var pool := []
	var timely := []
	var rescue := {}
	var talents := {}
	var rescue_delivered: bool = box.keys().any(func(id): return int(box[id])==day and letter(id).get("kind")=="rescue")
	for l in cfg.letters:
		if f.has("only_trigger") and l.get("trigger","") != f.only_trigger: continue
		if box.has(instance(l,f)) or not _ok(l, f, box): continue
		if l.kind == "rescue":
			if rescue_delivered: continue
			if rescue.is_empty() or _rescue_first(l,rescue): rescue = l
		elif l.get("trigger","") in ["talent_5","talent_10"]:
			var current: Dictionary=talents.get(l.trigger,{})
			if current.is_empty() or (l.has("skill") and not current.has("skill")) or (l.has("skill")==current.has("skill") and priority_order(l,current)): talents[l.trigger]=l
		elif l.kind in cfg.timely: timely.append(l)
		else:
			if l.kind == "random_gift" and latest.has(l.npc) and day-int(latest[l.npc]) < int(cfg.gift_roll.cooldown): continue
			ready.append(l)
			if l.kind in POOL: pool.append(l)
	timely.append_array(talents.values())
	if not rescue.is_empty(): timely.append(rescue)
	timely.sort_custom(priority_order)
	for l in timely: out.append(instance(l,f))
	ready.sort_custom(priority_order)
	pool.sort_custom(_fewer_first.bind(sent))
	var k := 0
	for l in ready:
		if ordinary >= int(cfg.per_day): break
		var pick: Dictionary = l
		if l.kind in POOL:
			pick = pool[k]
			k += 1
			if seasonal >= int(cfg.season_cap): continue
		if int(senders.get(pick.npc,0)) >= int(cfg.per_sender): continue
		if pick.kind in POOL: seasonal += 1
		senders[pick.npc] = int(senders.get(pick.npc,0)) + 1
		ordinary += 1
		out.append(instance(pick,f))
	return out


static func rescue_template(accident: Dictionary) -> Dictionary:
	var best := {}
	for l in config().letters:
		if l.kind!="rescue" or not _ok(l,{"rescue":accident},{}): continue
		if best.is_empty() or _rescue_first(l,best): best=l
	return best


static func _rescue_first(a: Dictionary, b: Dictionary) -> bool:
	var score := func(r): return int(r.has("finder")) * 4 + int(r.has("areas")) * 2 + int(r.get("reason","any") != "any")
	return score.call(a) > score.call(b) if score.call(a) != score.call(b) else priority_order(a,b)


static func _fewer_first(a: Dictionary, b: Dictionary, sent: Dictionary) -> bool:
	var na := int(sent.get(str(a.npc), 0))
	var nb := int(sent.get(str(b.npc), 0))
	if na != nb: return na < nb
	if int(a.priority) != int(b.priority): return int(a.priority) > int(b.priority)
	return str(a.id) < str(b.id)


static func _ok(l: Dictionary, f: Dictionary, box: Dictionary) -> bool:
	var npc := str(l.npc)
	if l.get("trigger")=="wish_tip": return f.get("notices",{}).has("wish_tip")
	if l.kind in ["unlock","shop_notice"]:
		var notices: Dictionary=f.get("notices",{})
		return notices.has(l.trigger) and (not l.has("skill") or l.skill in notices[l.trigger].skills)
	if l.kind == "family": return int(f.get("savings",{}).get(str(int(l.milestone)), int(f.day))) < int(f.day)
	if l.kind == "rescue":
		var r: Dictionary = f.get("rescue",{})
		return not r.is_empty() and l.get("reason",r.reason) in ["any",r.reason] and (not l.has("areas") or r.area in l.areas) and (not l.has("finder") or l.finder == r.finder)
	if not f.get("met", {}).get(npc, false): return false
	var hearts := int(f.get("hearts", {}).get(npc, 0))
	var day := int(f.day)
	match str(l.kind):
		"social", "gift", "recipe", "seasonal_letter", "annual_letter":
			if hearts < int(l.get("hearts", 0)): return false
			if l.has("season") and str(l.season) != str(f.season): return false
			if l.has("year") and int(l.year) != int(f.year): return false
			return true
		"service_notice":
			match str(l.get("trigger", "")):
				"welcome": return day >= 2
				"mail_howto": return day >= 3
				"kitchen_tip": return box.keys().any(func(k): return str(letter(str(k)).get("kind", "")) == "recipe")
				"wish_tip": return f.get("notices",{}).has("wish_tip")
			return false
		"random_gift":
			var roll: Dictionary = config().gift_roll
			return hearts >= int(l.hearts) and not npc in f.get("spouse_gifts",[]) and _roll(str(f.get("seed","")),str(l.id),day)%100 < int(roll.base_percent)+hearts*int(roll.per_heart)
		"news":
			var conditions := []
			if l.has("season"): conditions.append(l.season == f.season)
			if l.has("weather"): conditions.append(l.weather == f.get("weather",""))
			return hearts >= int(l.get("hearts",0)) and (true in conditions if l.get("match","all")=="any" else not false in conditions)
		"story_invite":
			var e := HeartEvents.event(l.event)
			var npcs: Dictionary = f.get("npcs",{})
			if not npcs.has(npc) or e.is_empty() or Social.next_story(npcs[npc], day, HeartEvents.waiting.bind(npc,npcs)) != int(e.heart): return false
			var gate := World.gate_for(e.trigger.area)
			if gate!="" and not gate in f.get("gates",[]): return false
			var minute := maxi(360,int(e.trigger.get("from",0)))
			return HeartEvents.matches(e.trigger, e.trigger.area, {"day":day,"season":f.season,"weather":f.weather,"minute":minute,"festival":f.festival},Village.person(npc).get("rest",[]))
		"story_followup":
			return int(f.get("seen",{}).get(l.event,{}).get("day",-2)) == day-1
		"dating","spouse_away","anniversary":
			var rel: Array = f.get("rel",{}).get(npc,["single",0])
			var age := day-int(rel[1])
			if l.kind == "dating": return rel[0]=="dating" and age>=int(l.get("rel_days",1))
			if rel[0]!="married": return false
			if l.kind == "anniversary": return age>0 and age%112==0
			return age>=int(l.get("rel_days",1)) and npc in f.get("away",[])
		"dating_letter", "married_letter":
			var rel: Array = f.get("rel", {}).get(npc, ["single", 0])
			if str(rel[0]) != str(l.get("rel", "")) or day - int(rel[1]) < int(l.get("rel_days", 7)): return false
			if l.has("after"): return box.has(str(l.after)) and day - int(box[str(l.after)]) >= int(l.get("after_days", 7))
			return true
	return false


## 旧档没有新增分组。礼物存物品与数量，领取只读取同一份快照。
static func valid_saved(mail: Dictionary, today: int) -> bool:
	var box: Dictionary = mail.get("box",{})
	for group in ["details","draws","accepted","savings","skills","milestones","editions","notice_days"]:
		if not mail.get(group,{}) is Dictionary: return false
	for group in ["accepted","savings","skills","milestones","editions","notice_days"]:
		for on in mail.get(group,{}).values():
			if not (on is int or on is float) or on!=int(on) or on<1 or on>today: return false
	for id in box:
		var l := letter(id)
		var day := int(box[id])
		if l.is_empty() or day>today or instance(l,{"day":day,"year":(day-1)/112+1})!=id: return false
		if l.has("pool") and not mail.get("draws",{}).has(id): return false
	for id in mail.get("draws",{}):
		if not box.has(id): return false
		var draw = mail.draws[id]
		if not draw is Dictionary or draw.size()!=2: return false
		if not letter(id).get("pool",[]).any(func(e): return e.item==draw.get("item") and e.quantity==draw.get("quantity")): return false
	for id in mail.get("details",{}):
		if not box.has(id) or not mail.details[id] is Dictionary: return false
		for value in mail.details[id].values():
			if not (value is String or value is float or value is int): return false
	return true


## 信箱里显示的样子。
static func view(instance: String, day: int, sender: String) -> Dictionary:
	var l := letter(instance)
	return {"id": instance, "day": day, "sender": sender, "title": str(l.get("subject", "")), "body": str(l.get("body", "")),
		"signoff": str(l.get("signoff", "")), "attachments": l.get("attachments", {}).duplicate(), "kind": str(l.get("kind", ""))}
