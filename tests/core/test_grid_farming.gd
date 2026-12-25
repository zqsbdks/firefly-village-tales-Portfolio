extends SceneTree
const Farm = preload("res://core/farming_domain.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
var checks = 0
var failures = 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", label)

func crops() -> Dictionary:
	return {"turnip": {"seed_item":"turnip_seed", "product":"turnip", "mutant":"mutant_turnip", "seasons":["spring"], "stage_days":[1,1,2], "regrow_days":0, "yield":1}, "corn": {"seed_item":"corn_seed", "product":"corn", "seasons":["summer","autumn"], "stage_days":[1,1,1], "regrow_days":2, "yield":1}}

func fertilizers() -> Dictionary:
	return {"none":{"quality":[1,0,0,0],"bonus_chance":0,"mutation_chance":0}, "strange":{"quality":[1,0,0,0],"bonus_chance":0,"mutation_chance":1}}

func fresh(season: String = "spring"):
	var farm = Farm.new()
	check(farm.configure_grid(crops(), fertilizers(), Map.grid_config(), 2401, season).ok, "configure grid")
	return farm

func _init() -> void:
	# 2026-11-03 地图上不再有开局障碍物（运行时为空）；清障与可耕规则用旧分布检验。
	check(Map.objects().is_empty(), "the live farm has no starting obstacles")
	Map.use_legacy_objects(true)
	var object_map = Map.objects()
	check(object_map.size() > 0, "legacy obstacle layout still populates for rule checks")
	for tile in object_map:
		check(not Map.cultivable(tile), "all objects prohibit cultivation " + str(tile))
	var exposed = Map.objects()
	exposed.clear()
	check(Map.objects().size() == object_map.size(), "object table is defensive")
	check(Map.walkable(Map.SPAWN) and Map.near_home(Map.SPAWN), "spawn walks and reaches home")
	check(not Map.walkable(Vector2(NAN, 0)) and not Map.near_water(Vector2(INF, 0)), "nonfinite positions rejected")
	check(not Map.near_home(Vector2(600, 400)) and not Map.near_water(Map.SPAWN), "distant context rejected")
	var all_ids: Array = []
	var blocked_id = ""
	var refill_positions = 0
	for y in Map.HEIGHT:
		for x in Map.WIDTH:
			var tile = Vector2i(x, y)
			var id = Map.plot_id(tile)
			var center = Map.tile_center(tile)
			check(Map.tile_from_id(id) == tile, "canonical tile roundtrip")
			if Map.near_water(center): refill_positions += 1
			if Map.cultivable(tile): all_ids.append(id)
			elif blocked_id == "": blocked_id = id
	check(all_ids.size() > 1000, "large freely cultivable subset, not 24 fixed plots")
	check(refill_positions > 0, "water can be reached from walkable shore")
	# 2026-11-06 正式农场灰盒：自己家、旧温室的墙、池塘、水井都不能耕（路能耕，和星露谷一样）。
	check(not Map.cultivable(Vector2i(44,12)) and not Map.cultivable(Vector2i(12,9)), "home and the greenhouse wall forbidden")
	check(not Map.cultivable(Vector2i(14,61)) and not Map.cultivable(Vector2i(37,19)), "pond and the well forbidden")
	var grid = Map.grid_config()
	var fingerprint = Map.fingerprint()
	grid.blocked_rows[0] = "0".repeat(Map.WIDTH)
	check(Map.fingerprint() == fingerprint and Map.grid_config().blocked_rows[0] != grid.blocked_rows[0], "grid descriptor is defensive")
	var farm = fresh()
	check(farm.snapshot().version == 2 and farm.snapshot().plots.is_empty(), "new grid snapshot is empty and versioned")
	var first: String = all_ids[0]
	var last: String = all_ids[-1]
	check(farm.stage(first) == "empty", "unallocated legal cell is empty")
	var before = farm.snapshot()
	for invalid in ["", "plot_01", "other:tile:1:1", "clear_farm:tile:-1:2", "clear_farm:tile:96:0", "clear_farm:tile:1:80", "clear_farm:tile:01:2", "clear_farm:tile:+1:2", "clear_farm:tile:1::2", "clear_farm:tile:1:2:", blocked_id]:
		check(not farm.till(invalid).ok and farm.snapshot() == before, "invalid/blocked till is atomic: " + invalid)
		check(Map.tile_from_id(invalid) == Vector2i(-1,-1) or invalid == blocked_id, "invalid ID has no map coordinate")
	check(not farm.sow(first, "turnip").ok and not farm.water(first).ok and farm.snapshot() == before, "other actions never create soil")
	check(farm.till(first).ok and farm.till(last).ok and farm.snapshot().plots.size() == 2, "distant arbitrary cells allocate sparsely")
	before = farm.snapshot()
	check(not farm.till(first).ok and farm.snapshot() == before, "repeated till leaves state unchanged")
	check(farm.sow(first, "turnip").ok and farm.fertilize(first, "strange").ok, "real crop and fertilizer rules")
	for day in range(1,5):
		check(farm.water(first).ok and farm.settle_day(day, "spring").ok, "water and day settlement")
		check(farm.stage(first) == ["seedling", "half_mature", "half_mature", "harvest"][day-1], "four growth stages")
	check(not farm.snapshot().plots.has(last), "three empty nights release sparse record")
	var saved = JSON.parse_string(JSON.stringify(farm.snapshot()))
	var restored = fresh()
	check(restored.load_snapshot(saved).ok and restored.snapshot() == farm.snapshot(), "sparse JSON roundtrip")
	var harvest = farm.harvest(first)
	check(harvest.ok and harvest.mutated and harvest.quantity == 1 and harvest.quality == 3, "real harvest keeps mutation semantics")
	check(restored.harvest(first) == harvest, "save reload never rerolls harvest")
	check(farm.restore_soil(first).ok and farm.snapshot().plots.is_empty(), "restoring soil removes record")
	check(farm.snapshot().config_hash == before.config_hash and Map.fingerprint() == fingerprint, "tilling never changes rule fingerprint")
	var guard = fresh()
	check(guard.load_snapshot(saved).ok, "load guard fixture")
	var unchanged = guard.snapshot()
	for invalid in ["clear_farm:tile:01:2", "clear_farm:tile:-1:2", "clear_farm:tile:80:0", "other:tile:1:2", blocked_id]:
		var bad = saved.duplicate(true)
		bad.plots[invalid] = bad.plots[first].duplicate(true)
		check(not guard.load_snapshot(bad).ok and guard.snapshot() == unchanged, "save rejects unauthorized grid cell")
	var bad = saved.duplicate(true)
	bad.plots[first] = Farm._empty_plot()
	check(not guard.load_snapshot(bad).ok and guard.snapshot() == unchanged, "sparse snapshot forbids fake empty records")
	for version in [1,3]:
		bad = saved.duplicate(true); bad.version = version
		check(not guard.load_snapshot(bad).ok and guard.snapshot() == unchanged, "grid version is explicit")
	for field in ["watered", "growth", "crop", "fertilizer"]:
		bad = saved.duplicate(true); bad.plots[first][field] = []
		check(not guard.load_snapshot(bad).ok and guard.snapshot() == unchanged, "malformed cell is atomic")
	var malformed_grids: Array = []
	bad = Map.grid_config(); bad.width = 80.5; malformed_grids.append(bad)
	bad = Map.grid_config(); bad.height = 1001; malformed_grids.append(bad)
	bad = Map.grid_config(); bad.blocked_rows[0] = "0"; malformed_grids.append(bad)
	bad = Map.grid_config(); bad.blocked_rows[0] = "x".repeat(80); malformed_grids.append(bad)
	bad = Map.grid_config(); bad.map_id = "clear:farm"; malformed_grids.append(bad)
	bad = Map.grid_config(); bad.extra = true; malformed_grids.append(bad)
	for malformed in malformed_grids:
		check(not guard.configure_grid(crops(), fertilizers(), malformed, 1).ok and guard.snapshot() == unchanged, "grid configuration rejects atomically")
	var changed_grid = Map.grid_config()
	var changed_tile = Map.tile_from_id(first)
	var changed_row: String = changed_grid.blocked_rows[changed_tile.y]
	changed_grid.blocked_rows[changed_tile.y] = changed_row.substr(0, changed_tile.x) + "1" + changed_row.substr(changed_tile.x + 1)
	var changed = Farm.new()
	check(changed.configure_grid(crops(), fertilizers(), changed_grid, 2401).ok and not changed.till(first).ok, "warm cache revalidates changed terrain")
	check(not changed.load_snapshot(saved).ok, "changed terrain rejects prior configuration fingerprint")
	check(guard.snapshot() == unchanged and guard.stage(first) == "harvest", "new compiled grid does not mutate existing farm")
	changed_grid.blocked_rows.clear()
	check(not changed.till(first).ok, "caller cannot mutate compiled terrain after configure")
	var original_again = fresh()
	check(original_again.till(first).ok, "cache switching restores original trusted rules")
	var summer = fresh("summer")
	check(summer.till(first).ok and summer.sow(first, "corn").ok, "summer grid crop")
	check(summer.settle_day(1,"autumn",true).ok and summer.stage(first) == "seedling", "valid cross-season growth")
	check(summer.settle_day(2,"winter",true).ok and summer.stage(first) == "withered", "wrong-season crop withers")
	check(summer.clear_withered(first).ok and summer.snapshot().plots[first].tilled, "clearing wither keeps soil")
	var fixed = Farm.new()
	check(fixed.configure(crops(), fertilizers(), {"a":{"cultivable":true}, "b":{"cultivable":false}}, 2401).ok, "fixed mode remains available")
	check(fixed.snapshot().version == 1 and fixed.snapshot().plots.size() == 2, "fixed mode retains v1 full shape")
	check(not fixed.load_snapshot(saved).ok and not guard.load_snapshot(fixed.snapshot()).ok, "fixed and grid snapshots cannot cross-load")
	# Largest legal cultivation set has no artificial 24/100/1000 plot ceiling.
	var full = fresh()
	var start = Time.get_ticks_usec()
	for id in all_ids: check(full.till(id).ok and full.sow(id, "turnip").ok, "all allowed cells can be cultivated")
	var full_snapshot = full.snapshot()
	check(full_snapshot.plots.size() == all_ids.size(), "all allowed cells persisted")
	var full_restore = fresh()
	check(full_restore.load_snapshot(JSON.parse_string(JSON.stringify(full_snapshot))).ok, "maximum cultivation roundtrip")
	check(full_restore.settle_day(1,"spring",true).ok, "maximum cultivation day settlement")
	print("GRID_CAPACITY cells=", all_ids.size(), " objects=", object_map.size(), " snapshot_chars=", JSON.stringify(full_snapshot).length(), " core_elapsed_ms=", (Time.get_ticks_usec()-start)/1000.0)
	print("grid_farming: ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)
