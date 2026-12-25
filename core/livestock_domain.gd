extends RefCounted
## Pure plans; synchronize from the ledger only after an atomic commit.
const Ledger = preload("inventory_ledger.gd")
const WEATHER = ["sunny", "rain", "storm", "snow", "hail", "wind", "fog"]
const UNSAFE = ["rain", "storm", "snow", "hail"]
# 档案 §10：阿竹工坊的牧棚扩建；费用由父账本原子扣除。
const EXPANSION_COST = {"money":4000,"items":[{"id":"wood","quantity":100,"quality_policy":"lowest_first"},{"id":"stone","quantity":80,"quality_policy":"lowest_first"}]}
var _config: Dictionary = {}
var _state: Dictionary = {}

static func defaults() -> Dictionary:
	# 正式晨间叼物由会话 _pet_fetch_today 按 20% 生成；这里保留 null，避免同一天重复发放。
	# 动物抚摸好感 +15：开发定（用户 2026-11-09 授权）。
	# every：吃饱几天出一次产物（新物品总表 livestock.every_days：鸡、牛每天，绵羊 3 天；主管 2026-11-11 定照总表）。
	return {"capacity": 8, "sell_sheep": false, "auto_feed": false, "affection_multiplier": 1, "pet_pickup_chance": null, "animal_touch": 15, "species": {"chicken": {"price": 800, "product": "egg", "large": "large_egg", "tool": "", "every": 1}, "cow": {"price": 1500, "product": "milk", "large": "large_milk", "tool": "milker", "every": 1}, "sheep": {"price": 2000, "product": "wool", "large": "", "tool": "shears", "every": 3}}}
## 产物品质随好感（主管 2026-11-11 定方向；概率开发定·暂定）：[好感下限, [普通, 银星, 金星, 紫星]]，从高往低找第一档；好感 300 以下全是普通、不掷骰。
const AFFECTION_QUALITY = [[900, [0.20, 0.40, 0.30, 0.10]], [600, [0.40, 0.40, 0.20, 0.0]], [300, [0.65, 0.35, 0.0, 0.0]]]
static func product_quality(s: Dictionary, affection: int) -> int:
	for row in AFFECTION_QUALITY:
		if affection < int(row[0]): continue
		var roll = draw(s); var acc = 0.0
		for i in 4:
			acc += float(row[1][i])
			if roll < acc: return i
		return 0
	return 0
static func fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}
static func exact(v: Variant, fields: Array) -> bool:
	return v is Dictionary and v.size() == fields.size() and Ledger._keys(v, fields)
func configure(config: Variant, seed_value: Variant = 1) -> Dictionary:
	if not _state.is_empty(): return fail("already_configured")
	if not exact(config, defaults().keys()) or not Ledger._json_safe(config): return fail("invalid_config")
	if not config.capacity in [8, 12] or not Ledger._integer(config.capacity) or not config.sell_sheep is bool or not config.auto_feed is bool or not config.affection_multiplier in [1, 2] or not Ledger._integer(config.affection_multiplier) or not Ledger._integer(config.animal_touch, 0, 1000): return fail("invalid_config")
	var chance = config.pet_pickup_chance
	if chance != null and (not (chance is float or chance is int) or chance < 0 or chance > 1): return fail("invalid_pickup_chance")
	if not exact(config.species, ["chicken", "cow", "sheep"]): return fail("invalid_species")
	for id in config.species:
		var d = config.species[id]
		if not exact(d, ["price", "product", "large", "tool", "every"]) or not Ledger._integer(d.price, 1) or not Ledger._id(d.product): return fail("invalid_species")
		if not d.large is String or not d.tool is String or d.large != defaults().species[id].large or d.tool != defaults().species[id].tool: return fail("invalid_species_tool")
		if not Ledger._integer(d.every, 1, 30) or int(d.every) != int(defaults().species[id].every): return fail("invalid_species_every")
	if not Ledger._integer(seed_value, 1, 2147483646): return fail("invalid_seed")
	_config = Ledger._canonical(config.duplicate(true))
	_state = {"version": 1, "config_hash": Ledger._encode(_config).sha256_text(), "day": 1, "minute": 0, "rng": int(seed_value), "next_uid": 1, "grazing": true, "animals": {}, "pet": {}}
	return {"ok": true}
func snapshot() -> Dictionary:
	return _state.duplicate(true)
func capacity() -> int:
	return _capacity(_state)
func _capacity(state: Dictionary) -> int:
	return 12 if state.get("expanded",false) else int(_config.capacity)
func save_json() -> String:
	return Ledger._encode(_state)
func load_json(raw: String) -> Dictionary:
	if raw.length() > 100000: return fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(raw) != OK: return fail("invalid_json")
	return load_snapshot(parser.data)
## 宠物能力（用户 2026-11-02，解锁门槛暂定、由对应会话处理）：好感解锁、各自的训练度加强。training 是捡拾（皮球）的训练度，
## drills 是其余四项（牧羊哨 herd、小背带 pack、信封 errand、嗅嗅布袋 treasure）；每种玩具每天练一次（drilled）。
const PET_UNLOCK = {"follow": 200, "fetch": 300, "pickup": 400, "herd": 500, "pack": 600, "errand": 800, "treasure": 1000}
const PET_TOYS = {"pet_toy": "pickup", "pet_whistle": "herd", "pet_harness": "pack", "pet_envelope": "errand", "pet_sniff_bag": "treasure"}
static func pet_drill(pet: Dictionary, skill: String) -> int:
	return int(pet.get("training", 0)) if skill == "pickup" else int(pet.get("drills", {}).get(skill, 0))
func load_snapshot(s: Variant) -> Dictionary:
	var fields=_state.keys(); fields.erase("expanded"); fields.erase("sheep")
	if s is Dictionary and s.has("expanded"): fields.append("expanded")
	if s is Dictionary and s.has("sheep"): fields.append("sheep")
	# 牧场心愿（2026-11-11）：自动喂食器 feeder、动物好感翻倍 love，完成了才有、只能是 true。
	for flag in RANCH_WISHES:
		fields.erase(flag)
		if s is Dictionary and s.has(flag): fields.append(flag)
	if _state.is_empty() or not exact(s, fields) or not Ledger._json_safe(s): return fail("invalid_state")
	# 缺字段的历史快照保留原容量；只接受真实布尔标记。
	if s.has("expanded") and (not s.expanded is bool or not s.expanded or _config.capacity!=8): return fail("invalid_expansion")
	if s.has("sheep") and not (s.sheep is bool and s.sheep): return fail("invalid_sheep")
	for flag in RANCH_WISHES:
		if s.has(flag) and not (s[flag] is bool and s[flag]): return fail("invalid_ranch_wish")
	if not Ledger._integer(s.version, 1, 1) or not s.config_hash is String or s.config_hash != _state.config_hash or not Ledger._integer(s.day, 1) or not Ledger._integer(s.minute, 0, 1439) or not Ledger._integer(s.rng, 1, 2147483646) or not Ledger._integer(s.next_uid, 1) or not s.grazing is bool: return fail("invalid_header")
	if s.day < _state.day or (s.day == _state.day and s.minute < _state.minute): return fail("time_rollback")
	if not s.animals is Dictionary or s.animals.size() > _capacity(s) or not s.pet is Dictionary: return fail("invalid_population")
	for uid in s.animals:
		var a = s.animals[uid]
		# since：几天出一次产物的动物（羊）上次出产物以后吃饱了几天（1～间隔-1，0 天不记；2026-11-11 起，旧档没有）。
		var animal_keys = ["serial", "species", "affection", "touched", "grazed", "ready", "outdoors"]
		if a is Dictionary and a.has("since"): animal_keys.append("since")
		if not exact(a, animal_keys) or not Ledger._integer(a.serial, 1, int(s.next_uid) - 1) or uid != "animal_%d" % int(a.serial) or not _config.species.has(a.species) or not Ledger._integer(a.affection, 0, 1000): return fail("invalid_animal")
		if a.has("since") and not Ledger._integer(a.since, 1, int(_config.species[a.species].every) - 1): return fail("invalid_animal")
		for k in ["touched", "grazed", "ready", "outdoors"]:
			if not a[k] is bool: return fail("invalid_animal_flag")
		if a.outdoors and (not s.grazing or s.minute < 540 or s.minute >= 1080): return fail("invalid_outdoors")
	if not s.pet.is_empty():
		var p = s.pet
		var pet_keys = ["kind", "name", "affection", "training", "care", "indoors"]
		for extra in ["drills", "drilled", "follow"]:
			if p.has(extra): pet_keys.append(extra)
		if p.has("drills") and (not p.drills is Dictionary or p.drills.keys().any(func(k): return not k in ["herd", "pack", "errand", "treasure"] or not Ledger._integer(p.drills[k], 0, 100))): return fail("invalid_pet")
		if p.has("drilled") and (not p.drilled is Array or p.drilled.any(func(t): return not t in PET_TOYS)): return fail("invalid_pet")
		if p.has("follow") and not (p.follow is bool and p.follow): return fail("invalid_pet")
		if not exact(p, pet_keys) or not p.kind in ["cat", "dog"] or not valid_name(p.name) or not Ledger._integer(p.affection, 0, 1000) or not Ledger._integer(p.training, 0, 100) or not p.indoors is bool or not exact(p.care, ["touch", "water", "food", "train"]) or s.day < 2: return fail("invalid_pet")
		for k in p.care:
			if not p.care[k] is bool: return fail("invalid_care")
	_state = Ledger._canonical(s.duplicate(true))
	return {"ok": true}
## 牧场心愿：要交的东西（[物品, 数量]）。完成后状态里记 true。
const RANCH_WISHES = {"feeder": [["wool", 3]], "love": [["large_egg", 1], ["large_milk", 1]]}
## 动物好感涨多少倍：配置的倍数，完成“好感翻倍”心愿后至少 2 倍（不叠成 4 倍）。
func love_multiplier(s: Dictionary) -> int:
	return maxi(int(_config.affection_multiplier), 2 if s.get("love", false) else 1)
static func valid_name(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length() <= 32
static func draw(s: Dictionary) -> float:
	s.rng = (int(s.rng) * 48271) % 2147483647
	return float(s.rng) / 2147483647.0
static func item(bundle: Dictionary, id: String, quantity: int, cost: bool, quality: int = 0):
	if not bundle.has("items"): bundle["items"] = []
	var entry = {"id": id, "quantity": quantity}
	if cost: entry["quality_policy"] = "lowest_first"
	else: entry["quality"] = quality
	bundle.items.append(entry)
static func require_tool(cost: Dictionary, reward: Dictionary, id: String):
	# Tool quality 0 is the adapter contract: never silently downgrade a tool.
	if not cost.has("items"): cost["items"] = []
	cost.items.append({"id": id, "quantity": 1, "quality": 0})
	item(reward, id, 1, false)
func result(s: Dictionary, cost: Dictionary = {}, reward: Dictionary = {}, events: Array = []) -> Dictionary:
	return {"ok": true, "cost": cost, "reward": reward, "candidate": s, "domain_updates": {"livestock": s.duplicate(true)}, "events": events}
## mods (host skill bonuses, all optional): care_add is extra affection per touch or pet care,
## care_mult multiplies that affection, large_at is the affection for a large product (default 600),
## extra_chance is the chance of one more product, train_add is extra pet training per session.
func plan(command: Variant, day: Variant, minute: Variant, weather: Variant, mods: Dictionary = {}) -> Dictionary:
	if _state.is_empty() or not command is Dictionary or not Ledger._json_safe(command) or not Ledger._integer(day, 1) or not Ledger._integer(minute, 0, 1439) or not weather in WEATHER: return fail("invalid_input")
	var action = command.get("action", "")
	var schemas = {"advance": ["action"], "expand": ["action"], "unlock_sheep": ["action"], "ranch_wish": ["action", "wish"], "follow": ["action", "on"], "buy": ["action", "species"], "grazing": ["action", "enabled"], "animal": ["action", "uid", "held"], "adopt": ["action", "kind"], "pet": ["action", "held"], "rename": ["action", "name"], "settle": ["action", "hay_uids"]}
	if not schemas.has(action) or not exact(command, schemas[action]): return fail("invalid_command")
	if action == "settle" and day == _state.day - 1:
		if not command.hay_uids is Array or command.hay_uids.size() > capacity(): return fail("invalid_hay")
		var replay_seen = {}
		for uid in command.hay_uids:
			if not uid is String or not _state.animals.has(uid) or replay_seen.has(uid): return fail("invalid_hay")
			replay_seen[uid] = true
		var replay = result(snapshot()); replay["already_settled"] = true; return replay
	if day != _state.day or minute < _state.minute: return fail("time_rollback_or_skipped_day")
	var s = snapshot(); var cost = {}; var reward = {}; var events: Array = []
	s.minute = int(minute)
	for uid in s.animals:
		var a: Dictionary = s.animals[uid]
		a.outdoors = s.grazing and not weather in UNSAFE and minute >= 540 and minute < 1080
		if a.outdoors and (not mods.has("pasture_fed") or uid in mods.pasture_fed): a.grazed = true
	if not s.pet.is_empty(): s.pet.indoors = weather in UNSAFE
	match action:
		"advance": pass
		"expand":
			if capacity()>=12: return fail("barn_expanded")
			s["expanded"]=true
			cost=EXPANSION_COST.duplicate(true)
			events.append({"type":"barn_expanded","capacity":12})
		"ranch_wish":
			# 原件苏禾心愿（游戏档案 §16，主管 2026-11-11 定补上，田所澄江提）：6 星交 3 份羊毛 → 自动喂食器（动物不用干草也能吃饱）；
			# 8 星“只有被好好照顾的动物，才会产出大鸡蛋和大牛奶” → 送一头小牛（牧棚满了不送），动物好感增长翻倍。要交的东西照原件，8 星交大鸡蛋、大牛奶各 1（暂定）。
			var wish = str(command.wish)
			if not RANCH_WISHES.has(wish) or s.get(wish, false): return fail("ranch_wish_done")
			for need in RANCH_WISHES[wish]: item(cost, need[0], int(need[1]), true)
			s[wish] = true
			if wish == "love" and s.animals.size() < _capacity(s) and s.next_uid < 1000000000:
				var calf = "animal_%d" % s.next_uid
				s.animals[calf] = {"serial": s.next_uid, "species": "cow", "affection": 0, "touched": false, "grazed": false, "ready": false, "outdoors": false}
				s.next_uid += 1
				events.append({"type": "animal_gift", "uid": calf})
			events.append({"type": "ranch_wish", "wish": wish})
		"unlock_sheep":
			# 档案 §16 苏禾心愿（交 5 瓶牛奶 → 牧场开始卖羊）；苏禾还不是可对话村民，先在牧场直接交（用户 2026-11-02，暂定）。
			if _config.sell_sheep or s.get("sheep",false): return fail("sheep_unlocked")
			s["sheep"]=true
			cost={"items":[{"id":"milk","quantity":5,"quality":0}]}
			events.append({"type":"sheep_unlocked"})
		"buy":
			if not _config.species.has(command.species) or s.animals.size() >= capacity() or s.next_uid >= 1000000000: return fail("species_or_capacity")
			if command.species == "sheep" and not _config.sell_sheep and not s.get("sheep",false): return fail("sheep_locked")
			var uid = "animal_%d" % s.next_uid
			s.animals[uid] = {"serial": s.next_uid, "species": command.species, "affection": 0, "touched": false, "grazed": false, "ready": false, "outdoors": false}
			s.next_uid += 1; cost["money"] = _config.species[command.species].price
			events.append({"type": "animal_bought", "uid": uid})
		"grazing":
			if not command.enabled is bool: return fail("invalid_toggle")
			s.grazing = command.enabled
			for a in s.animals.values():
				a.outdoors = s.grazing and not weather in UNSAFE and minute >= 540 and minute < 1080
				if a.outdoors and not mods.has("pasture_fed"): a.grazed = true
		"animal":
			if not command.uid is String or not s.animals.has(command.uid) or not command.held is String: return fail("unknown_animal_or_tool")
			var a = s.animals[command.uid]; var d = _config.species[a.species]
			if command.held == d.tool and a.ready:
				var product: String = d.product
				if d.large != "" and a.affection >= int(mods.get("large_at", 600)) and draw(s) < 0.5: product = d.large
				var count = 2 if float(mods.get("extra_chance", 0.0)) > 0.0 and draw(s) < float(mods.extra_chance) else 1
				item(reward, product, count, false, product_quality(s, int(a.affection))); a.ready = false
				events.append({"type": "animal_product", "uid": command.uid, "item": product})
				if d.tool != "":
					require_tool(cost, reward, d.tool)
			if not a.touched and (d.tool == "" or command.held != d.tool):
				a.touched = true; a.affection = mini(1000, a.affection + (_config.animal_touch * love_multiplier(s) + int(mods.get("care_add", 0))) * int(mods.get("care_mult", 1)))
				events.append({"type": "animal_touched", "uid": command.uid})
		"adopt":
			if day < 2 or not s.pet.is_empty() or not command.kind in ["cat", "dog"]: return fail("cannot_adopt")
			s.pet = {"kind": command.kind, "name": "小花" if command.kind == "cat" else "阿黄", "affection": 0, "training": 0, "care": {"touch": false, "food": false, "water": false, "train": false}, "indoors": weather in UNSAFE}
		"follow":
			if s.pet.is_empty() or not command.on is bool: return fail("invalid_pet")
			if command.on and s.pet.affection < PET_UNLOCK.follow: return fail("pet_not_ready")
			if command.on: s.pet["follow"] = true
			else: s.pet.erase("follow")
		"rename":
			if s.pet.is_empty() or not valid_name(command.name): return fail("invalid_name_or_pet")
			s.pet.name = command.name
		"pet":
			if s.pet.is_empty() or not command.held is String: return fail("invalid_pet_or_tool")
			var care: String = {"pet_food": "food", "watering_can": "water"}.get(command.held, "train" if PET_TOYS.has(command.held) else "touch")
			# 五种玩具各练一项，每种每天一次；第一次训练才算当天的“训练”照料（加好感）。
			if care == "train" and command.held in s.pet.get("drilled", []): return fail("already_cared")
			if care == "train" and s.pet.care.train:
				s.pet["drilled"] = s.pet.get("drilled", []) + [command.held]
				cost["stamina"] = 5; _drill(s.pet, PET_TOYS[command.held], int(mods.get("train_add", 0)))
				require_tool(cost, reward, command.held)
				events.append({"type": "pet_cared", "care": "train"})
				return result(s, cost, reward, events)
			if s.pet.care[care]:
				if care != "touch": return fail("already_cared")
				events.append({"type": "pet_status"})
			else:
				s.pet.care[care] = true
				s.pet.affection = mini(1000, s.pet.affection + ({"touch": 15, "food": 20, "water": 10, "train": 5}[care] + int(mods.get("care_add", 0))) * int(mods.get("care_mult", 1)))
				if care == "food": item(cost, "pet_food", 1, true)
				if care == "water":
					item(cost, "water", 1, true); require_tool(cost, reward, "watering_can")
				if care == "train":
					cost["stamina"] = 5; _drill(s.pet, PET_TOYS[command.held], int(mods.get("train_add", 0)))
					s.pet["drilled"] = [command.held]
					require_tool(cost, reward, command.held)
				events.append({"type": "pet_cared", "care": care})
		"settle":
			if not command.hay_uids is Array or command.hay_uids.size() > capacity() or s.day >= 1000000000: return fail("invalid_hay")
			var seen = {}
			for uid in command.hay_uids:
				if not uid is String or not s.animals.has(uid) or seen.has(uid) or s.animals[uid].grazed or _config.auto_feed or s.get("feeder", false): return fail("invalid_hay_target")
				seen[uid] = true
			if not seen.is_empty(): item(cost, "hay", seen.size(), true)
			# 放牧数量 2 + 训练度 / 10（2～12 只）：开发定（用户 2026-11-09 授权）；解锁门槛沿用原值。
			if not s.pet.is_empty() and s.pet.affection >= PET_UNLOCK.herd:
				var left = 2 + pet_drill(s.pet, "herd") / 10
				for uid in s.animals:
					var herded = s.animals[uid]
					if left <= 0 or herded.touched: continue
					herded.touched = true; herded.affection = mini(1000, herded.affection + _config.animal_touch * love_multiplier(s)); left -= 1
					events.append({"type": "pet_herded", "uid": uid})
			for uid in s.animals:
				var a = s.animals[uid]
				var fed: bool = a.grazed or _config.auto_feed or s.get("feeder", false) or seen.has(uid)
				var every := int(_config.species[a.species].every)
				# 每天出的（鸡、牛）照旧：吃饱了第二天就有，没吃饱就没有。几天出一次的（羊）：吃饱一天记一天，满了才出；
				# 上一份还没收就先不记（不攒），没吃饱的日子不算也不清零。
				if every <= 1: a.ready = fed
				elif fed and not a.ready:
					var count := int(a.get("since", 0)) + 1
					if count >= every:
						a.ready = true; a.erase("since")
					else: a["since"] = count
				var delta: int = (10 if a.grazed else (5 if fed else 0)) * love_multiplier(s)
				if not a.touched: delta -= 5
				a.affection = clampi(a.affection + delta, 0, 1000)
				a.touched = false; a.grazed = false; a.outdoors = false
			if not s.pet.is_empty():
				# 档案原写“一天什么都没照顾，好感 -10”；用户 2026-11-05 改成宠物好感不会掉。
				for k in s.pet.care: s.pet.care[k] = false
				s.pet.erase("drilled")
				if s.pet.affection >= 300 and _config.pet_pickup_chance != null and draw(s) < _config.pet_pickup_chance:
					var pickup = "wild_berry" if draw(s) < 0.5 else "branch"
					item(reward, pickup, 1, false); events.append({"type": "pet_pickup", "item": pickup})
			s.day += 1; s.minute = 0
			events.append({"type": "livestock_day_settled", "day": day})
	return result(s, cost, reward, events)
static func _drill(pet: Dictionary, skill: String, extra: int) -> void:
	if skill == "pickup":
		pet.training = mini(100, int(pet.training) + 10 + extra)
		return
	var drills: Dictionary = pet.get("drills", {})
	drills[skill] = mini(100, int(drills.get(skill, 0)) + 10 + extra)
	pet["drills"] = drills
func pet_abilities() -> Array:
	if _state.get("pet", {}).is_empty(): return []
	return [{"id": "fetch", "unlocked": _state.pet.affection >= 300}, {"id": null, "affection": 600}, {"id": null, "affection": 900}, {"id": null, "training": 30}, {"id": null, "training": 70}]
