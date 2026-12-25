extends RefCounted
## Pure orchard/forage plans. Only the trusted host may publish candidates via ledger.
const VERSION = 1
const MAX_DAY = 1000000
const LIMIT = 1000000000
const SEASONS = ["spring", "summer", "autumn", "winter"]
var _config: Dictionary = {}
var _state: Dictionary = {}

static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
static func _int(v: Variant, lo: int = 0, hi: int = LIMIT) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= lo and v <= hi and float(v) == floor(float(v))
static func _id(v: Variant) -> bool:
	if not v is String or v.is_empty() or v.length() > 100: return false
	for c in v:
		if not c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.:-": return false
	return true
static func _keys(v: Variant, keys: Array) -> bool:
	if not v is Dictionary: return false
	for k in v:
		if not k is String or not k in keys: return false
	return true
static func _seasons(v: Variant) -> bool:
	if not v is Array or v.is_empty() or v.size() > 4: return false
	var seen = []
	for s in v:
		if not s is String or not s in SEASONS or s in seen: return false
		seen.append(s)
	return true
static func _quality(v: Variant) -> bool:
	if not v is Array or v.size() != 4: return false
	var total = 0.0
	for p in v:
		if not (p is int or p is float) or not is_finite(float(p)) or p < 0 or p > 1: return false
		total += float(p)
	return absf(total - 1.0) < 0.000001

func configure(trees: Variant, forage: Variant, seed_value: Variant = 1, season: Variant = "spring") -> Dictionary:
	if not _state.is_empty(): return _fail("already_configured")
	if not trees is Dictionary or not forage is Dictionary or trees.size() > 1000 or forage.size() > 1000 or not _int(seed_value) or not season is String or not season in SEASONS: return _fail("invalid_configuration")
	var defs = {}
	for id in trees:
		var d = trees[id]
		if not _id(id) or not _keys(d, ["sapling", "fruit", "seasons", "growth_days", "daily_fruit", "max_fruit", "wood", "wood_min", "wood_max", "durability", "axe_level", "quality"]): return _fail("invalid_tree")
		for key in ["sapling", "fruit", "wood"]:
			if not _id(d.get(key)): return _fail("invalid_tree_item")
		if not _seasons(d.get("seasons")) or not _quality(d.get("quality", [1,0,0,0])): return _fail("invalid_tree_distribution")
		var n = {"sapling": d.sapling, "fruit": d.fruit, "wood": d.wood, "seasons": d.seasons.duplicate(), "quality": d.get("quality", [1,0,0,0]).duplicate()}
		var defaults = {"growth_days":28,"daily_fruit":1,"max_fruit":3,"wood_min":8,"wood_max":12,"durability":10,"axe_level":0}
		for key in defaults:
			var v = d.get(key, defaults[key])
			if not _int(v, 0 if key == "axe_level" else 1, 10000): return _fail("invalid_tree_number")
			n[key] = int(v)
		if n.wood_min > n.wood_max or n.daily_fruit > n.max_fruit: return _fail("invalid_tree_range")
		defs[id] = n
	var points = {}
	for id in forage:
		var d = forage[id]
		if not _id(id) or not _keys(d, ["item", "seasons", "quantity", "quality"]): return _fail("invalid_forage")
		if not _id(d.get("item")) or not _seasons(d.get("seasons")) or not _int(d.get("quantity",1),1,10000) or not _quality(d.get("quality",[1,0,0,0])): return _fail("invalid_forage_definition")
		points[id] = {"item":d.item,"seasons":d.seasons.duplicate(),"quantity":int(d.get("quantity",1)),"quality":d.get("quality",[1,0,0,0]).duplicate()}
	_config = {"trees":defs,"forage":points}
	_state = {"version":VERSION,"config_hash":JSON.stringify(_config,"",true,true).sha256_text(),"day":1,"season":season,"seed":int(seed_value),"serial":0,"trees":{},"claimed":{}}
	return {"ok":true}

func snapshot() -> Dictionary:
	return _state.duplicate(true)
func _plan(candidate: Dictionary, cost: Dictionary = {}, reward: Dictionary = {}) -> Dictionary:
	return {"ok":true,"cost":cost,"reward":reward,"candidate":candidate}
func _roll(key: String) -> float:
	# Stateless keyed roll: retry/save/load cannot reroll; replace this policy at build time.
	return float((str(_state.seed) + ":" + key).sha256_text().substr(0,8).hex_to_int()) / 4294967296.0
func _pick_quality(weights: Array, key: String) -> int:
	var roll = _roll(key)
	var total = 0.0
	for q in range(4):
		total += float(weights[q])
		if roll < total: return q
	return 3

## placement is a trusted host result, never client-supplied map/spacing claims.
func plan_plant(species: Variant, placement: Variant) -> Dictionary:
	if _state.is_empty() or not species is String or not _config.trees.has(species): return _fail("unknown_species")
	if not _keys(placement,["plot","farm_empty_ground","spacing_clear"]) or not _id(placement.get("plot")) or not placement.get("farm_empty_ground") is bool or not placement.get("spacing_clear") is bool: return _fail("placement_denied")
	if not placement.farm_empty_ground or not placement.spacing_clear: return _fail("placement_denied")
	if _state.serial >= LIMIT or _state.trees.size() >= 10000: return _fail("tree_capacity")
	for t in _state.trees.values():
		if t.plot == placement.plot: return _fail("occupied_plot")
	var c = snapshot()
	c.serial += 1
	var uid = "tree:" + str(c.serial)
	c.trees[uid] = {"species":species,"plot":placement.plot,"planted_day":c.day,"growth":0,"fruit":0,"hp":_config.trees[species].durability}
	return _plan(c,{"items":[{"id":_config.trees[species].sapling,"quantity":1,"quality_policy":"lowest_first"}]})

## blocked：今夜长不了的树（还没长成、周围一圈有东西挡着，2026-11-15 照星露谷），由宿主按地图算好传进来，不由客户端给。
func plan_day(expected_day: Variant, next_season: Variant, blocked: Variant = []) -> Dictionary:
	if _state.is_empty() or not _int(expected_day,1,MAX_DAY) or expected_day != _state.day or _state.day >= MAX_DAY or not next_season is String or not next_season in SEASONS or not blocked is Array: return _fail("invalid_day")
	var c = snapshot()
	c.day += 1
	c.season = next_season
	c.claimed = {}
	for uid in c.trees:
		var t = c.trees[uid]
		var d = _config.trees[t.species]
		if t.growth < d.growth_days and uid in blocked: continue
		t.growth = mini(t.growth + 1, d.growth_days)
		if t.growth == d.growth_days and next_season in d.seasons: t.fruit = mini(t.fruit + d.daily_fruit,d.max_fruit)
	return _plan(c)

func plan_shake(uid: Variant) -> Dictionary:
	if _state.is_empty() or not uid is String or not _state.trees.has(uid): return _fail("unknown_tree")
	var t = _state.trees[uid]
	if t.fruit == 0: return _fail("no_fruit")
	var d = _config.trees[t.species]
	var c = snapshot()
	c.trees[uid].fruit = 0
	var items = []
	# Quality keyed by tree/day/index, fixed for this harvest until committed.
	for i in range(t.fruit):
		items.append({"id":d.fruit,"quantity":1,"quality":_pick_quality(d.quality,uid+":"+str(_state.day)+":"+str(i))})
	return _plan(c,{}, {"items":items})

## Tool facts (including damage) must come from trusted equipment definitions.
## rules 也由宿主从总表给（2026-11-15 照星露谷，config/world_objects.json 的 fruit_tree）：
## dig_until 长到第几天以前算刚种下的树苗、dig_tools 这时候哪些工具一下就挖起来（还回树苗、不掉木头），
## sapling_back 砍倒时另外还回几棵树苗，stamina 每下扣的体力。不给就照原来：只认斧头、不还树苗、每下 2 点体力。
func plan_chop(uid: Variant, tool: Variant, rules: Variant = {}) -> Dictionary:
	if _state.is_empty() or not uid is String or not _state.trees.has(uid): return _fail("unknown_tree")
	if not _keys(tool,["kind","level","damage"]) or not tool.get("kind") is String or not _int(tool.get("level"),0,10000) or not _int(tool.get("damage"),1,10000): return _fail("invalid_tool")
	if not rules is Dictionary or not _int(rules.get("dig_until",0),0,10000) or not _int(rules.get("sapling_back",0),0,100) or not _int(rules.get("stamina",2),0,100) or not rules.get("dig_tools",[]) is Array: return _fail("invalid_tool")
	var t = _state.trees[uid]
	var d = _config.trees[t.species]
	var c = snapshot()
	var stamina = int(rules.get("stamina",2))
	if t.growth < int(rules.get("dig_until",0)) and tool.kind in rules.get("dig_tools",[]):
		c.trees.erase(uid)
		return _plan(c,{"stamina":stamina},{"items":[{"id":d.sapling,"quantity":1,"quality":0}]})
	if tool.kind != "axe": return _fail("invalid_tool")
	if tool.level < d.axe_level: return _fail("tool_level")
	var reward = {}
	c.trees[uid].hp = maxi(0,t.hp - int(tool.damage))
	if c.trees[uid].hp == 0:
		c.trees.erase(uid)
		var quantity = d.wood_min + int(floor(_roll(uid+":wood") * (d.wood_max-d.wood_min+1)))
		var items = [{"id":d.wood,"quantity":quantity,"quality":0}]
		if int(rules.get("sapling_back",0)) > 0: items.append({"id":d.sapling,"quantity":int(rules.sapling_back),"quality":0})
		reward = {"items":items}
	return _plan(c,{"stamina":stamina},reward)

func plan_gather(point: Variant) -> Dictionary:
	if _state.is_empty() or not point is String or not _config.forage.has(point): return _fail("unknown_point")
	var d = _config.forage[point]
	if not _state.season in d.seasons: return _fail("out_of_season")
	if _state.claimed.has(point): return _fail("already_claimed")
	var c = snapshot()
	c.claimed[point] = c.day
	return _plan(c,{}, {"items":[{"id":d.item,"quantity":d.quantity,"quality":_pick_quality(d.quality,point+":"+str(c.day))}]})

## Atomic load. Reject unknown nested fields rather than preserving non-JSON data.
func load_snapshot(v: Variant) -> Dictionary:
	if _state.is_empty() or not _keys(v,["version","config_hash","day","season","seed","serial","trees","claimed"]) or v.size() != 8: return _fail("invalid_snapshot")
	if not _int(v.version,VERSION,VERSION) or not v.config_hash is String or v.config_hash != _state.config_hash or not _int(v.day,1,MAX_DAY) or not v.season is String or not v.season in SEASONS or not _int(v.seed) or not _int(v.serial): return _fail("invalid_header")
	if not v.trees is Dictionary or v.trees.size() > 10000 or not v.claimed is Dictionary or v.claimed.size() > _config.forage.size(): return _fail("invalid_records")
	var c = {"version":VERSION,"config_hash":_state.config_hash,"day":int(v.day),"season":v.season,"seed":int(v.seed),"serial":int(v.serial),"trees":{},"claimed":{}}
	var plots = {}
	for uid in v.trees:
		var t = v.trees[uid]
		if not uid is String or not uid.begins_with("tree:") or not uid.substr(5).is_valid_int(): return _fail("invalid_uid")
		var number = uid.substr(5).to_int()
		if number < 1 or number > c.serial or uid != "tree:"+str(number): return _fail("invalid_uid")
		if not _keys(t,["species","plot","planted_day","growth","fruit","hp"]) or t.size() != 6 or not t.get("species") is String or not _config.trees.has(t.species) or not _id(t.get("plot")) or plots.has(t.plot): return _fail("invalid_tree_record")
		var d = _config.trees[t.species]
		if not _int(t.planted_day,1,c.day) or not _int(t.growth,0,d.growth_days) or t.growth > c.day-t.planted_day or not _int(t.fruit,0,d.max_fruit) or (t.fruit > 0 and t.growth < d.growth_days) or not _int(t.hp,1,d.durability): return _fail("invalid_tree_state")
		plots[t.plot] = true
		c.trees[uid] = {"species":t.species,"plot":t.plot,"planted_day":int(t.planted_day),"growth":int(t.growth),"fruit":int(t.fruit),"hp":int(t.hp)}
	for id in v.claimed:
		if not id is String or not _config.forage.has(id) or not _int(v.claimed[id],c.day,c.day) or not c.season in _config.forage[id].seasons: return _fail("invalid_claim")
		c.claimed[id] = c.day
	_state = c
	return {"ok":true}
