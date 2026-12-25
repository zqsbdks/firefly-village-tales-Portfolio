extends RefCounted
## Test-only real input driver. No fish selection, configuration override, terminal
## result fabrication, resource grant, clock patch, or acquisition-history write.
const Config=preload("res://runtime/game_config.gd")

static func move_session_to_site(session: RefCounted,site_id: String="farm_pond") -> bool:
	var sites=Config.fishing_sites()
	if not sites.has(site_id): return false
	var point: Array=sites[site_id].position
	session.set_player_position(Vector2(point[0],point[1]))
	return true

static func move_to_site(world: Node,site_id: String="farm_pond") -> bool:
	var sites=Config.fishing_sites()
	if not sites.has(site_id): return false
	var point: Array=sites[site_id].position
	world.player_position=Vector2(point[0],point[1])
	world.session.set_player_position(world.player_position)
	world.refresh()
	return true

static func key(world: Node,code: int,pressed: bool,echo: bool=false) -> void:
	var input=InputEventKey.new()
	input.physical_keycode=code; input.pressed=pressed; input.echo=echo
	world._input(input)

static func cast_args(world: Node,bait: bool=false,site_id: String="farm_pond") -> Dictionary:
	return {"site_id":site_id,"bait":bait,"save_id":world.snapshot.save_id,"expected_day":int(world.snapshot.day),"view_lease":world.acquisition_lease}

static func start(world: Node,bait: bool=false,site_id: String="farm_pond") -> bool:
	if not move_to_site(world,site_id): return false
	world._on_action("fish",cast_args(world,bait,site_id))
	return world.session.fishing_session!=null and not world.snapshot.active_fish.is_empty()

static func play_catch(world: Node,max_ticks: int=12000) -> Dictionary:
	if world.session.fishing_session==null: return {"finished":false,"caught":false,"reason":"no_live_session"}
	# A complete automated input gesture starts by physically releasing prior
	# keys. Never erase UI/core latches directly or treat lifecycle clear as up.
	for code in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_E]: key(world,code,false)
	var session_id: String=world.snapshot.active_fish
	var phases={}
	for tick in max_ticks:
		if world.session.fishing_session==null:
			var terminal: Dictionary=world.snapshot.get("last_fish",{})
			return {"finished":terminal.get("session_id","")==session_id,"caught":terminal.get("caught",false),"terminal":terminal.duplicate(true),"session_id":session_id,"ticks":tick,"phases":phases}
		var frame: Dictionary=world.session.fishing_session.snapshot()
		phases[frame.state]=true
		if frame.state=="TERMINAL":
			return {"finished":true,"caught":frame.result.get("caught",false),"terminal":frame.result.duplicate(true),"session_id":session_id,"ticks":tick,"phases":phases}
		if frame.state=="BITE":
			key(world,KEY_SPACE,true); key(world,KEY_SPACE,false)
		elif frame.state=="FIGHT":
			var pull=frame.tension<.55
			key(world,KEY_A,pull and frame.swim_direction>=0)
			key(world,KEY_D,pull and frame.swim_direction<0)
		world.advance_activity(.01 if frame.state=="FIGHT" else .05)
	return {"finished":false,"caught":false,"reason":"bounded_real_input_timeout","session_id":session_id,"phases":phases,"last_state":world.session.fishing_session.snapshot() if world.session.fishing_session!=null else {},"context":world.snapshot.get("fishing_context",{})}
