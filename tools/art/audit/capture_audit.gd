extends SceneTree
## 美术全面检查截图（2026-11-11，美术会话）：先截标题，开新档推到上午 10 点，逐张地图传送过去截图——
## 户外每张图一张全图、两处近景（地图中间、离中间最远的门口），室内每间一张；再截冬天和夜里几张、手账各页、商店、钓鱼、翻石头近景、矿洞。
## 只截图不改玩法。用法（窗口放到屏幕外）：
##   Godot_console --path . --resolution 1920x1080 --position -6000,-6000 --script res://tools/art/audit/capture_audit.gd -- out=<目录> [only=<地图名前缀>] [skip_maps]
## 原图放 .test_runs/（不进仓库），挑出来的放 reports/art_audit_20261111/shots/。

const TileMaps := preload("res://runtime/tile_maps.gd")
const World := preload("res://runtime/clear_world.gd")
const Map := preload("res://runtime/clear_farm_map.gd")

var farm
var out_dir := "res://.test_runs/art_audit/"
var only := ""
var skip_maps := false
var jobs: Array = []   # [名字, Callable]
var wait := 0
var current := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("only="): only = a.substr(5)
		elif a == "skip_maps": skip_maps = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	# 项目设置里窗口尺寸覆盖成 1280×720，--resolution 不起作用；美术标准按 1080p 看（一格 64 屏幕像素），这里直接设窗口。
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://art_audit/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)  # 游戏读设置后会改回窗口尺寸，加载完再设一次
	for i in 10: await process_frame
	_shot_now("000_标题")
	print("AUDIT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	_plan()
	print("AUDIT 共 ", jobs.size(), " 张")
	process_frame.connect(_tick)


func _plan() -> void:
	var n := 0
	if not skip_maps:
		var ids: Array = TileMaps.MAPS.keys()
		ids.sort()
		for id in ids:
			if id == "interior_demo" or not World.AREAS.has(id): continue
			if only != "" and not str(id).begins_with(only): continue
			var interior: bool = World.AREAS[id].get("interior", false)
			n += 1
			var tag := "%03d_%s" % [n, id]
			if interior:
				jobs.append([tag, _go.bind(id, _center(id), false)])
				continue
			jobs.append([tag + "_全图", _go.bind(id, _center(id), true)])
			jobs.append([tag + "_中间", _go.bind(id, _center(id), false)])
			var door := _far_door(id)
			if door != Vector2.INF: jobs.append([tag + "_门口", _go.bind(id, door, false)])
		if only == "":
			jobs.append(["300_家_室内", _go.bind("home", Vector2(8, 6) * 16.0, false)])
			for id in ["farm", "shop_street", "misake", "cicada_forest"]:
				jobs.append(["310_%s_冬天" % id, _winter.bind(id)])
			jobs.append(["320_商店街_夜里", _night.bind("shop_street")])
	if only == "":
		var pages := ["bag", "skills", "social", "codex", "craft", "collection", "achievements", "calendar", "map", "settings"]
		for i in pages.size():
			jobs.append(["4%02d_手账_%s" % [i, pages[i]], _menu.bind(pages[i])])
		jobs.append(["420_商店_杂货店", _shop.bind("mira_grocery")])
		jobs.append(["421_商店_斗虫用品店", _shop.bind("ahu_insect_shop")])
		jobs.append(["430_钓鱼", _fish])
		jobs.append(["431_钓鱼_过一会", func(): pass])
		jobs.append(["440_翻石头近景", _investigate.bind("stone")])
		jobs.append(["441_翻草丛近景", _investigate.bind("bush")])
		jobs.append(["450_矿洞", _mine])


func _tick() -> void:
	if wait > 0:
		wait -= 1
		if wait == 0:
			_shot_now(current)
		return
	if jobs.is_empty():
		print("AUDIT 截完")
		quit()
		return
	var job: Array = jobs.pop_front()
	current = job[0]
	(job[1] as Callable).call()
	wait = 14


func _shot_now(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("AUDIT 截图 ", name, " 在 ", farm.session.current_area() if farm.session.ledger != null else "-", " ", farm.player.position)


## 离地图中心最近的能走格。
func _center(id: String) -> Vector2:
	var f: Dictionary = TileMaps.facts(id)
	var size: Vector2i = f.size
	return _walkable_near(id, Vector2(size) * 8.0)


func _walkable_near(id: String, at: Vector2) -> Vector2:
	var f: Dictionary = TileMaps.facts(id)
	var size: Vector2i = f.size
	var best := at
	var bd := INF
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var p := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			var d := p.distance_squared_to(at)
			if d < bd:
				bd = d
				best = p
	return best


## 离中心最远的“××门口”点位（看房子、门前），没有返回 INF。
func _far_door(id: String) -> Vector2:
	var pts: Dictionary = TileMaps.facts(id).get("points", {})
	var c := _center(id)
	var best := Vector2.INF
	var bd := -1.0
	for k in pts:
		if not str(k).ends_with("门口"): continue
		var p: Vector2 = pts[k]
		if p.distance_to(c) > bd:
			bd = p.distance_to(c)
			best = p
	return best if best == Vector2.INF else _walkable_near(id, best)


func _go(id: String, pos: Vector2, overview: bool) -> void:
	farm._close_modal()
	farm.session._area = id
	farm.session.player_position = pos
	farm.player.position = pos
	farm.overview = overview
	farm._arrive({"ok": true})
	farm._update_camera()


func _winter(id: String) -> void:
	_go(id, _center(id), false)
	if farm.tile_maps.has(id) and farm.tile_maps[id].has_method("set_season"):
		farm.tile_maps[id].set_season("winter")


func _night(id: String) -> void:
	for m in farm.tile_maps:
		if farm.tile_maps[m].has_method("set_season"): farm.tile_maps[m].set_season("spring")
	_go(id, _center(id), false)
	farm.session.advance_time(660.0)
	farm._sync_view()


func _menu(page: String) -> void:
	farm._close_modal()
	farm.show_menu(page)


func _shop(id: String) -> void:
	farm._close_modal()
	farm.show_shop(id); farm.finish_rows()


func _fish() -> void:
	farm._close_modal()
	var f: Dictionary = TileMaps.facts("farm")
	var size: Vector2i = f.size
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			_go("farm", pos, false)
			if farm._water_direction() == Vector2.ZERO: continue
			if World.fishing_site_near("farm", pos, farm._water_direction()) == "": continue
			print("AUDIT 钓鱼 ", farm.start_fishing())
			return


func _investigate(kind: String) -> void:
	if is_instance_valid(farm.investigate_view): farm.investigate_view.free()  # 上一个近景不关，investigate() 会直接返回
	farm._close_modal()
	var ids: Array = Map.STONE_SPOTS.keys() if kind == "stone" else Map.BUSH_SPOTS.keys()
	for id in ids:
		var a: String = Map.stone_area(id) if kind == "stone" else Map.bush_area(id)
		var p: Vector2 = Map.stone_spot(id) if kind == "stone" else Map.bush_spot(id)
		_go(a, _walkable_near(a, p), false)
		farm.investigate(kind, id)
		return


func _mine() -> void:
	if is_instance_valid(farm.investigate_view): farm.investigate_view.queue_free()
	farm._close_modal()
	farm._enter_mine(1)
