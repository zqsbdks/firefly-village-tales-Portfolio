extends SceneTree
## 无头矩阵，由 Windows 回归运行器选跑 clear_farm_window_lights。
## WINDOW_TIMES 与 WINDOW_ROW 为机器可读记录。每个字符对应一个时刻。

const Env := preload("res://tools/art/map_format/map_env.gd")
const World := preload("res://runtime/clear_world.gd")
const Village := preload("res://runtime/villagers.gd")
const Windows := preload("res://tools/art/map_format/window_lights.gd")
const FixedSession := preload("res://tests/support/deterministic_session.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
const START := [1110, 1110, 1074, 954]
const WEATHER := ["sun", "rain", "snow"]

var farm
var actors := {}
var village := Village.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): push_error("窗灯无头检查超时"); quit(1))
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	_check(village.configure().ok, "载入正式村民日程")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = FixedSession.new()
	farm.session.quiet = true
	farm.save_root = "user://window_audit/"
	root.add_child(farm)
	await process_frame
	_check(farm.start_new_game().get("ok", false), "正式农场开新档")
	farm.set_process(false)
	farm.set_physics_process(false)
	await process_frame

	var buildings := _collect()
	_check(buildings.size() >= 40, "正式世界外墙清单齐全")
	for i in SEASONS.size():
		var season: String = SEASONS[i]
		for id in farm.tile_maps:
			var map = farm.tile_maps[id]
			if not map.indoor and not bool(World.AREAS.get(id, {}).get("seasonless", false)):
				map.set_season(season)
		var houses := buildings.duplicate()
		var lamps := {}
		for id in buildings:
			var motion: Node = buildings[id].sprite.get_node_or_null("动静_房子细节")
			if motion == null: continue
			motion._check_season()
			var fixtures: Array = motion._lights.filter(func(l): return l.get("steady", false))
			if not fixtures.is_empty(): lamps[id] = {"node": motion, "fixtures": fixtures}
		_check(lamps.size() >= 2, "%s 餐馆和社务所的窗内吊灯已加载" % season)
		farm.state.season = season
		for level in 4:
			World.set_home_level(level)
			farm._sync_farmhouse()
			var farmhouse: Sprite2D = farm.farmhouse_nodes[0]
			var base := farmhouse.texture.resource_path.get_file().get_basename()
			_check(base == ("house_主角的家_旧" if level == 0 else "house_主角的家"), "%s 农舍等级 %d 外观" % [season, level])
			_check(farmhouse.find_children("动静_窗光_*", "", false, false).is_empty(), "人在屋外，农舍窗灯熄灭")
			houses["farm/home_%d" % level] = {"entries": [], "base": base}
		var times := range(890, 1561, 10)
		for extra in [START[i] - 1, START[i], 1229, 1259, 1319, 1379, 1439]:
			if not extra in times: times.append(extra)
		times.sort()
		print("WINDOW_TIMES|", season, "|", JSON.stringify(times))
		for weather: String in WEATHER:
			_scan(houses, lamps, season, i * 28 + 17, weather, times, START[i])
		if season == "autumn":
			_scan(houses, lamps, season, 80, "sun", times, START[i])
		_alignment(houses, season)
		await process_frame
	farm.queue_free()
	await process_frame
	print("Clear farm window lights: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _collect() -> Dictionary:
	var buildings := {}
	for id in farm.tile_maps:
		var map = farm.tile_maps[id]
		var ambience = map.get_node_or_null("动静")
		if ambience == null: continue
		ambience.window_lights.characters = func(): return actors
		var count := 0
		for sprite in map.get_node("摆设").get_children():
			if not sprite is Sprite2D or sprite.texture == null: continue
			var base: String = str(sprite.get_meta("spring_texture", sprite.texture.resource_path)).get_file().get_basename()
			if not (base.begins_with("house_") or base.begins_with("later_")): continue
			if base.begins_with("house_主角的家"): continue
			count += 1
			var entries: Array = ambience.window_lights.windows.filter(func(w): return w.glow.get_parent() == sprite)
			_check(entries.size() == Windows.panes().get(base, {}).size(), "%s/%s 窗格已从实际外墙加载" % [id, base])
			buildings["%s/%02d" % [id, count]] = {"entries": entries, "base": base, "sprite": sprite}
	return buildings


func _scan(houses: Dictionary, lamps: Dictionary, season: String, day: int, weather: String, times: Array, dusk: int) -> void:
	# 正常游戏同一天的天气固定，交叉覆盖时每种天气重新建当天日程。
	village = Village.new()
	_check(village.configure().ok, "载入 %s %s 的日程" % [season, weather])
	var holiday := Village.festival_on(season, (day - 1) % 28 + 1)
	var rows := {}
	for id in houses:
		rows[id] = {"home": "", "service": ""}
	Env.day = day
	Env.season = season
	Env.weather = weather
	for minute: int in times:
		Env.minute = minute
		var ctx := {"day": day, "season": season, "weather": weather, "minute": minute, "festival": holiday}
		var view := village.view(ctx)
		actors.clear()
		for actor: Dictionary in view.get("characters", []):
			actors[actor.id] = actor
		for id in farm.tile_maps:
			var ambience = farm.tile_maps[id].get_node_or_null("动静")
			if ambience != null: ambience.window_lights.update(3.0)
		for id in houses:
			var row: Dictionary = rows[id]
			var real := {"home": "-", "service": "-"}
			for w: Dictionary in houses[id].entries:
				var expected := _expected(w, ctx, dusk)
				var on: bool = w.glow.visible
				var valid := on == expected
				for spill: PointLight2D in w.spills:
					valid = valid and spill.visible == expected and (spill.energy > 0.0) == expected
				_check(valid, "%s %s %s day=%d %s minute=%d 应亮 %s" % [id, houses[id].base, w.kind, day, weather, minute, expected])
				real[w.kind] = ("1" if on else "0") if valid else "!"
			if lamps.has(id):
				var motion: Node = lamps[id].node
				var room := Windows._room_for(houses[id].base)
				var expected := _expected({"kind": "service", "room": room, "shop": Windows._shop_id(room)}, ctx, dusk)
				for fixture: Dictionary in lamps[id].fixtures:
					var on: bool = motion._light_on(fixture)
					_check(on == expected, "%s 窗内吊灯 day=%d %s minute=%d" % [houses[id].base, day, weather, minute])
					if on != expected: real.service = "!"
					elif real.service == "-": real.service = "1" if on else "0"
			if houses[id].entries.is_empty(): _check(true, "")
			for kind in real:
				row[kind] += real[kind]
	for id in houses:
		print("WINDOW_ROW|%s|%s|%s|%d|%s|%s|%s|%s" % [id, houses[id].base, season, day, weather, holiday, rows[id].home, rows[id].service])


func _expected(w: Dictionary, ctx: Dictionary, dusk: int) -> bool:
	var m: int = ctx.minute
	if m < dusk or m >= 1440: return false
	if w.kind == "home":
		if m >= w.out: return false
		for actor: Dictionary in actors.values():
			var assigned: bool = Village.person(actor.id).get("room", "") == w.room
			var indoors: bool = actor.area in [w.room, w.room + "_2f", w.room + "_3f"]
			if assigned and indoors and actor.available and not actor.walking:
				return true
		return false
	if w.room == "room_onsen_bath": return m < 1380
	var room := Village.room(w.room)
	var weekday: int = (int(ctx.day) - 1) % 7
	if (m < int(room.open) or m >= int(room.close) or weekday in room.closed_weekdays
			or (ctx.festival != "" and room.festival_locked)):
		return false
	if w.shop == "": return true
	var shop: Dictionary = Village.config().shops[w.shop]
	var hours: Dictionary = preload("res://runtime/economy_rules.gd").SHOPS[w.shop]
	return (ctx.festival == "" and weekday not in shop.closed_weekdays and m >= hours.open and m < hours.close
			and village.keeper_present(w.shop, ctx))


func _alignment(houses: Dictionary, season: String) -> void:
	for id in houses:
		for w: Dictionary in houses[id].entries:
			var glow: Sprite2D = w.glow
			var source := glow.get_parent() as Sprite2D
			var msg := "%s %s %s %s" % [id, w.base, season, w.kind]
			if glow.texture == null:
				_check(false, msg + " 遮罩未导入")
				continue
			var seasonal := "res://assets/map_world/%s/glow/%s.png" % [season, w.mask]
			if ResourceLoader.exists(seasonal):
				_check(glow.texture.resource_path == seasonal, msg + " 实际使用当季遮罩")
			var mask := Image.new()
			if mask.load_png_from_buffer(FileAccess.get_file_as_bytes(glow.texture.resource_path)) != OK:
				_check(false, msg + " 遮罩源图无法读取")
				continue
			var bounds := Rect2i()
			for p: Array in Windows.panes()[w.base][w.kind]:
				var pane := Rect2i(int(p[0]), int(p[1]), int(p[2] - p[0] + 1), int(p[3] - p[1] + 1))
				bounds = bounds.merge(pane)
				_check(mask.get_region(pane).get_used_rect().has_area(), msg + " 每处标注的窗格有有效像素")
			_check(glow.get_rect() == source.get_rect() and bounds.grow(3).encloses(mask.get_used_rect()), msg + " 对准外墙窗格")
