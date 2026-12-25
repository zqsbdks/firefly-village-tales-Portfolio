extends RefCounted
## Deterministic *initial identity*, not a spawned reward fixture. All insects are
## then acquired by real point-local host/UI actions with their normal costs.
const Life=preload("res://runtime/game_insect_life.gd")
static func seed_fresh(world: Node, prefix: String="ui_insects") -> bool:
	if not seed_session(world.session,prefix): return false
	world.refresh(false)
	return true
static func seed_session(s: RefCounted, prefix: String="ui_insects") -> bool:
	if s.view().day!=1 or not s.view().insects.is_empty() or s.ledger.snapshot().committed_seq!=1: return false
	var identity=""
	for n in 100:
		var candidate="save:%s_%d" % [prefix,n]; var seed=Life.seed_for(candidate); var all_caught=true
		for day in [1,2]:
			for point in Life.active_ids(seed,day,"sun"):
				if Life.expected_catch(seed,day,point)=="": all_caught=false; break
		if all_caught: identity=candidate; break
	if identity.is_empty(): return false
	var original=s._snapshot(); var slots=s.ledger.snapshot().slots
	s._save_id=identity; var domains=s._domains()
	if not domains.ok: return false
	var started=domains.progression.plan_observation(domains.progression.initial_snapshot(),1,"day_started",{},{"day":1})
	if not started.ok: return false
	original.progression=started.candidate; original.insect_ecology=Life.initial_state(2 if s._is_clear_farm() else 1)
	original=s._save_domains(domains,original)
	s.ledger=s._ledger()
	if not s.ledger.commit_sequence(0,1,{},{"items":slots},{"game":original}).ok: return false
	return true
static func capture_count(world: Node, count: int) -> bool:
	var target=world.snapshot.insects.size()+count
	var available=world.session.view().capture_points.duplicate(true)
	for point in available:
		if not point.available: continue
		world.player_position=Vector2(point.position[0],point.position[1]); world.session.set_player_position(world.player_position)
		world._on_action("insect_capture",{"point_id":point.id,"save_id":world.snapshot.save_id,"expected_day":world.snapshot.day})
		if world.snapshot.insects.size()>=target: return true
	return false
