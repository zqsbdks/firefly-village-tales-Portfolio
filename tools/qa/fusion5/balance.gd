extends SceneTree

const Session = preload("res://runtime/game_session.gd")
const Life = preload("res://runtime/game_insect_life.gd")
const Arena = preload("res://core/battle_arena.gd")
const LEVEL := 7
var game := Session.new()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var group := args[1]
	var pool: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))[group]
	var stars := {}
	var engine := Life.fusion_engine()
	for id in engine.atlas:
		var rank := int(Life.metadata(id).stars)
		if not stars.has(rank): stars[rank] = []
		stars[rank].append(id)
	var summary := {"group":group,"wins":0,"draws":0,"games":0,"samples":[]}
	for row in pool:
		if Life.supernatural(row[0]) or Life.supernatural(row[1]): continue
		var seed_value := int(row[2])
		var made := specimen(row[0],row[1],seed_value)
		if made.is_empty() or made.group != group:
			printerr("样本未按同一配方生成 ",row)
			quit(1)
			return
		if args.has("control"): made.actor.flight_tier = "none"
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var opponents: Array = []
		for j in 2:
			var peers: Array = stars[made.stars]
			var id: String = peers[rng.randi_range(0,peers.size()-1)]
			var rival: Dictionary = game._rival_actor(id,LEVEL,"fusion5",str(seed_value)+"/"+str(j)).actor
			var seed_fight := rng.randi()
			opponents.append([id, seed_fight])
			for swap in [false,true]:
				var victor := fight(rival if swap else made.actor,made.actor if swap else rival,seed_fight)
				if victor.is_empty():
					quit(1)
					return
				summary.games += 1
				summary.wins += int(victor == "fusion")
				summary.draws += int(victor == "draw")
		summary.samples.append([row,opponents])
		if summary.samples.size()%8==0: print(group," ",summary.games," 局，融合胜 ",summary.wins)
		if summary.samples.size() >= int(args[2]): break
	var file := FileAccess.open(args[3],FileAccess.WRITE)
	file.store_string(JSON.stringify(summary))
	file.close()
	quit(0)

func specimen(a: String,b: String,seed_value: int) -> Dictionary:
	var engine := Life.fusion_engine()
	var parents := []
	var ids := []
	var box := Session.Insects.new(Life.core_config())
	for id in [a,b]:
		var bug := Life.generated("fusion5",id,"%s/%s" % [seed_value,id])
		bug.length = roundi(engine.parent(id).length_mm*10)
		bug.level = Session.Insects.MAX_LEVEL
		bug.skills = Life.skills_for(id,bug.level)
		if not box.register(bug).ok: return {}
		ids.append(bug.id)
		parents.append(Life.fusion_parent(bug))
	var receipt := engine.draw(parents,seed_value)
	if receipt.has("error"): return {}
	var plan: Dictionary = receipt.plan
	var choices := Life.fusion_choices(plan)
	var traits := engine.battle_traits(plan)
	var side: String = choices.passives.keys()[seed_value % choices.passives.size()]
	var skills: Array = traits.skills.filter(func(s): return s in choices.skills)
	if not Life.valid_fusion_choices(skills,choices): return {}
	var fused := box.fuse(ids[0],ids[1],skills,ids[int(side=="b")],"fusion",{},plan,choices.elements,
			choices.passives[side] if side=="default" else "",receipt.score)
	if not fused.ok: return {}
	var child: Dictionary = box.state.bugs.fusion
	child.level = LEVEL
	return {"actor":game._gu_actor(child,"fusion"),"stars":child.stars,"plan":plan,
		"group":str(engine.atlas[child.species].motion)+"/"+plan.flight_tier}

func fight(left: Dictionary,right: Dictionary,seed_value: int) -> String:
	var arena := Arena.new()
	if not arena.configure(left,right,Session.Config.battle_options(),seed_value).ok: return ""
	for second in 320:
		var outcome: Dictionary = arena.advance(1.0).result
		if not outcome.is_empty(): return outcome.winner
	return ""
