extends RefCounted
## Pure HOST-INTERNAL cast preparation. No live map, resources, save, receipt or award authority.
const Ecology = preload("v13_fishing_ecology.gd")
const Session = preload("v13_fishing_session.gd")
const IDS = ["fish", "content:fish:a557bf0a7f69cba8207e", "content:fish:42a31707aaa1de031643", "content:fish:459f3c75079def1f9480", "content:fish:505bf7ae20e812ebe25d", "content:fish:6d0f489ad522388e41b4", "content:fish:488f2a0ed7e2e512aebf", "content:fish:f021adcada1068cc72ba", "content:fish:da86784e79921327596c"]
const CONTEXT_KEYS = ["runtime_map_id", "site_id", "day", "season", "minute", "weather", "player_position"]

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

static func sites() -> Dictionary:
	# Explicit working-map binding, not an original map ID. Reach is provisional.
	return {"farm_pond": {"runtime_map_id": "functional_farm", "source_location": "农场与田野", "position": [1080, 550], "reach": 104.0}}

static func _policies() -> Dictionary:
	return {"authority": "host_internal_only_not_client_arguments", "selection": "explicit_positive_integer_weights_local_seeded_rng_source_order",
		"quality_id": "legacy_perfect_only_v1", "quality": "perfect_1_otherwise_0_provisional_size_rules_not_implemented",
		"measured_size_cm": null, "size_distribution": null, "xp_rank": null, "rarity": null,
		"treasure": "disabled_no_reward_settlement", "time": "adapter_start_inclusive_end_exclusive_not_source_endpoint_fact",
		"rain": "adapter_rain_only_conservative_mapping_not_source_explicit_storm_exclusion"}

static func configuration() -> Dictionary:
	# Frozen v11 inherited numerical baseline; NOT sourced species balance.
	var baseline = {"wait_seconds": 1.0, "tease_seconds": 0.6, "tease_count": 2, "hook_window": 1.5,
		"start_x": 0.0, "start_depth": 0.5, "start_tension": 0.1, "swim_speed": 0.08, "escape_speed": 0.025,
		"control_speed": 0.12, "reel_speed": 0.12, "pause_reel_scale": 0.5, "tension_gain": 0.08,
		"release_rate": 0.25, "cycle_seconds": 2.0, "warning_seconds": 0.2, "surge_seconds": 0.3,
		"pause_seconds": 0.2, "surge_scale": 2.0, "treasure_chance": 0.0, "treasure_safe_limit": 0.7, "treasure_seconds": 1.0}
	var weights = {}
	for id in IDS: weights[id] = 1
	var profiles = {}
	for style in Session.STYLES:
		var engine = baseline.duplicate(true)
		engine.style = style
		profiles[style] = {"id": "farm_" + style + "_baseline_v1", "status": "provisional_test_tuning",
			"notes": "Implementation provisional: inherited v11 numbers, source style only; no final difficulty, bait, tool or size balance.", "engine_config": engine}
	return {"id": "farm_fishing_preparation_v1", "status": "implementation_provisional", "enabled_species": IDS.duplicate(),
		"sites": sites(), "selection_policy_id": "farm_equal_weights_v1", "weights": weights, "profiles": profiles, "policies": _policies()}

static func validate_configuration(config: Variant, ecology: Variant) -> Array:
	if not ecology is Dictionary: return ["invalid_ecology"]
	var errors = Ecology.validate_configuration(ecology)
	if not errors.is_empty(): return errors
	if not _exact(config, ["id", "status", "enabled_species", "sites", "selection_policy_id", "weights", "profiles", "policies"]): return ["invalid_configuration_shape"]
	if not _label(config.id) or not config.status is String or config.status != "implementation_provisional" or not _label(config.selection_policy_id): return ["invalid_configuration_identity"]
	if not config.enabled_species is Array or not config.sites is Dictionary or not config.policies is Dictionary: return ["invalid_scope_or_policy_type"]
	if config.enabled_species != IDS or config.sites != sites() or config.policies != _policies(): return ["altered_scope_or_policy"]
	if not _exact(config.weights, IDS): return ["invalid_weights"]
	for id in IDS:
		if not config.weights[id] is int or config.weights[id] < 1 or config.weights[id] > 1000000: return ["invalid_weight:" + id]
	if not _exact(config.profiles, Session.STYLES): return ["invalid_profiles"]
	for style in Session.STYLES:
		var profile: Variant = config.profiles[style]
		if not _exact(profile, ["id", "status", "notes", "engine_config"]) or not _label(profile.id): return ["invalid_profile:" + style]
		if not profile.status is String or profile.status != "provisional_test_tuning" or not profile.notes is String or profile.notes.strip_edges().is_empty(): return ["invalid_profile_metadata:" + style]
		if not profile.engine_config is Dictionary or not profile.engine_config.get("style") is String or profile.engine_config.style != style: return ["invalid_profile_style:" + style]
		var representative = "fish" if style == "endurance" else IDS[2] if style == "cunning" else IDS[8]
		var prepared = Ecology.prepare_session_config(ecology, representative, profile)
		if not prepared.ok: return prepared.errors
		if prepared.config.treasure_chance != 0.0: return ["treasure_not_supported"]
	return []

static func prepare_cast(config: Variant, ecology: Variant, context: Variant, random_seed: Variant, session_id: Variant) -> Dictionary:
	var errors = validate_configuration(config, ecology)
	if not errors.is_empty(): return {"ok": false, "errors": errors}
	if not _exact(context, CONTEXT_KEYS): return _fail("invalid_context_shape")
	if not random_seed is int or not _label(session_id): return _fail("invalid_cast_identity")
	if not context.runtime_map_id is String or not context.site_id is String or context.runtime_map_id != "functional_farm" or context.site_id != "farm_pond": return _fail("unavailable_map_or_site")
	if not context.day is int or context.day < 1 or context.day > 1000000000: return _fail("invalid_day")
	if not context.minute is int or context.minute < 0 or context.minute > 1559: return _fail("invalid_minute")
	if not context.season is String or not context.weather is String: return _fail("invalid_ecology_context")
	var position: Variant = context.player_position
	if not position is Array or position.size() != 2 or not _number(position[0]) or not _number(position[1]): return _fail("invalid_position")
	var site: Dictionary = config.sites.farm_pond
	# Bound coordinates before vector conversion to avoid overflow/precision surprises.
	if absf(float(position[0])) > 1000000 or absf(float(position[1])) > 1000000: return _fail("invalid_position")
	if Vector2(position[0], position[1]).distance_to(Vector2(site.position[0], site.position[1])) > site.reach: return _fail("site_out_of_reach")
	var pool = Ecology.candidate_pool(ecology, {"location": site.source_location, "season": context.season,
		"weather": context.weather, "minute": context.minute, "available_locations": [site.source_location],
		"enabled_species": config.enabled_species.duplicate(), "verified_gates": {}})
	if not pool.ok: return pool
	if pool.candidate_ids.is_empty(): return _fail("no_eligible_fish")
	var total: int = 0
	for id in pool.candidate_ids: total += config.weights[id]
	var rng = RandomNumberGenerator.new()
	rng.seed = random_seed
	var draw: int = rng.randi_range(0, total - 1)
	var selected: String = ""
	for id in pool.candidate_ids:
		draw -= int(config.weights[id])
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
const Ledger = preload("../../core/inventory_ledger.gd")
const CONTEXT_FIELDS = ["version","origin","start_seq","session_id","cast_context","encounter","engine_config_hash"]
static var _source = {}
const PROFILE_PATH="res://runtime/save_profiles/v13.json"
const PROFILE_SHA256="22a7c22103c7a816581dc16e0a70c4bbc4d74e4c4e951661999a25cd84820ca1"
static func ecology() -> Dictionary:
	# Frozen profile only; no live registry/file policy and no poisonable warm source.
	if not FileAccess.file_exists(PROFILE_PATH):return {}
	var raw=FileAccess.get_file_as_string(PROFILE_PATH)
	if raw.sha256_text()!=PROFILE_SHA256:return {}
	var parsed=JSON.parse_string(raw)
	if not parsed is Dictionary or not parsed.get("fishing_ecology") is Dictionary:return {}
	return Ledger._canonical(parsed.fishing_ecology)
static func seed_for(identity:String,seq:int)->int:
	return (identity+"|farm_fishing_v1|"+str(seq)).sha256_text().substr(0,15).hex_to_int()
static func session_id_for(identity:String,seq:int)->String:
	return "fish:"+identity.sha256_text().substr(0,16)+":"+str(seq)
static func prepare_context(host:Variant,identity:Variant,seq:Variant)->Dictionary:
	if not Ledger._id(identity) or not Ledger._integer(seq,2):return _fail("invalid_cast_identity")
	if not host is Dictionary or not Ledger._integer(host.get("day"),1) or not host.get("season") is String or host.season!=["spring","summer","autumn","winter"][int((int(host.day)-1)/28)%4]:return _fail("cast_calendar_mismatch")
	var sid=session_id_for(identity,int(seq));var source=ecology()
	if source.is_empty():return _fail("source_configuration_invalid")
	var prepared=prepare_cast(configuration(),source,host,seed_for(identity,int(seq)),sid)
	if not prepared.ok:return prepared
	var context={"version":1,"origin":"source_farm","start_seq":int(seq),"session_id":sid,"cast_context":host.duplicate(true),"encounter":prepared.encounter.duplicate(true),"engine_config_hash":Ledger._encode(prepared.engine_config).sha256_text()}
	return {"ok":true,"context":context,"engine_config":prepared.engine_config.duplicate(true)}
static func validate_context(value:Variant,identity:String,max_seq:int)->bool:
	if not _exact(value,CONTEXT_FIELDS) or not Ledger._json_safe(value) or not Ledger._integer(value.get("version"),1,1) or not value.get("origin") is String or value.origin!="source_farm" or not Ledger._integer(value.get("start_seq"),2,max_seq):return false
	if not value.get("session_id") is String or value.session_id!=session_id_for(identity,int(value.start_seq)) or not value.get("engine_config_hash") is String or not _exact(value.get("cast_context"),CONTEXT_KEYS) or not value.get("encounter") is Dictionary:return false
	var host=value.cast_context.duplicate(true)
	if not Ledger._integer(host.get("day"),1) or not Ledger._integer(host.get("minute"),0,1559):return false
	host.day=int(host.day);host.minute=int(host.minute)
	var prepared=prepare_context(host,identity,int(value.start_seq))
	return prepared.ok and Ledger._encode(prepared.context)==Ledger._encode(value)
static func legacy_context()->Dictionary:
	var source=ecology()
	if source.is_empty():return {}
	var fish=source.species.fish
	return {"version":1,"origin":"legacy_carp","species_id":"fish","name":fish.original_name,"content_id":fish.content_id}
const LEGACY_CONFIG_HASH="99d4a4671f55762e3cbb7a1ba6752f45f180d409aef23978cc12cf195dffea9c"
static func initial_state(policy_start_seq:int=2,legacy_boundary:Dictionary={})->Dictionary:
	return {"version":1,"policy_start_seq":policy_start_seq,"legacy_boundary":legacy_boundary.duplicate(true),"active":{},"last":{},"last_binding":{}}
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
	if not _exact(value,["version","policy_start_seq","legacy_boundary","active","last","last_binding"]) or not Ledger._json_safe(value) or not Ledger._integer(value.get("version"),1,1) or not Ledger._integer(value.get("policy_start_seq"),2,committed_seq+1) or not value.get("active") is Dictionary or not value.get("last") is Dictionary:return false
	if not valid_boundary(value.get("legacy_boundary"),identity,int(value.policy_start_seq)):return false
	if active_id=="":
		if not value.active.is_empty():return false
	elif not validate_context(value.active,identity,committed_seq) or value.active.session_id!=active_id or value.active.start_seq<value.policy_start_seq:return false
	if not value.get("last_binding") is Dictionary:return false
	if last_result.is_empty():return value.last.is_empty() and value.last_binding.is_empty()
	if not last_result.get("session_id") is String:return false
	if value.last.is_empty():return false
	if value.last.get("origin") is String and value.last.origin=="legacy_carp":return value.last_binding.is_empty() and not value.legacy_boundary.is_empty() and legacy_session_id(last_result.session_id) and Ledger._encode(value.last)==Ledger._encode(legacy_context())
	if not validate_context(value.last,identity,committed_seq) or value.last.start_seq<value.policy_start_seq or value.last.session_id!=last_result.get("session_id") or not last_result.get("treasure") is bool or last_result.treasure:return false
	if not _exact(value.last_binding,["finish_seq","digest"]) or not Ledger._integer(value.last_binding.get("finish_seq"),int(value.last.start_seq)+1,committed_seq) or not value.last_binding.get("digest") is String:return false
	return Ledger._encode(value.last_binding)==Ledger._encode(bind_last(value.last,last_result,identity,int(value.last_binding.finish_seq)))
static func result_species(result:Dictionary,seq:int,state:Dictionary,identity:String)->Dictionary:
	if not result.get("session_id") is String:return _fail("invalid_catch_session")
	if seq<int(state.policy_start_seq):
		if result.has("catch_context") or result.has("action") or not legacy_session_id(result.session_id):return _fail("unexpected_legacy_catch_context")
		return {"ok":true,"species_id":"fish"}
	if not result.get("action") is String or result.action!="fish_finish":return _fail("invalid_fish_finish_header")
	if not result.get("treasure") is bool or result.treasure:return _fail("unsupported_fish_treasure")
	var context=result.get("catch_context")
	if not validate_context(context,identity,seq-1) or context.start_seq<int(state.policy_start_seq) or context.session_id!=result.get("session_id"):return _fail("invalid_catch_context")
	return {"ok":true,"species_id":context.encounter.species_id}
static func presentation(context:Dictionary,reveal:bool)->Dictionary:
	if context.is_empty():return {}
	if not context.get("origin") is String:return {}
	if context.origin=="legacy_carp":
		return {"origin":"legacy_carp","reveal_identity":reveal,"species_id":"fish" if reveal else "","name":context.name if reveal else "未辨认的鱼","content_id":context.content_id if reveal else null,"measured_size_cm":null,"size_known":false}
	var encounter=context.encounter
	return {"origin":"source_farm","session_id":context.session_id,"reveal_identity":reveal,"species_id":encounter.species_id if reveal else "","name":encounter.name if reveal else "未辨认的鱼","content_id":encounter.content_id if reveal else null,"style":ecology().species[encounter.species_id].engine_style,"measured_size_cm":null,"size_known":false,"quality_policy":"legacy_perfect_only_v1","provisional_tuning":true}
