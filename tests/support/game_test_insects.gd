extends RefCounted
## Test-only fixture selection: walk to a real enabled source point and issue the
## normal command. Does not grant a bug, change stats, RNG, weather or resources.
const Life=preload("res://runtime/game_insect_life.gd")
static func capture(s,wanted: String="") -> Dictionary:
	for day_attempt in 112:
		var state=s._snapshot().capture
		for point in s.view().capture_points:
			if not point.available: continue
			var expected=Life.expected_catch(int(state.seed),int(state.day),point.id)
			if expected=="" or (wanted!="" and expected!=wanted): continue
			s.set_player_position(Vector2(point.position[0],point.position[1]))
			return s.command("capture",{"point_id":point.id})
		var next=s.command("sleep")
		if not next.ok: return next
	return {"ok":false,"error":"test_no_source_catch_in_year"}
