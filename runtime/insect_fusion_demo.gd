extends RefCounted
## 演示会话只持有临时亲本、参赛者和竞技场。正式存档和祭台不引用此脚本。
const Session = preload("res://runtime/game_session.gd")
const Life = preload("res://runtime/game_insect_life.gd")
const Passives = preload("res://runtime/battle_passive_adapter.gd")
const Arena = preload("res://core/battle_arena.gd")
const Tactics = preload("res://core/battle_tactics.gd")

const EngineV3 = preload("res://runtime/insect_fusion.gd")
static var engine: EngineV3

static func assemble(first: String, second: String, seed_value: Variant = null) -> Dictionary:
	if engine == null: engine = EngineV3.new()
	var data := engine.draw([engine.parent(first),engine.parent(second)],seed_value)
	if data.has("error"): return data
	var replay := engine.restore(data.plan,true)
	if replay.has("error"): return replay
	data.layout = replay.layout
	data.plan.merge(engine.battle_traits(data.plan))
	data.quality = {"issues":[],"score":data.score,"visible_area":data.area}
	return data

static func replay_v2(first: String, second: String, seed_value: int) -> Dictionary:
	var script := ProjectSettings.globalize_path("res://tools/art/insect_fusion/battle_rig.py")
	var args := PackedStringArray([script, first, second, str(seed_value)])
	var output := []
	var status := OS.execute("python", args, output, true)
	if status != 0:
		var cached := PackedStringArray(["run", "--offline", "--no-project", "--with", "pillow", "python"])
		cached.append_array(args)
		output.clear()
		status = OS.execute("uv", cached, output, true)
	if status != 0: return {"error": "".join(output)}
	var data = JSON.parse_string("".join(output))
	return data if data is Dictionary else {"error": "invalid_fusion_output"}


static func fighter(data: Dictionary) -> Dictionary:
	var plan: Dictionary = data.plan
	var session := Session.new()
	var owner: String = plan.parents[int(plan.body)].id
	var actor: Dictionary = session._rival_actor(owner, 1, "fusion_demo", str(plan.seed)).actor
	actor.id = "fusion"
	actor.fusion_demo = true
	actor.flight_tier = plan.get("flight_tier","full" if plan.can_fly else "none")
	actor.element = plan.elements[0]
	if plan.elements.size() == 2: actor.secondary_element = plan.elements[1]
	actor.size = float(plan.body_px) / 200.0
	if int(plan.version) == 3: actor.size = EngineV3.SCALES[int(plan.grade)-1]
	actor.skills = Life.battle_skills(plan.skills)
	actor.erase("trait")
	# 第二轮固定演示保留当时的身法。现行演示由竞技场按实装飞行档限制巡飞。
	if int(plan.version) == 2 and (Tactics.family_of(actor).get("flies", false) or Tactics.POKE.has(actor.get("family", ""))):
		actor.erase("family")
	actor.body = {"legs": data.layout.legs.size(), "wings": data.layout.parts.has("elytron") or data.layout.parts.has("hindwing"),
		"jaws": data.layout.parts.has("mandible") or data.layout.parts.has("foreclaw") or plan.tags.has("大颚")}
	# 一级基础属性各取高值，继承习性按其供体的正式参数生效。
	var stats := {}
	for parent in plan.parents:
		var bug := Life.generated("fusion_demo", parent.id, "%s/%s" % [plan.seed, parent.id])
		for attr in bug.stats:
			stats[attr] = maxf(float(stats.get(attr, 0)), float(bug.stats[attr]))
		if parent.passive == plan.passive: Passives.apply(actor, parent.id)
	actor.stats = stats
	if plan.passive_fallback:
		actor.passive = {"坚忍": "grit", "耐力": "vigor", "群居": "colony", "伏击": "ambush"}[plan.passive]
		actor.passive_name = plan.passive
		actor.erase("passive_p")
		actor.erase("passive_t")
	return actor


static func matchup(data: Dictionary, opponent: String, fight_seed: int) -> Dictionary:
	var session := Session.new()
	var other := session._rival_actor(opponent, 1, "fusion_opponent", str(fight_seed))
	if other.is_empty(): return {"error": "unknown_opponent"}
	var mine := fighter(data)
	other.actor.id = "ordinary"
	var arena := Arena.new()
	var opts: Dictionary = session.Config.battle_options()
	var ok := arena.configure(mine, other.actor, opts, fight_seed)
	if not ok.ok: return ok
	return {"arena": arena, "mine": mine, "other": other.actor, "options": opts}
