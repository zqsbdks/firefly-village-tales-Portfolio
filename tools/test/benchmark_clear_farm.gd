extends SceneTree
## Controlled capacity benchmark, not naturally earned progress. Fixture setup,
## ledger construction and reloads are outside timed command/day-end samples.
const Session = preload("res://runtime/game_session.gd")
const Farm = preload("res://core/farming_domain.gd")
const Config = preload("res://runtime/game_config.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const REPEATS = 5
var temp_root := "user://clear_farm_benchmark_%d" % OS.get_process_id()
var legal: Array[Vector2i] = []
var failures := 0

func ensure(result: Dictionary, context: String) -> bool:
	if result.get("ok", false): return true
	failures += 1
	push_error(context + ": " + str(result))
	return false

func new_session():
	var s = Session.new()
	ensure(s.configure_map("clear_farm"), "configure map")
	s.autosave_path = temp_root + "/auto.json"
	ensure(s.new_game(), "new game")
	return s

func fixture(count: int) -> String:
	var s = new_session()
	var original = s._snapshot()
	var farm = Farm.new()
	ensure(farm.configure_grid(Config.crops(), Config.fertilizers(), Map.grid_config(), int(original.farm.seed)), "configure benchmark farm")
	for i in count: ensure(farm.till(Map.plot_id(legal[i])), "fixture till")
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.farm = farm.snapshot()
	var candidate = s._ledger()
	ensure(candidate.load_json(JSON.stringify(doc)), "fixture ledger")
	s.ledger = candidate
	s.set_player_position(Map.SPAWN)
	var path = temp_root + "/fixture_%d.json" % count
	ensure(s.save_game(path), "fixture save")
	return path

func summary(samples: Array) -> Dictionary:
	var values = samples.duplicate()
	values.sort()
	return {"n": values.size(), "p50_ms": values[int(ceil(values.size() * 0.50)) - 1], "p95_ms": values[int(ceil(values.size() * 0.95)) - 1], "max_ms": values[-1]}

func measure(count: int) -> Dictionary:
	var path = fixture(count)
	var s = new_session()
	var commands: Array = []
	var sleeps: Array = []
	var saves: Array = []
	var loads: Array = []
	var views: Array = []
	for i in REPEATS:
		ensure(s.load_game(path), "command reset")
		s.set_player_position(Map.tile_center(legal[0]))
		var start = Time.get_ticks_usec()
		var result: Dictionary = s.command("till" if count == 0 else "water", {"plot_id": Map.plot_id(legal[0])})
		commands.append((Time.get_ticks_usec() - start) / 1000.0)
		ensure(result, "timed command")
		ensure(s.load_game(path), "sleep reset")
		s.set_player_position(Map.SPAWN)
		start = Time.get_ticks_usec()
		result = s.command("sleep")
		sleeps.append((Time.get_ticks_usec() - start) / 1000.0)
		ensure(result, "timed day end including autosave")
		ensure(s.load_game(path), "save reset")
		start = Time.get_ticks_usec()
		result = s.save_game(temp_root + "/measured.json")
		saves.append((Time.get_ticks_usec() - start) / 1000.0)
		ensure(result, "timed save")
		start = Time.get_ticks_usec()
		result = s.load_game(path)
		loads.append((Time.get_ticks_usec() - start) / 1000.0)
		ensure(result, "timed load")
		start = Time.get_ticks_usec()
		var snapshot = s.view()
		views.append((Time.get_ticks_usec() - start) / 1000.0)
		if snapshot.get("plots", []).size() != count:
			failures += 1
			push_error("benchmark cardinality mismatch")
	return {"plots": count, "file_bytes": FileAccess.get_file_as_bytes(path).size(), "command": "till" if count == 0 else "water", "command_latency": summary(commands), "day_end_with_autosave": summary(sleeps), "save": summary(saves), "load": summary(loads), "view_after_load": summary(views)}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	for y in 65:
		for x in 80:
			var tile := Vector2i(x, y)
			if Map.cultivable(tile) and Map.walkable(Map.tile_center(tile)): legal.append(tile)
	var counts: Array = [0, mini(100, legal.size()), mini(1000, legal.size()), legal.size()]
	var seen := {}
	var measurements: Array = []
	for count in counts:
		if seen.has(count): continue
		seen[count] = true
		var row = measure(count)
		measurements.append(row)
		print("BENCHMARK_ROW " + JSON.stringify(row))
	var report := {"engine": Engine.get_version_info().string, "platform": OS.get_name(), "repeats": REPEATS, "fixture": "Controlled sparse tilled-field fixture; not natural play. Setup and resets excluded. Day end includes atomic autosave. No graphical FPS claim.", "maximum_legal_plots": legal.size(), "measurements": measurements, "failures": failures}
	var result_file = FileAccess.open(temp_root + "/result.json", FileAccess.WRITE)
	if result_file != null:
		result_file.store_string(JSON.stringify(report, "  "))
		result_file.close()
	print("BENCHMARK_RESULT " + JSON.stringify(report))
	quit(1 if failures else 0)
