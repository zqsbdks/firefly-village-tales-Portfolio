extends RefCounted
## Pure HOST-INTERNAL cast preparation. No live map, resources, save, receipt or award authority.
const Ecology = preload("fishing_ecology_catalog.gd")
const Session = preload("res://core/fishing_session.gd")
## 2026-11-09 改读新物品总表：所有鱼都能钓（按水域、季节、时段、天气对上的里面按星级加权随机，见 fishing_ecology_catalog.gd）。
static var IDS := _all_ids()
static var MAP_IDS := IDS
const ItemNames = preload("item_names.gd")
const CONTEXT_KEYS = ["runtime_map_id", "site_id", "day", "season", "minute", "weather", "player_position"]
## 通用操作数值开发定（用户 2026-11-09 授权）；旧抛竿缺 tuning_version 时按第 1 版复算。
## 协议中的 provisional 标识保留旧字节，不代表本次已定稿参数仍待定；鱼池和提竿基础窗口不属本轮调整。
const TUNING_VERSION = 2

static func _exact(value: Variant, fields: Array) -> bool:
	if not value is Dictionary or value.size() != fields.size(): return false
	for key in fields:
		if not value.has(key): return false
	return true

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _label(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 128: return false
	for character in value:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_:-.": return false
	return true

static func _fail(code: String) -> Dictionary:
	return {"ok": false, "errors": [code]}

static func _all_ids() -> Array:
	var loaded=Ecology.load_default()
	return loaded.configuration.ordered_ids.duplicate() if loaded.ok else []
## 钓鱼地点：正式世界（version 3）按水域分七种（地图上哪片水是哪种见 clear_world.gd 的 FISHING_POOLS），会话核对人面前真有这种水；
## 旧的功能测试农场（version 2）照旧四处，各对一种水。Reach is provisional.
static func sites(version: int=2) -> Dictionary:
	if version==3:
		var out={}
		for water in Ecology.LOCATIONS: out[water]={"runtime_map_id":"functional_farm","source_location":water,"position":[0,0],"reach":104.0}
		return out
	return {"farm_pond": {"runtime_map_id": "functional_farm", "source_location": "pond", "position": [1080, 550], "reach": 104.0},
		"coast_pond": {"runtime_map_id": "functional_farm", "source_location": "sea", "position": [1360, 460], "reach": 104.0},
		"shrine_spring": {"runtime_map_id": "functional_farm", "source_location": "stream", "position": [980, 830], "reach": 104.0},
		"lake_shore": {"runtime_map_id": "functional_farm", "source_location": "lake", "position": [1150, 900], "reach": 104.0}}

static func _policies() -> Dictionary:
	return {"authority": "host_internal_only_not_client_arguments", "selection": "explicit_positive_integer_weights_local_seeded_rng_source_order",
		"quality_id": "legacy_perfect_only_v1", "quality": "perfect_1_otherwise_0_provisional_size_rules_not_implemented",
		"measured_size_cm": null, "size_distribution": null, "xp_rank": null, "rarity": null,
		"treasure": "disabled_no_reward_settlement", "time": "adapter_start_inclusive_end_exclusive_not_source_endpoint_fact",
		"rain": "adapter_rain_only_conservative_mapping_not_source_explicit_storm_exclusion"}

static func configuration(version: int=2, tuning_version: int=TUNING_VERSION) -> Dictionary:
	var enabled=MAP_IDS if version==3 else IDS
	# 通用等待、张力、移速等保留值开发定（用户 2026-11-09 授权）；旧周期参数仅供历史兼容。
	# 2026-11-15 规则表统一：这些数在 config/fishing_feel.json 的 baseline。
	var baseline: Dictionary = FEEL.baseline.duplicate(true)
	baseline.tease_count = int(baseline.tease_count)
	if tuning_version < 2: baseline.treasure_seconds = float(FEEL.treasure_seconds_tuning1)
	var weights = {}
	var source = ecology()
	for id in enabled: weights[id] = int(source.get("species",{}).get(id,{}).get("encounter_weight",1))
	var profiles = {}
	for style in Session.STYLES:
		var engine = baseline.duplicate(true)
		engine.style = style
		profiles[style] = {"id": "farm_" + style + "_baseline_v1", "status": "provisional_test_tuning",
			"notes": "Implementation provisional: inherited v11 numbers, source style only; no final difficulty, bait, tool or size balance.", "engine_config": engine}
	return {"id": "map_fishing_preparation_v2" if version==3 else "farm_fishing_preparation_v1", "status": "implementation_provisional", "enabled_species": enabled.duplicate(),
		"sites": sites(version), "selection_policy_id": "fish_star_weights_v1", "weights": weights, "profiles": profiles, "policies": _policies()}

static func validate_configuration(config: Variant, ecology: Variant,version: int=2) -> Array:
	var enabled=MAP_IDS if version==3 else IDS
	if not ecology is Dictionary: return ["invalid_ecology"]
	var errors = Ecology.validate_configuration(ecology)
	if not errors.is_empty(): return errors
	if not _exact(config, ["id", "status", "enabled_species", "sites", "selection_policy_id", "weights", "profiles", "policies"]): return ["invalid_configuration_shape"]
	if not _label(config.id) or not config.status is String or config.status != "implementation_provisional" or not _label(config.selection_policy_id): return ["invalid_configuration_identity"]
	if not config.enabled_species is Array or not config.sites is Dictionary or not config.policies is Dictionary: return ["invalid_scope_or_policy_type"]
	if config.enabled_species != enabled or config.sites != sites(version) or config.policies != _policies(): return ["altered_scope_or_policy"]
	if not _exact(config.weights, enabled): return ["invalid_weights"]
	for id in enabled:
		if not config.weights[id] is int or config.weights[id] < 1 or config.weights[id] > 1000000: return ["invalid_weight:" + id]
	if not _exact(config.profiles, Session.STYLES): return ["invalid_profiles"]
	for style in Session.STYLES:
		var profile: Variant = config.profiles[style]
		if not _exact(profile, ["id", "status", "notes", "engine_config"]) or not _label(profile.id): return ["invalid_profile:" + style]
		if not profile.status is String or profile.status != "provisional_test_tuning" or not profile.notes is String or profile.notes.strip_edges().is_empty(): return ["invalid_profile_metadata:" + style]
		if not profile.engine_config is Dictionary or not profile.engine_config.get("style") is String or profile.engine_config.style != style: return ["invalid_profile_style:" + style]
		var representative = ""
		for id in ecology.ordered_ids:
			if representative == "" and ecology.species[id].engine_style == style: representative = id
		if representative == "": continue
		var prepared = Ecology.prepare_session_config(ecology, representative, profile)
		if not prepared.ok: return prepared.errors
		if prepared.config.treasure_chance != 0.0: return ["treasure_not_supported"]
	return []

## excluded：这一竿不上钩的鱼（钓到过的五星鱼，见 prepare_context 的 legends）。
## favor：这一竿某种性格的鱼更爱咬（拟饵小鱼），{"style": 性格, "factor": 权重乘几}；空就照原权重。
static func prepare_cast(config: Variant, ecology: Variant, context: Variant, random_seed: Variant, session_id: Variant,version: int=2,excluded: Array=[],favor: Dictionary={}) -> Dictionary:
	var errors = validate_configuration(config, ecology,version)
	if not errors.is_empty(): return {"ok": false, "errors": errors}
	if not _exact(context, CONTEXT_KEYS+["verified_gates","area"] if version==3 else CONTEXT_KEYS): return _fail("invalid_context_shape")
	if version==3 and (not _exact(context.verified_gates,["bridge_repaired"]) or not context.verified_gates.bridge_repaired is bool): return _fail("invalid_host_gates")
	if not random_seed is int or not _label(session_id): return _fail("invalid_cast_identity")
	if not context.runtime_map_id is String or not context.site_id is String or context.runtime_map_id != "functional_farm" or not config.sites.has(context.site_id): return _fail("unavailable_map_or_site")
	if not context.day is int or context.day < 1 or context.day > 1000000000: return _fail("invalid_day")
	if not context.minute is int or context.minute < 0 or context.minute > 1559: return _fail("invalid_minute")
	if not context.season is String or not context.weather is String: return _fail("invalid_ecology_context")
	var position: Variant = context.player_position
	if not position is Array or position.size() != 2 or not _number(position[0]) or not _number(position[1]): return _fail("invalid_position")
	var site: Dictionary = config.sites[context.site_id]
	# Bound coordinates before vector conversion to avoid overflow/precision surprises.
	if absf(float(position[0])) > 1000000 or absf(float(position[1])) > 1000000: return _fail("invalid_position")
	if Vector2(position[0], position[1]).distance_to(Vector2(site.position[0], site.position[1])) > site.reach: return _fail("site_out_of_reach")
	var pool = Ecology.candidate_pool(ecology, {"location": site.source_location, "season": context.season,
		"weather": context.weather, "minute": context.minute, "day": context.day, "area": str(context.get("area", "")), "available_locations": [site.source_location],
		"enabled_species": config.enabled_species.duplicate(), "verified_gates": context.verified_gates if version==3 else {}})
	if not pool.ok: return pool
	var candidates: Array = pool.candidate_ids.filter(func(id): return not id in excluded)
	if candidates.is_empty(): return _fail("no_eligible_fish")
	var weight_of := func(id) -> int:
		var w := int(config.weights[id])
		if str(favor.get("style", "")) != "" and str(ecology.species[id].engine_style) == str(favor.style): w *= int(favor.get("factor", 1))
		# 竿饰按星级加权（2026-11-12）：没有这一项时照旧。
		if int(favor.get("star_min", 0)) > 0: w *= int(favor.star_num) if int(ecology.species[id].difficulty_stars) >= int(favor.star_min) else int(favor.star_den)
		if favor.has("caught") and favor.caught is Array: w *= int(favor.uncaught_den) if str(id) in favor.caught else int(favor.uncaught_num)
		return w
	var total: int = 0
	for id in candidates: total += int(weight_of.call(id))
	var rng = RandomNumberGenerator.new()
	rng.seed = random_seed
	var draw: int = rng.randi_range(0, total - 1)
	var selected: String = ""
	for id in candidates:
		draw -= int(weight_of.call(id))
		if draw < 0:
			selected = id
			break
	var species: Dictionary = ecology.species[selected]
	var prepared = Ecology.prepare_session_config(ecology, selected, config.profiles[species.engine_style])
	if not prepared.ok: return prepared
	var encounter = {"session_id": session_id, "species_id": selected, "content_id": species.content_id,
		"reference_id": species.reference_id, "name": species.original_name, "source_sale_price": species.source_sale_price,
		"site_id": context.site_id, "runtime_map_id": context.runtime_map_id, "source_location": site.source_location,
		"day": context.day, "season": context.season, "minute": context.minute, "weather": context.weather,
		"configuration_id": config.id, "source_fingerprint": Ecology.ROWS_SHA256,
		"selection_policy_id": config.selection_policy_id, "tuning_id": prepared.tuning.id,
		"quality_policy_id": config.policies.quality_id, "measured_size_cm": null, "size_distribution": null, "xp_rank": null}
	return {"ok": true, "errors": [], "encounter": encounter, "engine_config": prepared.config.duplicate(true),
		"candidate_ids": pool.candidate_ids.duplicate(), "resources_checked": false, "runtime_changes_applied": false}

# Runtime adoption layer: frozen cast identity, no resource/catch authority.
const Ledger = preload("../core/inventory_ledger.gd")
const FixedV13 = preload("save_validators/v13_fishing.gd")
const BAIT_POLICY_ID = "cast_wait_only_v1"
## 鱼饵等待倍率开发定（用户 2026-11-09 授权）；政策标识保留以核验历史记录。
const BAIT_WAIT_MULTIPLIER = 0.6
static func bait_policy() -> Dictionary:
	return {"id":BAIT_POLICY_ID,"wait_multiplier":BAIT_WAIT_MULTIPLIER,"status":"provisional_tuning","source":"游戏档案.md:626 faster bite only","consumption":"one_on_successful_baited_cast_no_refund","affects":"WAIT_only_not_tease_hook_fight_selection_quality_size_treasure"}
const CONTEXT_FIELDS = ["version","origin","start_seq","session_id","cast_context","encounter","engine_config_hash","bait"]
static var _source = {}
static func ecology() -> Dictionary:
	if _source.is_empty():
		var loaded=Ecology.load_default()
		if not loaded.ok:return {}
		_source=loaded.configuration.duplicate(true)
	return _source.duplicate(true)
static func seed_for(identity:String,seq:int)->int:
	return (identity+"|farm_fishing_v1|"+str(seq)).sha256_text().substr(0,15).hex_to_int()
static func session_id_for(identity:String,seq:int)->String:
	return "fish:"+identity.sha256_text().substr(0,16)+":"+str(seq)
static func reel_speed_for(difficulty:int)->float:
	return [0.12,0.07,0.05,0.037,0.035][difficulty-1]
static func precision_profile(difficulty:int,style:String,tuning_version:int=TUNING_VERSION)->Dictionary:
	# 难度星、性格和物品品质各自独立；生活经验按已确认难度星计算。
	# 通用精准时序与操作数值开发定（用户 2026-11-09 授权）；不是重定鱼种难度。
	var all=["quick_turn","surge","dive","zigzag","feint"]
	var skills=all.slice(0,difficulty)
	if style=="rush" and skills.has("surge"):
		skills.erase("surge");skills.push_front("surge")
	elif style=="cunning" and skills.has("feint"):
		skills.erase("feint");skills.push_front("feint")
	return {"version":1,"difficulty":difficulty,"skills":skills,"rest_seconds":[3.0,2.5,2.0,1.7,1.4][difficulty-1],"turn_seconds":0.3,"warning_seconds":0.3,"action_seconds":0.35,"fatigue_seconds":[1.0,0.8,0.6,0.55,0.5][difficulty-1],"feint_seconds":0.7,"burst_reel":[0.10,0.09,0.08,0.075,0.07][difficulty-1],"success_tension":0.03,"miss_tension":0.10 if tuning_version >= 2 else 0.14,"fatigue_swim_scale":0.35,"dive_speed":0.09,"skill_swim_scale":1.5 if difficulty<=2 else 2.0}
const ROD_TENSION_PER_LEVEL=0.06
const ROD_MAX_LEVEL=6
const SKILL_HOOK_PER_LEVEL=0.03
# 尺寸在抛竿时固定：原件范围内均匀抽整数厘米，大鱼天赋抽两次取大。
# 两项抽样规则开发定（用户 2026-11-09 授权）；原件已定的上 30% 大鱼界线不变。
static func size_for(identity:String,seq:int,size_range:Array,big_fish:bool=false,second_chance:float=0.0)->int:
	var lo=int(size_range[0]);var hi=int(size_range[1]);var best=lo
	# 钓竿每级 10% 机会二抽取大，开发定（用户 2026-11-09 授权）。
	if not big_fish and second_chance>0.0 and float(("%s|fish_size_rod|%d"%[identity,seq]).sha256_text().substr(0,8).hex_to_int())/4294967296.0<second_chance: big_fish=true
	for i in (2 if big_fish else 1):
		var roll=float(("%s|fish_size|%d|%d"%[identity,seq,i]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
		best=maxi(best,lo+mini(hi-lo,int(floor(roll*(hi-lo+1)))))
	return best
## Quality of a caught fish: legacy casts (no size) keep perfect = silver. Sized casts: big or perfect
## is silver, big and perfect is purple (档案 §11 wording).
## 2026-11-15 规则表统一：下面这些手感数值（宝箱几率、咬钩、bite 3、bite 4 的拉扯、竿等级加成）都在 config/fishing_feel.json，这里按表取。
const RuleTables=preload("rule_tables.gd")
static var FEEL: Dictionary = RuleTables.fishing_feel()
## 渔具表 config/fishing_gear.json（2026-11-15 规则表统一第二轮）：竿、饵、浮漂钓具、竿饰、饵和钓具在 bite 2 起的效果、杂物、鱼池版本。
static var GEAR: Dictionary = RuleTables.fishing_gear()
static var TREASURE_CHANCE: float = float(FEEL.treasure_chance_bite1)
## 咬钩随机（用户 2026-11-12 定，数值开发定·暂定，见 docs/gameplay/钓鱼手感与画面重做.md 第三节）：抛竿记录的 bite 为 2 起用，
## 1 是原来的固定等待（1 秒、试探 2 次各 0.6 秒），旧记录照旧核对。等待、试探次数和每次间隔都从这一竿的种子定，读档不变。
## 3 起（2026-11-12 用户看全屏样张定，数值暂定）：上钩时鱼从远处开始（start_depth 0.8），开头 1.5 秒不会逃，
## 宝箱进度拉错方向或张力过七成时以一半的速度退回（满了就不退）。
## 4 起（2026-11-14 钓鱼手感方案 3.2，用户确认照方案做；数值暂定，交数值会话复核，目标“和现在差不多难”）：张力改成“底子＋一下一下的拽”——
## 拉力按住 0.15 秒升满、松开 0.2 秒卸完；底子涨速 ×0.9，随鱼的力气在 ×0.85～1.15 之间起伏（周期 1.2～2 秒）；
## 鱼每 0.4～0.9 秒甩一下头，张力猛跳 0.02～0.05、半衰期 0.25 秒，松手时减半，停顿和累了不拽；冲刺 +0.12、急转 +0.06、装死后甩头 +0.10；
## 张力顶到 1.0 要连续 0.25 秒才断，顶着时鱼每秒往远处退 0.05；“完美”看 0.15 秒平滑后的最高张力（拽的尖峰不算）。
## 规则不变（反方向拉、松开放线、满了断线、游出画面脱钩），拽的节奏用这一竿的种子派生，读档核对照旧按引擎配置哈希。
static var BITE_VERSION: int = int(FEEL.bite_version)
static var BITE4_TUG: Dictionary = FEEL.tug["4"]
## 这一版抛竿记录的拉扯数值（bite 3 以前没有）。2026-11-15 第四轮复核过（钓鱼手感方案第十节），没改；以后改要升 bite 版本、在这里按版本分开。
static func tug_for(bite:int)->Dictionary:
	return BITE4_TUG.duplicate(true) if bite>=4 else {}
## bite 5 起（2026-11-15 钓鱼玩法深化第一版，config/fishing_feel.json 的 bite5）：每种鱼的招牌动作（物品表 fish.signature）和水草，
## 一星鱼收线快一截（别的星照旧）。bite 4 以前的记录照旧核对（不带 signature、收线照原来）。
static var BITE5: Dictionary = FEEL.bite5
static func signature_for(bite:int, kind:String)->Dictionary:
	if bite<5 or kind=="": return {}
	var out: Dictionary = BITE5.signature.duplicate(true)
	out.kind=kind
	return out
static func reel_for(stars:int, bite:int)->float:
	return float(BITE5.reel_speed[stars-1]) if bite>=5 else reel_speed_for(stars)
static var _sigs := {}
## 这种鱼的招牌动作（物品表 fish.signature；杂物、没写的是空）。
static func signature_of(species_id:String)->String:
	if _sigs.is_empty():
		var doc: Dictionary=Ecology.Catalog.doc()
		for key in doc.get("items",{}):
			var e: Dictionary=doc.items[key]
			if str(e.get("cls",""))=="fish" and e.get("fish") is Dictionary: _sigs[str(e.get("rid",""))]=str(e.fish.get("signature",""))
	return str(_sigs.get(species_id,""))
## bite 6 起（2026-11-15 钓鱼难度分层，config/fishing_feel.json 的 bite6，说明见 docs/gameplay/钓鱼玩法深化方案.md 第十节）：
## 每种鱼一个难度值（物品表 fish.difficulty，像星露谷的 15～110），越难拽得越狠越密、张力涨得越快、松线时跑得越快、招来得越勤、预兆越短、破绽越短；
## 玩家越练越强：钓鱼技能每级、竿每级、钓鱼料理各让张力涨得慢一点、破绽和累了的空当长一点、顶满张力扛得久一点（竿、料理、钓具原有的效果照旧）。
static var BITE6: Dictionary = FEEL.get("bite6", {})
static var _diffs := {}
## 这种鱼的难度值（物品表 fish.difficulty；没写的按星级取 bite6.difficulty_by_star）。
static func difficulty_of(species_id:String, stars:int)->float:
	if _diffs.is_empty():
		var doc: Dictionary=Ecology.Catalog.doc()
		for key in doc.get("items",{}):
			var e: Dictionary=doc.items[key]
			if str(e.get("cls",""))=="fish" and e.get("fish") is Dictionary and e.fish.has("difficulty"): _diffs[str(e.get("rid",""))]=float(e.fish.difficulty)
	return float(_diffs.get(species_id,float(BITE6.difficulty_by_star[clampi(stars,1,5)-1])))
## 难度 d 的倍数：表里写几个锚点 [[难度, 乘几], …]（难度从小到大），中间按直线，两头照最近一段往外推。
static func _by_difficulty(name:String, d:float, tbl:Dictionary=BITE6)->float:
	var pts: Array=tbl.fish[name]
	var i:=1
	while i<pts.size()-1 and d>float(pts[i][0]): i+=1
	var a: Array=pts[i-1];var b: Array=pts[i]
	return maxf(0.05,float(a[1])+(float(b[1])-float(a[1]))*(d-float(a[0]))/maxf(0.001,float(b[0])-float(a[0])))
## 玩家成长的倍数：1 + 技能每级×等级 + 竿每级×竿等级 + 料理×料理的张力减幅（表 bite6.growth，没写的项算 0）。
static func growth_scale(name:String, fishing_level:int, rod_level:int, food_tension:float, tbl:Dictionary=BITE6)->float:
	var g: Dictionary=tbl.growth
	return maxf(0.1,1.0+float(g.skill.get(name,0.0))*fishing_level+float(g.rod.get(name,0.0))*rod_level+float(g.food.get(name,0.0))*food_tension)
## vigor_roll：bite 8 起这一竿鱼的劲头（0～1，抛竿种子派生，见 vigor_roll_for），按表 bite8.vigor 加减难度值；bite 7 以前不用。
static func tune_bite6(cfg:Dictionary, bite:int, d:float, fishing_level:int, rod_level:int, food_tension:float, vigor_roll:float=0.5)->void:
	if bite<6 or BITE6.is_empty(): return
	var T:=table6(bite)
	var d_table:=d  # 物品表的难度值（预兆时长按它算，不受校准和劲头影响）
	d=effective_difficulty(cfg,bite,d,vigor_roll)
	cfg.tension_gain=float(cfg.tension_gain)*_by_difficulty("tension_gain",d,T)*growth_scale("tension_gain",fishing_level,rod_level,food_tension,T)
	cfg.escape_speed=float(cfg.escape_speed)*_by_difficulty("escape_speed",d,T)
	cfg.swim_speed=float(cfg.swim_speed)*_by_difficulty("swim_speed",d,T)
	# 破绽和累了的空当按物品表的难度值算（bite 8 起不受校准和劲头影响，不靠缩短反应时间变难）
	var window:=_by_difficulty("window",d_table,T)*growth_scale("window",fishing_level,rod_level,food_tension,T)
	if cfg.has("tug"):
		var jerk:=_by_difficulty("jerk_size",d,T)*growth_scale("jerk_size",fishing_level,rod_level,food_tension,T)
		var gap:=_by_difficulty("jerk_gap",d,T)
		cfg.tug.jerk_size=[minf(10.0,float(cfg.tug.jerk_size[0])*jerk),minf(10.0,float(cfg.tug.jerk_size[1])*jerk)]
		cfg.tug.jerk_gap=[maxf(0.05,float(cfg.tug.jerk_gap[0])*gap),maxf(0.05,float(cfg.tug.jerk_gap[1])*gap)]
		cfg.tug.overload_seconds=clampf(float(cfg.tug.overload_seconds)*growth_scale("overload",fishing_level,rod_level,food_tension,T),0.01,10.0)
		# 冲刺、急转、装死醒来、跃出那一下的猛拽（不松手就容易断线）
		var kick:=_by_difficulty("kick",d,T)*growth_scale("kick",fishing_level,rod_level,food_tension,T)
		for k in ["surge_kick","turn_kick","feint_kick"]: cfg.tug[k]=minf(10.0,float(cfg.tug[k])*kick)
		# 每次猛拽大小在 kick_spread 之间随机（这一竿种子派生），难度高低之间成败过渡得平滑
		if T.has("kick_spread"): cfg.tug.kick_spread=[float(T.kick_spread[0]),float(T.kick_spread[1])]
	if cfg.has("precision"):
		cfg.precision.rest_seconds=clampf(float(cfg.precision.rest_seconds)*_by_difficulty("rest_seconds",d,T),1.0,10.0)
		# bite 9 起空当可以短到 window_min（在 tune_bite8 里兜底），之前照旧最少 0.45 秒
		cfg.precision.fatigue_seconds=clampf(float(cfg.precision.fatigue_seconds)*window,0.25 if bite>=9 else 0.45,10.0)
	if cfg.has("signature"):
		cfg.signature.omen_seconds=clampf(float(cfg.signature.omen_seconds)*_by_difficulty("omen_seconds",d,T),0.15,10.0)
		cfg.signature.opening_seconds=clampf(float(cfg.signature.opening_seconds)*window,0.1,10.0)
		# 跃出、长跑、打转时还拉着，张力涨得更猛
		var sig_gain:=_by_difficulty("sig_gain",d,T)
		for k in ["leap_gain","run_gain","spin_gain"]: cfg.signature[k]=clampf(float(cfg.signature[k])*sig_gain,1.0,10.0)
	tune_bite7(cfg,bite,d,fishing_level,rod_level)
	tune_bite8(cfg,bite,d,d_table,T)
## bite 7 起（2026-11-15 用户看录像：“被水草缠住之后是有什么惩罚吗？我也没看出来”，config/fishing_feel.json 的 bite7，方案第十一节）：
## 缠在水草里时鱼趁机往回跑（signature.snag_drift，每秒退多少，按难度变），磨断线的时间（snag_limit）按难度缩短、按技能和竿等级拉长；
## 钓具要加耐磨就在钓具表写 signature.snag_limit（apply_player 照常乘）。
static var BITE7: Dictionary = FEEL.get("bite7", {})
static func tune_bite7(cfg:Dictionary, bite:int, d:float, fishing_level:int, rod_level:int)->void:
	if bite<7 or BITE7.is_empty() or not cfg.has("signature"): return
	cfg.signature.snag_drift=clampf(_by_points(BITE7.snag_drift,d),0.0,1.0)
	var g: Dictionary=BITE7.growth
	var grow:=maxf(0.1,1.0+float(g.skill.get("snag_limit",0.0))*fishing_level+float(g.rod.get("snag_limit",0.0))*rod_level)
	cfg.signature.snag_limit=clampf(float(cfg.signature.snag_limit)*_by_points(BITE7.snag_limit,d)*grow,0.5,10.0)
## bite 8 起（2026-11-15 用户试玩：“钓鱼没什么难度”，又嫌预兆反应时间太短；config/fishing_feel.json 的 bite8，方案第十二节）：
## 预兆来得及反应——所有预兆（招牌动作的预兆、冲刺下潜和装死醒来前的预兆、急转前的转身）从出现到动作至少 omen_min 秒，按难度取 omen_seconds（秒）；
## 难度改从“鱼更狡猾、招数连得更紧、拉扯更久”来：bite8.fish 里写了的换算项盖掉 bite6 的（收线速度 reel_speed 也按难度变），bite8.growth 按项盖 bite6 的成长表。
## 规则不变；bite 7 以前的记录照旧按原来的表核对。
static var BITE8: Dictionary = FEEL.get("bite8", {})
## 这一版用的难度换算表（bite 8 起 bite8 里写了的项盖掉 bite6 的）。
static func table6(bite:int)->Dictionary:
	if bite<8 or BITE8.is_empty(): return BITE6
	var B:=table8(bite)
	var out: Dictionary=BITE6.duplicate(true)
	for k in B.get("fish",{}): out.fish[k]=B.fish[k]
	for part in B.get("growth",{}):
		for k in B.growth[part]: out.growth[part][k]=B.growth[part][k]
	if B.has("kick_spread"): out.kick_spread=B.kick_spread
	return out
## bite 9 起（2026-11-15 主管定：手上功夫要值钱、开场别冤死；config/fishing_feel.json 的 bite9，方案第十三节）：
## bite9 里写了的项盖 bite8 的（fish、growth、signature 按项盖，其余整项盖）。新项：window_min（破绽、累了的空当最少几秒）、
## signature（盖招牌动作的数值，如 first_rest 头几秒只试探、opening_reel 破绽收多少、first_scale 第一招力度）。
static var BITE9: Dictionary = FEEL.get("bite9", {})
## bite 10（2026-11-16，方案 13.8）：只加 legend_first_scale——传说鱼（五星）第一招的力度，其余照 bite 9。
static var BITE10: Dictionary = FEEL.get("bite10", {})
static func table8(bite:int)->Dictionary:
	if bite<9 or BITE9.is_empty(): return BITE8
	var out: Dictionary=BITE8.duplicate(true)
	for k in BITE9:
		if k in ["fish","growth","signature"] and BITE9[k] is Dictionary:
			if not out.has(k): out[k]={}
			for kk in BITE9[k]:
				if k=="growth" and out.growth.has(kk): out.growth[kk].merge(BITE9.growth[kk],true)
				else: out[k][kk]=BITE9[k][kk]
		else: out[k]=BITE9[k]
	return out
## bite 8 起这一竿实际按多少难度算：物品表的难度值 + 招牌动作的校准（bite8.sig_offset，让同一难度值不管哪一招都差不多难）
## + 这一竿鱼的劲头（bite8.vigor 区间里按 vigor_roll 取，同一种鱼每竿有强有弱，成功率随难度平滑变）。杂物没有招牌动作，不加。
static func effective_difficulty(cfg:Dictionary, bite:int, d:float, vigor_roll:float)->float:
	if bite<8 or BITE8.is_empty() or not cfg.has("signature"): return d
	var B:=table8(bite)
	var v: Array=B.get("vigor",[0.0,0.0])
	return maxf(0.0,d+float(B.get("sig_offset",{}).get(str(cfg.signature.get("kind","")),0.0))+lerpf(float(v[0]),float(v[1]),clampf(vigor_roll,0.0,1.0)))
## 这一竿鱼的劲头（0～1，和尺寸一样从存档编号、第几竿派生，读档复算不变）。
static func vigor_roll_for(identity:String, seq:int)->float:
	return float(("%s|fish_vigor|%d"%[identity,seq]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
static func tune_bite8(cfg:Dictionary, bite:int, d:float, d_table:float, T:Dictionary)->void:
	if bite<8 or BITE8.is_empty(): return
	var B:=table8(bite)
	if T.fish.has("reel_speed"): cfg.reel_speed=float(cfg.reel_speed)*_by_difficulty("reel_speed",d_table,T)
	var omen:=maxf(float(B.omen_min),_by_points(B.omen_seconds,d_table))
	if cfg.has("precision"):
		cfg.precision.warning_seconds=omen
		cfg.precision.turn_seconds=omen
	if cfg.has("signature"): cfg.signature.omen_seconds=omen
	if bite<9 or BITE9.is_empty(): return
	# bite 9：招牌动作数值覆盖（头几秒只试探、第一招力度、破绽收多少）；破绽、累了的空当最少 window_min 秒
	if cfg.has("signature"):
		for k in B.get("signature",{}):
			if k=="first_rest" and int(cfg.precision.difficulty)<=1: continue  # 一星鱼照旧 first_rest_easy，一场约 4 秒
			cfg.signature[k]=float(B.signature[k])
		cfg.signature.opening_seconds=maxf(float(cfg.signature.opening_seconds),float(B.get("window_min",0.1)))
	if cfg.has("precision"):
		cfg.precision.fatigue_seconds=maxf(float(cfg.precision.fatigue_seconds),float(B.get("window_min",0.25)))
		# burst_scale：累了的空当两键收一截收多少（乘几），抓得住短空当的人一竿结束得快
		cfg.precision.burst_reel=minf(1.0,float(cfg.precision.burst_reel)*float(B.get("burst_scale",1.0)))
	# bite 10 起（2026-11-16 主管定：传说鱼开场别冤死）：五星鱼的第一招单独放轻（bite10.legend_first_scale），别的照 bite 9
	if bite>=10 and BITE10.has("legend_first_scale") and cfg.has("signature") and cfg.has("precision") and int(cfg.precision.difficulty)>=5:
		cfg.signature.first_scale=float(BITE10.legend_first_scale)
static func _by_points(pts:Array, d:float)->float:
	var i:=1
	while i<pts.size()-1 and d>float(pts[i][0]): i+=1
	var a: Array=pts[i-1];var b: Array=pts[i]
	return maxf(0.0,float(a[1])+(float(b[1])-float(a[1]))*(d-float(a[0]))/maxf(0.001,float(b[0])-float(a[0])))
## 玩家这一竿的加成（料理、竿等级、技能、稳手天赋、竿本身、浮漂钓具），抛竿准备和难度模拟器（tools/qa/fishing_sim）共用。
static func apply_player(cfg:Dictionary, bite:int, food_tension:float, rod_level:int, boosted:bool, fishing_level:int, steady_hand:bool, rod_spec:Dictionary, tackle_spec:Dictionary)->void:
	cfg.tension_gain*=1.0-food_tension
	# 原件已定：每级钓竿张力增长慢 6%。
	cfg.tension_gain*=1.0-ROD_TENSION_PER_LEVEL*rod_level
	# 每级钓竿另加收线速度和提竿窗口各 5%，开发定（用户 2026-11-09 授权）。
	if boosted:
		cfg.reel_speed*=1.0+ROD_BOOST_PER_LEVEL*rod_level
		cfg.hook_window*=1.0+ROD_BOOST_PER_LEVEL*rod_level
	# 档案 §22 fishing skill: hook window +3% per level; steady hand makes tension rise 15% slower.
	cfg.hook_window*=1.0+SKILL_HOOK_PER_LEVEL*fishing_level
	if steady_hand: cfg.tension_gain*=1.0-STEADY_HAND_TENSION
	# 玻璃钢竿张力再慢一成；浮漂钓具改一项操作数值（开发定·暂定）。
	if not rod_spec.is_empty(): cfg.tension_gain*=float(rod_spec.tension)
	if not tackle_spec.is_empty():
		var effects:=[[str(tackle_spec.field),float(tackle_spec.value)]]
		if bite>=2 and TACKLE_V2.has(str(tackle_spec.name)): effects=[[str(TACKLE_V2[tackle_spec.name][0]),float(TACKLE_V2[tackle_spec.name][1])]]
		# bite 6 起有的钓具另多一项（表 tackle_bite6_extra，如鹿角钩把招牌动作的破绽也拉长）
		if bite>=6 and TACKLE_BITE6_EXTRA.has(str(tackle_spec.name)):
			for extra in TACKLE_BITE6_EXTRA[tackle_spec.name]: effects.append([str(extra[0]),float(extra[1])])
		for effect in effects:
			var field:String=effect[0];var amount:float=effect[1]
			var add=field.ends_with("+");field=field.trim_suffix("+")
			var target:Dictionary=cfg
			if field.begins_with("precision."): target=cfg.precision;field=field.trim_prefix("precision.")
			elif field.begins_with("signature."):
				if not cfg.has("signature"): continue
				target=cfg.signature;field=field.trim_prefix("signature.")
			if field=="tease_count": target.tease_count=maxi(1,int(target.tease_count)+int(amount))
			elif add: target[field]=snappedf(float(target[field])+amount,0.0001)
			else: target[field]*=amount
static var BITE3_START_DEPTH: float = float(FEEL.bite3.start_depth)
static var BITE3_ESCAPE_GRACE: float = float(FEEL.bite3.escape_grace)
static var BITE3_TREASURE_DECAY: float = float(FEEL.bite3.treasure_decay)
static var BITE_WAIT: Array = [float(FEEL.bite_wait[0]), float(FEEL.bite_wait[1])]
static var BITE_TEASES: Array = [int(FEEL.bite_teases[0]), int(FEEL.bite_teases[1])]
static var BITE_GAP: Array = [float(FEEL.bite_gap[0]), float(FEEL.bite_gap[1])]
static var BITE_GAPS: int = int(FEEL.bite_gaps)  # 最多试探几次：普通 3 次，狡猾型多 2 次
## 挂饵后等待乘几：真饵 ×0.5，红虫 ×0.4，假饵 ×0.7（数值会话定的“假饵比真饵慢”保留）。
## 沙蚕在海里 ×0.35、别处 ×0.6；萤石粉团 18 点以后 ×0.35、白天 ×0.6（2026-11-12 新饵）。
static var BITE_BAIT_WAIT: Dictionary = RuleTables.whole(GEAR.bite_bait_wait)
static var BITE_NIGHT_MINUTE: int = int(FEEL.night_minute)
## bite 2 起的饵另外效果：秘方饵提竿时间长三成（原件“老周的秘方鱼饵”）；面团饵耐力型的鱼上钩机会 ×2。
static var BITE_BAIT_HOOK: Dictionary = RuleTables.whole(GEAR.bite_bait_hook)
static var BITE_BAIT_STYLE: Dictionary = RuleTables.whole(GEAR.bite_bait_style)
static var BITE_BAIT_DEFAULT: float = float(FEEL.bait_default_wait)
## 宝箱基础出现率：用户 2026-11-12 定从 15% 降到 10%（改了原件 §13），寻宝天赋照旧翻倍。随 bite 2 一起生效。
static var TREASURE_CHANCE_V2: float = float(FEEL.treasure_chance)
static var ROD_BOOST_PER_LEVEL: float = float(FEEL.rod_boost_per_level)
static var ROD_BIG_PER_LEVEL: float = float(FEEL.rod_big_per_level)
# 档案 §13 宝箱：里面出什么按版本写在奖励表 config/reward_rules.json 的 fish_treasure（2026-11-15 规则表统一；
# 原来第 2 版起按中文名查新物品总表，表里写的是当时查到的编号）。旧记录照它记的版本核对；新抛竿记最新一版。
static var TREASURE_POOL_VERSION: int = int(RuleTables.rewards().fish_treasure.version)
static func treasure_pool(version:int=1)->Array:
	var pools: Dictionary = RuleTables.rewards().fish_treasure.pools
	var rows: Array = pools.get(str(clampi(version,1,TREASURE_POOL_VERSION)),[])
	return rows.map(func(r): return [str(r[0]),int(r[1]),int(r[2])])
static func treasure_item(identity:String,seq:int,version:int=1)->Dictionary:
	var pool=treasure_pool(version)
	var total=0
	for entry in pool: total+=int(entry[2])
	var pick=float(("%s|fish_treasure|%d"%[identity,seq]).sha256_text().substr(0,8).hex_to_int())/4294967296.0*total
	for entry in pool:
		pick-=int(entry[2])
		if pick<0:return {"id":entry[0],"quantity":int(entry[1]),"quality":0}
	return {"id":pool[-1][0],"quantity":int(pool[-1][1]),"quality":0}
# 钓到杂物（2026-11-10 主管定，原件没有，开发定·暂定）：每次上钩约 5% 是杂物，鱼竿每高一级少一成（满级 6 级时 2%）。
# 海水（sea）出海藻、漂流瓶，淡水出水草，弹珠汽水空瓶、旧木屐、破草鞋、破渔网、生锈的空罐两边都有，各一样机会。
# 杂物按一星鱼的拉法（好拉），不出宝箱、不进鱼图鉴、不算钓到鱼；能卖 1G 或进堆肥箱。
# 只对新抛竿生效（上下文记 junk_rule=1），旧记录照旧复验。
static var JUNK_CHANCE: float = float(GEAR.junk.chance)
static var JUNK_ROD_CUT: float = float(GEAR.junk.rod_cut)
static var JUNK_RULE_VERSION: int = int(GEAR.junk.rule_version)
static var JUNK_SEA: Array = GEAR.junk.sea
static var JUNK_FRESH: Array = GEAR.junk.fresh
static var JUNK_BOTH: Array = GEAR.junk.both
## 这片水（钓鱼地点的 source_location）钓得上来的杂物编号。
static func junk_pool(water:String)->Array:
	return ((JUNK_SEA if water=="sea" else JUNK_FRESH)+JUNK_BOTH).map(func(id): return str(id))
static func junk_chance(rod_level:int)->float:
	return JUNK_CHANCE*maxf(0.0,1.0-JUNK_ROD_CUT*rod_level)
## 这一竿上钩的是不是杂物：是就返回杂物编号，不是返回 ""（按存档号和第几竿定，读档不变）。
static func junk_for(identity:String,seq:int,water:String,rod_level:int,factor:float=1.0)->String:
	var roll=float(("%s|fish_junk|%d"%[identity,seq]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
	if roll>=junk_chance(rod_level)*factor:return ""
	var pool=junk_pool(water)
	if pool.is_empty():return ""
	var pick=float(("%s|fish_junk_kind|%d"%[identity,seq]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
	return str(pool[int(pick*pool.size())%pool.size()])
## Everything a finished catch puts in the bag: the fish, plus the treasure when one was landed（杂物只给杂物）.
static func catch_items(context:Dictionary,receipt:Dictionary,identity:String)->Array:
	if str(context.get("junk",""))!="":return [{"id":str(context.junk),"quantity":1,"quality":0}]
	var items=[{"id":context.encounter.species_id,"quantity":1+(1 if _charm_roll(context,"double") else 0),"quality":catch_quality(context,bool(receipt.get("perfect",false)))}]
	if receipt.get("treasure",false) and context.has("size_cm"):
		items.append(treasure_item(identity,int(context.start_seq),int(context.get("treasure_pool",1))))
		var charm_spec:Dictionary=charms().get(str(context.get("gear",{}).get("charm","")) if context.get("gear") is Dictionary else "",{})
		if str(charm_spec.get("effect",""))=="treasure_bonus":
			for bi in maxi(0,int(charm_spec.get("value",1))):
				items.append(treasure_item(identity,int(context.start_seq)+7919*(bi+1),int(context.get("treasure_pool",1))))
	return items
static func catch_quality(context:Variant,perfect:bool)->int:
	if not context is Dictionary or not context.has("size_cm"):return 1 if perfect else 0
	var size_range=ecology().species.get(context.get("encounter",{}).get("species_id",""),{}).get("source_size_cm_range",[0,0])
	var big=is_large_size(float(context.size_cm),size_range)
	var quality=3 if big and perfect else 1 if big or perfect else 0
	# 红白穗子（2026-11-12）：两成机会品质升一档。
	return mini(3,quality+1) if _charm_roll(context,"quality") else quality

static func is_large_size(size: float, size_range: Array) -> bool:
	return size >= float(size_range[0]) + 0.7 * float(int(size_range[1]) - int(size_range[0]))

## 只读样例：用现行生态选一条此时可在农场池塘钓的普通鱼。
static func pond_fish_hint(day: int, minute: int, season: String, weather: String, identity: String) -> Dictionary:
	var source := ecology()
	var pool := Ecology.candidate_pool(source, {"location": "pond", "area": "farm", "day": day,
		"season": season, "weather": weather, "minute": minute, "available_locations": ["pond"], "enabled_species": MAP_IDS})
	if not pool.ok: return {}
	var candidates: Array = pool.candidate_ids.filter(func(id): return int(source.species[id].difficulty_stars) < 5)
	if candidates.is_empty(): return {}
	var pick := ("%s|pond_hint|%d" % [identity, day]).sha256_text().substr(0, 8).hex_to_int() % candidates.size()
	return {"species_id": candidates[pick], "area": "farm"}

## 图鉴的暂定递进档，用原有钓获次数和尺寸，无需存新字段。
static func book_note_level(count: int, best_size: int, span: Array) -> int:
	if count <= 0: return 0
	if count >= 10 or (best_size > 0 and span.size() == 2 and is_large_size(float(best_size), span)): return 3
	return 2 if count >= 3 else 1
## 这一竿挂的竿饰是不是这种效果、这一竿中没中（按这一竿的编号定，读档不变）。
static func _charm_roll(context:Variant,effect:String)->bool:
	if not context is Dictionary:return false
	var spec:Dictionary=charms().get(str(context.get("gear",{}).get("charm","")) if context.get("gear") is Dictionary else "",{})
	if str(spec.get("effect",""))!=effect:return false
	var roll=float(("%s|charm_%s"%[str(context.get("session_id","")),effect]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
	return roll<float(spec.value)
const STEADY_HAND_TENSION=0.15
## 鱼池版本（2026-11-12 主管定：改鱼池要升版本号）。新抛竿在记录里写 fish_pool=当前版本；没有这一项的旧记录按第 1 版核对。
## 第 2 版（2026-11-11 数值会话定）：鲤鱼加地下河、温泉，泥鳅加地下河，金鱼加温泉（原来伏流洞每竿都是灯盲鱼、温泉只有冬天的汤主）。
## 以后再改鱼池：版本加一，把这一版新加的写进 POOL_ADDED（{版本: {鱼名: [新加的水域]}}），旧记录就按当时的鱼池重算。
## 只能往鱼池里加；要拿掉或改季节、时段、天气得另写。
static var FISH_POOL_VERSION: int = int(GEAR.fish_pool.version)
static var POOL_ADDED: Dictionary = GEAR.fish_pool.added
## 这一版鱼池里，这片水还没有的鱼（比这一版新的版本才加进来的）。
static func pool_missing(pool_version:int,water:String)->Array:
	var out=[]
	for v in POOL_ADDED:
		if int(v)<=pool_version:continue
		for fish_name in POOL_ADDED[v]:
			if water in POOL_ADDED[v][fish_name]:
				var id=Ecology.species_id(str(fish_name))
				if id!="" and not id in out:out.append(id)
	return out
## 钓竿、饵、浮漂钓具（2026-11-11 主管定：照新物品总表接进钓鱼）。竿在滨野渔具摊按钓鱼等级买（和竿 2 级、玻璃钢竿 5 级、碳素竿 8 级），
## 铁匠铺不再升钓竿；钓鱼时用身上最好的那根。新表只写了竿的说明，饵和钓具只有名字和价钱：下面的效果数值都是开发定·暂定
## （docs/systems/战斗与钓鱼数值.md）。名字按新物品总表取，查不到的那一样就没有。
## 钓竿（表 rods）：level 相当于原来几级钓竿（张力、收线、提竿、大鱼、杂物都按它）、bait 能不能挂饵、tackle 能不能装浮漂钓具、tension 张力涨得再乘几、charm 有没有竿饰格。
## 用户 2026-11-12 定：竹竿什么都不能装；和竿挂饵；玻璃钢竿挂饵和一件浮漂钓具；碳素竿再加一个竿饰格。
## （玻璃钢竿“进度条宽一成”：本游戏没有进度条，做成张力再慢一成）。
## 饵（要和竿以上，从便宜到贵排，没挑就用身上最前面的）：
## （表 baits）wait 等待咬钩乘几、waters 哪几种水更容易上大鱼、big 尺寸二抽取大的机会、style 更爱咬的性格、factor 这种性格的权重乘几、uses 一件能用几竿。
## 2026-11-11 数值会话复核：真饵（蚯蚓、面团饵、红虫、蚕蛹饵）一竿用一个；假饵（毛钩、拟饵小鱼）一件能用 30 竿，
## 没有气味咬钩慢一点（×0.8，原来 ×0.6），免得耐用的假饵把真饵比下去。价钱照新物品总表不变。
const GEAR_USES=30
## 浮漂钓具（表 tackles；玻璃钢竿、碳素竿能装，从便宜到贵排，一件能用 30 竿）：field 改哪个操作数值、value 乘几（tease_count 是加几）、note 说明、uses 一件能用几竿。
## 2026-11-12 新加竹节浮子、桐木浮子、鹿角钩；改的是 precision 里的数值写 "precision.<字段>"，末尾带 + 的是加几、不带的是乘几。
## 咬钩随机（bite 2）起改了效果的老钓具：玉浮漂原来提竿时间长两成，让给秘方饵，改成鱼猛冲时冲得慢两成（旧记录照原来的核对）。
static var TACKLE_V2: Dictionary = RuleTables.whole(GEAR.tackle_v2)
static var TACKLE_BITE6_EXTRA: Dictionary = GEAR.get("tackle_bite6_extra", {})
static var _gear_cache:={}
static func _gear_tables()->Dictionary:
	if _gear_cache.is_empty():
		var rod_map={};var bait_map={};var tackle_map={};var charm_map={}
		for row in GEAR.rods:rod_map[str(row.id)]={"name":str(row.name),"level":int(row.level),"bait":bool(row.bait),"tackle":bool(row.tackle),"tension":float(row.tension),"charm":bool(row.charm),"order":rod_map.size()}
		for row in GEAR.baits:bait_map[str(row.id)]={"name":str(row.name),"wait":float(row.wait),"waters":row.waters.duplicate(),"big":float(row.big),"style":str(row.style),"factor":int(row.factor),"uses":int(row.uses),"order":bait_map.size()}
		for row in GEAR.tackles:tackle_map[str(row.id)]={"name":str(row.name),"field":str(row.field),"value":float(row.value),"note":str(row.note),"uses":int(row.uses),"order":tackle_map.size()}
		for row in GEAR.charms:charm_map[str(row.id)]={"name":str(row.name),"effect":str(row.effect),"value":float(row.value),"note":str(row.note),"order":charm_map.size()}
		_gear_cache={"rods":rod_map,"baits":bait_map,"tackles":tackle_map,"charms":charm_map}
	return _gear_cache
## 测试中途换物品表后清掉。
static func clear_gear_cache()->void:
	_gear_cache={}
## 钓竿表：编号 → {name, level, bait, tackle, tension, order}。
static func rods()->Dictionary:return _gear_tables().rods
## 饵表：编号 → {name, wait, waters, big, style, factor, order}。
static func baits()->Dictionary:return _gear_tables().baits
## 浮漂钓具表：编号 → {name, field, value, note, order}。
static func tackles()->Dictionary:return _gear_tables().tackles
## 竿饰（表 charms；挂在碳素竿竿梢，管运气，不消耗；2026-11-12 用户定）：effect 效果、value 数值、note 说明。
## 效果：treasure 宝箱乘几；rare 三星以上上钩机会乘几（权重按整数：别的 ×2、三星以上 ×3）；quality 品质升一档的机会；
## double 一竿两条的机会；size 尺寸二抽取大的机会；legend 五星鱼上钩机会乘几；junk 杂物机会乘几。都按这一竿的种子定，读档不变。
## 竿饰表：编号 → {name, effect, value, note, order}。
static func charms()->Dictionary:return _gear_tables().charms
## 开局的竹竿（不记进这一竿的记录）和最普通的饵蚯蚓（挂它时照旧只记 bait.used）。
static func plain_rod()->String:return str(GEAR.plain.rod)
static func plain_bait()->String:return str(GEAR.plain.bait)
## 一件饵或钓具能用几竿（1 是一竿用一个；不是饵和钓具也算 1）。用满才少一个，用了几竿记在会话的 gear_wear。
static func gear_uses(id:String)->int:
	return int(baits().get(id,tackles().get(id,{})).get("uses",1))
## 饵的说明（背包里挑饵时写）。
static func bait_note(id:String)->String:
	var b:Dictionary=baits().get(id,{})
	if b.is_empty():return ""
	var parts=["咬钩更快" if float(b.wait)<0.6 else "咬钩快" if float(b.wait)<0.7 else "咬钩快一点"]
	if float(b.big)>0.0:
		var names=[]
		for w in b.waters:names.append(str(Ecology.LOCATION_NAMES.get(w,w)))
		parts.append("、".join(names)+"里更容易上大鱼")
	if str(b.style)!="":parts.append(str({"rush":"猛冲型","cunning":"狡猾型","endurance":"耐力型"}.get(str(b.style),""))+"的鱼更爱咬")
	return "，".join(parts)
## 这一竿用的竿、饵、钓具对不对得上（gear：{rod, bait, tackle} 都可省；竹竿、蚯蚓不记）。对不上返回原因，对得上返回 ""。
static func gear_error(gear:Variant,bait:bool,rod_level:int)->String:
	if not gear is Dictionary:return "invalid_fishing_gear"
	for key in gear:
		if not key in ["rod","bait","tackle","charm"] or not gear[key] is String:return "invalid_fishing_gear"
	var rod:Dictionary={}
	if gear.has("rod"):
		if not rods().has(gear.rod) or gear.rod==plain_rod() or int(rods()[gear.rod].level)!=rod_level:return "invalid_fishing_rod"
		rod=rods()[gear.rod]
	if gear.has("bait") and (not bait or not bool(rod.get("bait",false)) or not baits().has(gear.bait) or gear.bait==plain_bait()):return "invalid_fishing_bait"
	if gear.has("tackle") and (not bool(rod.get("tackle",false)) or not tackles().has(gear.tackle)):return "invalid_fishing_tackle"
	if gear.has("charm") and (not bool(rod.get("charm",false)) or not charms().has(gear.charm)):return "invalid_fishing_charm"
	return ""
## 五星鱼每种只能钓一次（2026-11-11 主管定，像传说鱼）：legends 是钓到过的五星鱼（编号排好序、不重复），这一竿里它们不上钩；
## 不空时记进这一竿的记录（legend_excluded），读档核对时照着重算。旧记录没有这一项，照原样核对。
static func valid_legends(value:Variant)->bool:
	if not value is Array:return false
	var species=ecology().get("species",{})
	for i in value.size():
		var id=value[i]
		if not id is String or not species.has(id) or int(species[id].get("difficulty_stars",0))!=5:return false
		if i>0 and str(value[i-1])>=id:return false
	return true
static func prepare_context(host:Variant,identity:Variant,seq:Variant,bait:Variant=false,food_tension:Variant=0.0,rod_level:Variant=0,version:int=2,fishing_level:Variant=0,steady_hand:Variant=false,sized:Variant=false,big_fish:Variant=false,treasure_seeker:Variant=false,rod_boost:Variant=false,treasure_pool:Variant=1,tuning_version:int=TUNING_VERSION,junk_rule:Variant=0,legends:Variant=[],gear:Variant={},fish_pool:Variant=1,bite:Variant=1,caught_fish:Array=[])->Dictionary:
	if version not in [2,3]: return _fail("invalid_context_version")
	if not Ledger._integer(fish_pool,1,FISH_POOL_VERSION) or (int(fish_pool)>1 and version!=3): return _fail("invalid_fish_pool")
	if not Ledger._integer(bite,1,BITE_VERSION) or (int(bite)>1 and (version!=3 or not sized is bool or not sized)): return _fail("invalid_bite_version")
	if not valid_legends(legends) or (not legends.is_empty() and version!=3): return _fail("invalid_legend_excluded")
	if not Ledger._integer(junk_rule,0,JUNK_RULE_VERSION) or (int(junk_rule)>0 and not sized): return _fail("invalid_junk_rule")
	if tuning_version not in [1,TUNING_VERSION]: return _fail("invalid_tuning_version")
	if not rod_boost is bool or (rod_boost and not sized): return _fail("invalid_rod_boost")
	if not Ledger._integer(treasure_pool,1,TREASURE_POOL_VERSION) or (int(treasure_pool)>1 and not sized): return _fail("invalid_treasure_pool")
	var boosted=rod_boost and int(rod_level)>0
	if not Ledger._integer(fishing_level,0,10) or not steady_hand is bool or not sized is bool or not big_fish is bool or not treasure_seeker is bool or ((big_fish or treasure_seeker) and not sized):return _fail("invalid_fishing_skill")
	if not bait is bool:return _fail("invalid_bait")
	if not Ledger._integer(rod_level,0,ROD_MAX_LEVEL):return _fail("invalid_rod_level")
	# 竿、饵、浮漂钓具（2026-11-11）：不空时记进这一竿的记录（gear），读档核对时照着重算；旧记录没有这一项，照原样核对。
	var gear_problem=gear_error(gear,bait,int(rod_level))
	if gear_problem!="" or (not gear.is_empty() and (version!=3 or not sized)):return _fail(gear_problem if gear_problem!="" else "invalid_fishing_gear")
	var rod_spec:Dictionary=rods().get(gear.get("rod",""),{})
	var bait_spec:Dictionary=baits().get(gear.get("bait",plain_bait()),{}) if bait else {}
	var tackle_spec:Dictionary=tackles().get(gear.get("tackle",""),{})
	var charm_spec:Dictionary=charms().get(gear.get("charm",""),{})
	var water_here=str(sites(version).get(str(host.get("site_id","")) if host is Dictionary else "",{}).get("source_location",""))
	var bait_wait:float=float(bait_spec.get("wait",BAIT_WAIT_MULTIPLIER)) if bait else 1.0
	if bait and int(bite)>=2:
		var rule:Variant=BITE_BAIT_WAIT.get(str(bait_spec.get("name","")),BITE_BAIT_DEFAULT)
		if rule is Dictionary and rule.has("sea"): bait_wait=float(rule.sea if water_here=="sea" else rule.other)
		elif rule is Dictionary and rule.has("wet"): bait_wait=float(rule.wet if host is Dictionary and str(host.get("weather","")) in ["rain","storm"] else rule.other)
		elif rule is Dictionary: bait_wait=float(rule.night if host is Dictionary and int(host.get("minute",0))>=BITE_NIGHT_MINUTE else rule.day)
		else: bait_wait=float(rule)
	# 档案 §8: grilled fish / fish steak. Omit the field for unchanged legacy casts.
	# 烤鱼一类 0.2、0.3，钓运护身符 0.2（2026-11-11），两样同时生效时加在一起（0.4、0.5）。
	if not _number(food_tension) or not float(food_tension) in [0.0,0.2,0.3,0.4,0.5]:return _fail("invalid_food_tension")
	if not Ledger._id(identity) or not Ledger._integer(seq,2):return _fail("invalid_cast_identity")
	if not host is Dictionary or not Ledger._integer(host.get("day"),1) or not host.get("season") is String or host.season!=["spring","summer","autumn","winter"][int((int(host.day)-1)/28)%4]:return _fail("cast_calendar_mismatch")
	var sid=session_id_for(identity,int(seq));var source=ecology()
	if source.is_empty():return _fail("source_configuration_invalid")
	var favor={"style":str(bait_spec.style),"factor":int(bait_spec.factor)} if str(bait_spec.get("style",""))!="" else {}
	if int(bite)>=2 and BITE_BAIT_STYLE.has(str(bait_spec.get("name",""))): favor={"style":str(BITE_BAIT_STYLE[bait_spec.name][0]),"factor":int(BITE_BAIT_STYLE[bait_spec.name][1])}
	# 竿饰：流萤御守三星以上 ×1.5（别的 ×2、三星以上 ×3），龙神鳞五星 ×2。
	if str(charm_spec.get("effect",""))=="rare": favor.merge({"star_min":3,"star_num":3,"star_den":2})
	elif str(charm_spec.get("effect",""))=="legend": favor.merge({"star_min":5,"star_num":2,"star_den":1})
	elif str(charm_spec.get("effect",""))=="uncaught" and not caught_fish.is_empty(): favor.merge({"caught":caught_fish,"uncaught_num":3,"uncaught_den":2})
	# 旧版鱼池：这片水后来才加进来的鱼不上钩（和钓到过的五星鱼一起排除）。
	var absent:Array=legends+pool_missing(int(fish_pool),str(sites(version).get(str(host.get("site_id","")),{}).get("source_location","")))
	var prepared=prepare_cast(configuration(version,tuning_version),source,host,seed_for(identity,int(seq)),sid,version,absent,favor)
	if not prepared.ok:return prepared
	var selected=source.species[prepared.encounter.species_id]
	var junk=junk_for(str(identity),int(seq),water_here,int(rod_level),float(charm_spec.value) if str(charm_spec.get("effect",""))=="junk" else 1.0) if int(junk_rule)>0 else ""
	var stars=1 if junk!="" else int(selected.difficulty_stars)
	prepared.engine_config.precision=precision_profile(stars,selected.engine_style,tuning_version)
	prepared.engine_config.reel_speed=reel_for(stars,int(bite))
	if int(bite)>=2:
		var rng:=RandomNumberGenerator.new()
		rng.seed=seed_for(str(identity)+"|bite",int(seq))
		prepared.engine_config.wait_seconds=snappedf(rng.randf_range(BITE_WAIT[0],BITE_WAIT[1]),0.01)
		prepared.engine_config.tease_count=rng.randi_range(BITE_TEASES[0],BITE_TEASES[1])
		var gaps:=[]
		for i in BITE_GAPS: gaps.append(snappedf(rng.randf_range(BITE_GAP[0],BITE_GAP[1]),0.01))
		prepared.engine_config.tease_gaps=gaps
	if int(bite)>=3:
		prepared.engine_config.start_depth=BITE3_START_DEPTH
		prepared.engine_config.escape_grace=BITE3_ESCAPE_GRACE
		prepared.engine_config.treasure_decay=BITE3_TREASURE_DECAY
	if int(bite)>=4: prepared.engine_config.tug=tug_for(int(bite))
	var sig=signature_for(int(bite),signature_of(str(prepared.encounter.species_id)) if junk=="" else "")
	if not sig.is_empty(): prepared.engine_config.signature=sig
	prepared.engine_config.wait_seconds*=bait_wait
	# bite 6 起：鱼的难度值（物品表 fish.difficulty）和玩家成长（技能、竿、料理）换算进这一竿的数值。
	tune_bite6(prepared.engine_config,int(bite),float(BITE6.junk_difficulty) if junk!="" else difficulty_of(str(prepared.encounter.species_id),stars),int(fishing_level),int(rod_level),float(food_tension),vigor_roll_for(str(identity),int(seq)))
	apply_player(prepared.engine_config,int(bite),float(food_tension),int(rod_level),boosted,int(fishing_level),steady_hand,rod_spec,tackle_spec)
	if int(bite)>=2 and bait and BITE_BAIT_HOOK.has(str(bait_spec.get("name",""))): prepared.engine_config.hook_window*=float(BITE_BAIT_HOOK[bait_spec.name])
	# 档案 §11 treasure: sized (current) casts only; the treasure seeker talent doubles it.
	if sized and junk=="": prepared.engine_config.treasure_chance=minf(1.0,(TREASURE_CHANCE_V2 if int(bite)>=2 else TREASURE_CHANCE)*(float(FEEL.treasure_seeker_scale) if treasure_seeker else 1.0)*(float(charm_spec.value) if str(charm_spec.get("effect",""))=="treasure" else 1.0))
	var context={"version":version,"origin":"source_farm","start_seq":int(seq),"session_id":sid,"cast_context":host.duplicate(true),"encounter":prepared.encounter.duplicate(true),"engine_config_hash":Ledger._encode(prepared.engine_config).sha256_text(),"bait":{"used":bait,"policy_id":BAIT_POLICY_ID,"wait_multiplier":bait_wait,"provisional":true}}
	if tuning_version >= 2: context["tuning_version"]=tuning_version
	if food_tension>0: context["food_tension"]=float(food_tension)
	if int(rod_level)>0: context["rod_level"]=int(rod_level)
	if int(fishing_level)>0: context["fishing_level"]=int(fishing_level)
	if steady_hand: context["steady_hand"]=true
	if sized:
		# 蚕蛹饵、毛钩在对的水里更容易上大鱼：二抽取大的机会和钓竿的加在一起。
		var water=str(sites(version).get(str(host.get("site_id","")),{}).get("source_location",""))
		var bait_big:float=(float(bait_spec.get("big",0.0)) if water in bait_spec.get("waters",[]) else 0.0)+(float(charm_spec.value) if str(charm_spec.get("effect",""))=="size" else 0.0)
		context["size_cm"]=size_for(identity,int(seq),selected.source_size_cm_range,big_fish,minf(1.0,(ROD_BIG_PER_LEVEL*int(rod_level) if boosted else 0.0)+bait_big))
		if boosted: context["rod_boost"]=true
		if big_fish: context["big_fish"]=true
		if treasure_seeker: context["treasure_seeker"]=true
		if int(treasure_pool)>1: context["treasure_pool"]=int(treasure_pool)
		if int(junk_rule)>0: context["junk_rule"]=int(junk_rule)
		if junk!="": context["junk"]=junk
	if not legends.is_empty(): context["legend_excluded"]=legends.duplicate()
	if not caught_fish.is_empty() and str(charm_spec.get("effect",""))=="uncaught": context["caught_fish"]=caught_fish.duplicate()
	if not gear.is_empty(): context["gear"]=gear.duplicate()
	if int(fish_pool)>1: context["fish_pool"]=int(fish_pool)
	if int(bite)>1: context["bite"]=int(bite)
	return {"ok":true,"context":context,"engine_config":prepared.engine_config.duplicate(true)}
static func validate_context(value:Variant,identity:String,max_seq:int)->bool:
	if value is Dictionary and Ledger._integer(value.get("version"),1,1):return FixedV13.validate_context(value,identity,max_seq)
	var fields=CONTEXT_FIELDS.duplicate()
	if value is Dictionary:
		for optional in ["food_tension","rod_level","fishing_level","steady_hand","size_cm","big_fish","treasure_seeker","rod_boost","treasure_pool","tuning_version","junk_rule","junk","legend_excluded","caught_fish","gear","fish_pool","bite"]:
			if value.has(optional): fields.append(optional)
	if not _exact(value,fields) or not Ledger._json_safe(value) or not Ledger._integer(value.get("version"),2,3) or not value.get("origin") is String or value.origin!="source_farm" or not Ledger._integer(value.get("start_seq"),2,max_seq):return false
	if not value.get("session_id") is String or value.session_id!=session_id_for(identity,int(value.start_seq)) or not value.get("engine_config_hash") is String or not _exact(value.get("cast_context"),CONTEXT_KEYS+["verified_gates","area"] if value.version==3 else CONTEXT_KEYS) or not value.get("encounter") is Dictionary:return false
	if not _exact(value.get("bait"),["used","policy_id","wait_multiplier","provisional"]) or not value.bait.get("used") is bool:return false
	if value.has("tuning_version") and not Ledger._integer(value.tuning_version,TUNING_VERSION,TUNING_VERSION):return false
	var host=value.cast_context.duplicate(true)
	if not Ledger._integer(host.get("day"),1) or not Ledger._integer(host.get("minute"),0,1559):return false
	host.day=int(host.day);host.minute=int(host.minute)
	var prepared=prepare_context(host,identity,int(value.start_seq),value.bait.used,value.get("food_tension",0.0),int(value.get("rod_level",0)),int(value.version),value.get("fishing_level",0),value.get("steady_hand",false),value.has("size_cm"),value.get("big_fish",false),value.get("treasure_seeker",false),value.get("rod_boost",false),value.get("treasure_pool",1),int(value.get("tuning_version",1)),value.get("junk_rule",0),value.get("legend_excluded",[]),value.get("gear",{}),value.get("fish_pool",1),value.get("bite",1),value.get("caught_fish",[]))
	return prepared.ok and Ledger._encode(prepared.context)==Ledger._encode(value)
static func legacy_context()->Dictionary:
	var source=ecology()
	if source.is_empty():return {}
	var fish=source.species.fish
	return {"version":1,"origin":"legacy_carp","species_id":"fish","name":fish.original_name,"content_id":fish.content_id}
const V13_CONFIG_HASH="4611a046333c3b0670e857b7c03d90053e6806dbe7aaf171beafcdeef0b2e99e"
const LEGACY_CONFIG_HASH="99d4a4671f55762e3cbb7a1ba6752f45f180d409aef23978cc12cf195dffea9c"
static func initial_state(policy_start_seq:int=2,legacy_boundary:Dictionary={})->Dictionary:
	return {"version":2,"policy_start_seq":policy_start_seq,"legacy_boundary":legacy_boundary.duplicate(true),"bait_policy_start_seq":2,"bait_boundary":{},"active":{},"last":{},"last_binding":{}}
static func migrate_state(old:Dictionary,identity:String,committed_seq:int,source_hash:String,payload_hash:String)->Dictionary:
	var value=old.duplicate(true);value.version=2;value["bait_policy_start_seq"]=committed_seq+1
	value["bait_boundary"]={"validator_version":13,"save_id":identity,"committed_seq":committed_seq,"source_config_hash":source_hash,"source_payload_hash":payload_hash}
	return value
static func valid_bait_boundary(value:Variant,identity:String,policy:int)->bool:
	if not value is Dictionary:return false
	if value.is_empty():return policy==2
	if not _exact(value,["validator_version","save_id","committed_seq","source_config_hash","source_payload_hash"]):return false
	if not Ledger._integer(value.get("validator_version"),13,13) or not value.get("save_id") is String or value.save_id!=identity or not Ledger._integer(value.get("committed_seq"),policy-1,policy-1) or not value.get("source_config_hash") is String or value.source_config_hash!=V13_CONFIG_HASH or not value.get("source_payload_hash") is String or value.source_payload_hash.length()!=64:return false
	for ch in value.source_payload_hash:
		if not ch in "0123456789abcdef":return false
	return true
static func context_policy_matches(value:Dictionary,state:Dictionary)->bool:
	return int(value.version) in [2,3] if int(value.start_seq)>=int(state.bait_policy_start_seq) else int(value.version)==1
static func bind_last(context:Dictionary,result:Dictionary,identity:String,finish_seq:int)->Dictionary:
	# Use the same JSON numeric boundary as persisted ledger state, not raw engine doubles.
	var value=JSON.parse_string(JSON.stringify([identity,finish_seq,context,result]))
	return {"finish_seq":finish_seq,"digest":Ledger._encode(value).sha256_text()}
static func legacy_session_id(value:Variant)->bool:
	if not value is String or not value.begins_with("fish:"):return false
	var suffix=value.substr(5)
	return suffix.is_valid_int() and int(suffix)>=1 and str(int(suffix))==suffix
static func valid_boundary(value:Variant,identity:String,policy:int)->bool:
	if not value is Dictionary:return false
	if value.is_empty():return policy==2
	if not _exact(value,["validator_version","save_id","committed_seq","source_config_hash","source_payload_hash"]):return false
	if not Ledger._integer(value.get("validator_version"),12,12) or not value.get("save_id") is String or value.save_id!=identity or not Ledger._integer(value.get("committed_seq"),policy-1,policy-1) or not value.get("source_config_hash") is String or value.source_config_hash!=LEGACY_CONFIG_HASH or not value.get("source_payload_hash") is String or value.source_payload_hash.length()!=64:return false
	for ch in value.source_payload_hash:
		if not ch in "0123456789abcdef":return false
	return true
static func validate_state(value:Variant,identity:String,committed_seq:int,active_id:String,last_result:Dictionary)->bool:
	if not _exact(value,["version","policy_start_seq","legacy_boundary","bait_policy_start_seq","bait_boundary","active","last","last_binding"]) or not Ledger._json_safe(value) or not Ledger._integer(value.get("version"),2,2) or not Ledger._integer(value.get("policy_start_seq"),2,committed_seq+1) or not value.get("active") is Dictionary or not value.get("last") is Dictionary:return false
	if not valid_boundary(value.get("legacy_boundary"),identity,int(value.policy_start_seq)):return false
	if not Ledger._integer(value.get("bait_policy_start_seq"),int(value.policy_start_seq),committed_seq+1) or not valid_bait_boundary(value.get("bait_boundary"),identity,int(value.bait_policy_start_seq)):return false
	if active_id=="":
		if not value.active.is_empty():return false
	elif not validate_context(value.active,identity,committed_seq) or value.active.session_id!=active_id or value.active.start_seq<value.policy_start_seq or not context_policy_matches(value.active,value):return false
	if not value.get("last_binding") is Dictionary:return false
	if last_result.is_empty():return value.last.is_empty() and value.last_binding.is_empty()
	if not last_result.get("session_id") is String:return false
	if value.last.is_empty():return false
	if value.last.get("origin") is String and value.last.origin=="legacy_carp":return value.last_binding.is_empty() and not value.legacy_boundary.is_empty() and legacy_session_id(last_result.session_id) and Ledger._encode(value.last)==Ledger._encode(legacy_context())
	if not validate_context(value.last,identity,committed_seq) or value.last.start_seq<value.policy_start_seq or not context_policy_matches(value.last,value) or value.last.session_id!=last_result.get("session_id") or not last_result.get("treasure") is bool or (last_result.treasure and not value.last.has("size_cm")):return false
	if not _exact(value.last_binding,["finish_seq","digest"]) or not Ledger._integer(value.last_binding.get("finish_seq"),int(value.last.start_seq)+1,committed_seq) or not value.last_binding.get("digest") is String:return false
	return Ledger._encode(value.last_binding)==Ledger._encode(bind_last(value.last,last_result,identity,int(value.last_binding.finish_seq)))
static func result_species(result:Dictionary,seq:int,state:Dictionary,identity:String)->Dictionary:
	if not result.get("session_id") is String:return _fail("invalid_catch_session")
	if seq<int(state.policy_start_seq):
		if result.has("catch_context") or result.has("action") or not legacy_session_id(result.session_id):return _fail("unexpected_legacy_catch_context")
		return {"ok":true,"species_id":"fish"}
	if not result.get("action") is String or result.action!="fish_finish":return _fail("invalid_fish_finish_header")
	if not result.get("treasure") is bool:return _fail("unsupported_fish_treasure")
	var context=result.get("catch_context")
	if not validate_context(context,identity,seq-1) or context.start_seq<int(state.policy_start_seq) or not context_policy_matches(context,state) or context.session_id!=result.get("session_id"):return _fail("invalid_catch_context")
	if result.treasure and not context.has("size_cm"):return _fail("unsupported_fish_treasure")
	return {"ok":true,"species_id":context.encounter.species_id}
static func presentation(context:Dictionary,reveal:bool)->Dictionary:
	if context.is_empty():return {}
	if not context.get("origin") is String:return {}
	if context.origin=="legacy_carp":
		return {"origin":"legacy_carp","reveal_identity":reveal,"species_id":"fish" if reveal else "","name":context.name if reveal else "未辨认的鱼","content_id":context.content_id if reveal else null,"measured_size_cm":null,"size_known":false}
	if int(context.version)==1:return FixedV13.presentation(context,reveal)
	var encounter=context.encounter
	if reveal and str(context.get("junk",""))!="":
		var junk=str(context.junk)
		return {"origin":"source_farm","session_id":context.session_id,"reveal_identity":true,"junk":true,"species_id":junk,"name":ItemNames.name_of(junk),"content_id":null,"style":ecology().species[encounter.species_id].engine_style,"measured_size_cm":null,"size_known":false,"quality_policy":"junk_v1","provisional_tuning":true,"bait_used":context.bait.used,"bait_wait_multiplier":context.bait.wait_multiplier,"bait_effect_implemented":true,"difficulty_stars":1,"precision_policy":"v14_provisional_five_skills"}
	return {"origin":"source_farm","session_id":context.session_id,"reveal_identity":reveal,"species_id":encounter.species_id if reveal else "","name":encounter.name if reveal else "未辨认的鱼","content_id":encounter.content_id if reveal else null,"style":ecology().species[encounter.species_id].engine_style,"measured_size_cm":context.get("size_cm") if reveal else null,"size_known":reveal and context.has("size_cm"),"quality_policy":"source_size_v1" if context.has("size_cm") else "legacy_perfect_only_v1","provisional_tuning":true,"bait_used":context.bait.used,"bait_wait_multiplier":context.bait.wait_multiplier,"bait_effect_implemented":true,"difficulty_stars":ecology().species[encounter.species_id].difficulty_stars,"precision_policy":"v14_provisional_five_skills"}
