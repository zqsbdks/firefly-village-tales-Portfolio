extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 2026-11-09 审查第 3、8 条：修复前先用同一组断言复现，再保留作回归。
const Arena = preload("res://core/battle_arena.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const Config = preload("res://runtime/game_config.gd")

func _initialize() -> void:
	run_reports.call_deferred()

func run_reports() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	var s = new_session()
	var water_before = s._quantity("water")
	# 真实浇水消耗水量，不直接篡改水库存。
	var candidates: Array[Vector2i] = []
	for y in 80:
		for x in 96:
			var t = Vector2i(x, y)
			if Map.cultivable(t) and Map.walkable(Map.tile_center(t)): candidates.append(t)
	for tile in candidates:
		if Map.reserved(tile): continue
		var plot = at(s, tile)
		if not s.command("till", {"plot_id": plot}).get("ok", false): continue
		run(s, "water", {"plot_id": plot})
		break
	check(s._quantity("water") < water_before, "复现准备：实际浇水消耗水量")
	var lake = ""
	for id in World.FISHING_POOLS:
		if id != World.FARM and not World.FISHING_POOLS[id].is_empty():
			lake = id
			break
	check(lake != "", "存在农场外水域")
	var site = str(World.FISHING_POOLS[lake].values()[0])
	var shore = World.fishing_shore(lake, site)
	check(shore.x >= 0, "找到农场外的合法岸边")
	goto(s, lake, shore)
	var filled = s.command("refill")
	print("审查3：地图=%s，岸边=%s，补水=%s" % [lake, shore, filled])
	check(filled.get("ok", false), "农场外岸边应能补水：" + str(filled))
	check(s._quantity("water") == water_before, "补水恢复水壶容量")
	var dry = Vector2(-1, -1)
	for y in range(8, int(World.size(lake).y), 16):
		for x in range(8, int(World.size(lake).x), 16):
			var p = Vector2(x, y)
			if World.walkable(lake, p) and World._water_near(lake, p, Vector2.ZERO) == "": dry = p; break
		if dry.x >= 0: break
	check(dry.x >= 0, "找到离水的合法陆地")
	goto(s, lake, dry)
	check(s.command("refill").get("error") == "water_out_of_reach", "离水仍拒绝补水")
	var a = {"id":"small", "element":"甲", "stats":{"血量":120.0,"攻击":24.0,"防御":24.0,"耐久":26.0,"速度":8.0,"敏捷":8.0}, "affection":0,"passive":"none","skills":[],"size":0.4}
	var b = a.duplicate(true); b.id = "large"; b.size = 2.0
	for scale in [1.25, 0.4]:
		var opts = Config.arena(); opts.same_size_scale = scale
		var arena = Arena.new()
		check(arena.configure(a, b, opts, 7).get("ok", false), "合法极端体型配置")
		var snap = arena.snapshot()
		print("审查8：目标=%s，显示=%s，战术=%s" % [scale, snap.actors[0].size, Tactics.size_of(snap.actors[0])])
		check(is_equal_approx(Tactics.size_of(snap.actors[0]), snap.actors[0].size), "归一化体型与战术读数一致")
	print("REPORT RUNTIME FIXES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
