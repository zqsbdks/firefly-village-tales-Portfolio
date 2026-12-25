extends SceneTree
## 村民新形象展示录像（2026-11-11，美术会话）：开新档推到上午 10 点，在御岳村民聚着的地方走过去和 3 个人说话（对话头像），
## 让御岳上有专属道具动作的村民（最多 2 人）像剧情过场一样摆出来，进松原杂货店和 2 个人说话，打开手账的村民页，
## 再跳到秋 24 日百鬼夜行祭开场后，在会场和柏木纱穗（百鬼夜行表情重画过）等 3 个人说话。约 1 分钟，带声音。
## 录像：Godot_console --path . --position -6000,-6000 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/characters/record_npc_tour.gd
## 再用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 28 -c:a aac）。原片放 .test_runs/，不进仓库。只录不改玩法。

const TileMaps := preload("res://runtime/tile_maps.gd")
const Slicer := preload("res://tools/art/characters/slice_characters.gd")  ## PROPS：谁有专属道具动作、几个
const WALK := 4.5 * 16.0   # 每秒 4.5 格
const FESTIVAL_DAY := 56 + 24  # 秋 24 日 = 第 80 天

var farm
var astar := AStarGrid2D.new()
var path := PackedVector2Array()
var steps: Array = []
var hold := 0
var frames := 0
var talked: Dictionary = {}


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_npc_tour/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://record_npc_tour/"))  # 换天自动存档要用，没有这个目录推不过一天
	root.add_child(farm)
	await process_frame
	print("TOUR 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	_go("misake", _crowd_center("misake") + Vector2(0, 80))
	var talk := [[_approach], [_talk_near], [_hold.bind(105)], [_close]]
	steps = [[_hold.bind(60)]] + talk + talk + talk
	# 御岳上有专属道具动作的村民（2026-11-11 按新形象重画的 props.png）：走过去，像剧情过场那样一个个摆出来
	var shown := 0
	for c in farm.session.live_characters():
		var id := str(c.id).trim_prefix("npc.")
		if shown >= 2 or str(c.get("area", "")) != "misake" or not Slicer.PROPS.has(id): continue
		shown += 1
		steps += [[_approach_id.bind(str(c.id))], [_hold.bind(10)]]
		for k in Slicer.PROPS[id].size():
			steps += [[_prop.bind(str(c.id), k)], [_hold.bind(55)]]
		steps += [[_prop.bind(str(c.id), -1)], [_hold.bind(10)]]
	steps += [[_enter.bind("room_grocery")], [_hold.bind(40)]] + talk + talk
	steps += [[_menu.bind("social")], [_hold.bind(150)], [_close]]
	steps += [[_festival], [_hold.bind(70)], [_approach_id.bind("npc.kashiwagi_saho")], [_talk_id.bind("npc.kashiwagi_saho")], [_hold.bind(105)], [_close]]
	steps += talk + talk + [[_approach], [_hold.bind(60)]]
	process_frame.connect(_tick)


func _tick() -> void:
	frames += 1
	if hold > 0:
		hold -= 1
		return
	if not path.is_empty():
		_step_path()
		return
	if steps.is_empty():
		print("TOUR 录完，帧数 ", frames)
		quit()
		return
	var s: Array = steps.pop_front()
	(s[0] as Callable).call()


## 这张图上村民最多的地方（按村民位置的平均）。
func _crowd_center(area: String) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for c in farm.session.live_characters():
		if str(c.get("area", "")) == area:
			sum += Vector2(c.position[0], c.position[1])
			n += 1
	return sum / n if n > 0 else Vector2(TileMaps.facts(area).size) * 8.0


## 走到最近一个还没说过话的村民跟前（走路过去，录像里看得到村民）。
func _approach() -> void:
	var area: String = farm.session.current_area()
	var best := Vector2.INF
	for c in farm.session.live_characters():
		if talked.has(str(c.id)) or str(c.get("area", "")) != area: continue
		var p := Vector2(c.position[0], c.position[1])
		if best == Vector2.INF or p.distance_to(farm.player.position) < best.distance_to(farm.player.position):
			best = p
	if best != Vector2.INF:
		_walk_to(best + Vector2(0, 18))


func _enter(area: String) -> void:
	_go(area, _crowd_center(area) + Vector2(0, 40))


func _hold(n: int) -> void:
	hold = n


func _close() -> void:
	farm._close_modal()
	hold = 6


func _go(area: String, pos: Vector2) -> void:
	farm._close_modal()
	pos = _walkable_near(area, pos)
	farm.session._area = area
	farm.session.player_position = pos
	farm.player.position = pos
	farm._arrive({"ok": true})
	farm.story_check = false  # 换图后不演剧情（进御岳会演主线“初到惊蛰宫”，录像里没人点，过场会一直盖在画面上）
	farm._update_camera()
	_grid(area)


func _walkable_near(area: String, at: Vector2) -> Vector2:
	if TileMaps.walkable(area, at): return at
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := at + Vector2(dx, dy) * 16.0
				if TileMaps.walkable(area, p): return p
	return at


func _grid(map_id: String) -> void:
	var f: Dictionary = TileMaps.facts(map_id)
	var size: Vector2i = f.size
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in size.y:
		for x in size.x:
			astar.set_point_solid(Vector2i(x, y), f.blocked[y * size.x + x] == 1)


func _doors(area: String) -> Array:
	var out := []
	var pts: Dictionary = TileMaps.facts(area).get("points", {})
	for k in pts:
		if str(k).ends_with("门口"): out.append(pts[k])
	return out


func _door(area: String, i: int) -> Vector2:
	var d := _doors(area)
	return d[i] if i < d.size() else Vector2(TileMaps.facts(area).size) * 8.0


func _walk_to(target: Vector2) -> void:
	var from := Vector2i((farm.player.position / 16.0).floor())
	var to := Vector2i((target / 16.0).floor())
	if astar.is_point_solid(to):
		for r in range(1, 4):
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var c := to + Vector2i(dx, dy)
					if astar.region.has_point(c) and not astar.is_point_solid(c):
						to = c
		# 找不到就原地
	var cells := astar.get_id_path(from, to)
	path = PackedVector2Array()
	for c in cells.slice(0, 60):
		path.append((Vector2(c) + Vector2(0.5, 0.9)) * 16.0)


func _walk_around(n: int) -> void:
	var here := Vector2i((farm.player.position / 16.0).floor())
	var best := here
	for dx in [n, -n, 0]:
		for dy in [0, n / 2, -n / 2]:
			var c: Vector2i = here + Vector2i(dx, dy)
			if astar.region.has_point(c) and not astar.is_point_solid(c) and c != here:
				best = c
				break
		if best != here: break
	_walk_to((Vector2(best) + Vector2(0.5, 0.9)) * 16.0)


func _step_path() -> void:
	var budget := WALK / 30.0
	while budget > 0.0 and not path.is_empty():
		var d: Vector2 = path[0] - farm.player.position
		if d.length() <= budget:
			farm.player.position = path[0]
			budget -= d.length()
			path.remove_at(0)
		else:
			farm.player.position += d.normalized() * budget
			budget = 0.0
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()


## 走到指定村民跟前（不在这张图就不动）。
func _approach_id(id: String) -> void:
	for c in farm.session.live_characters():
		if str(c.id) == id and str(c.get("area", "")) == farm.session.current_area():
			_walk_to(Vector2(c.position[0], c.position[1]) + Vector2(30, 6))  # 站到旁边，别挡住人（摆道具动作时看得清）
			return
	print("TOUR 这张图上没有 ", id)


## 摆专属道具动作的第 k 格（-1 收回）：像剧情过场一样把人钉在原地（farm.story_actors），再设 prop。
func _prop(id: String, k: int) -> void:
	var node = farm.npc_nodes.get(id)
	if node == null: return
	if k >= 0:
		farm.story_actors[id] = node.position
		print("TOUR 道具动作 ", id, " 第 ", k + 1, " 格")
	else:
		farm.story_actors.erase(id)
	farm.story_pose(id, -1, k)


## 和指定村民说话；他不在这张图上就找最近的。
func _talk_id(id: String) -> void:
	for c in farm.session.live_characters():
		if str(c.id) == id and str(c.get("area", "")) == farm.session.current_area():
			talked[id] = true
			var at := Vector2(c.position[0], c.position[1])
			for off in [Vector2(0, 14), Vector2(14, 0), Vector2(-14, 0), Vector2(0, -14)]:
				if TileMaps.walkable(farm.session.current_area(), at + off):
					farm.player.position = at + off
					break
			farm.session.set_player_position(farm.player.position)
			farm._update_camera()
			farm._talk(id)
			print("TOUR 说话 ", id)
			return
	_talk_near()


## 和身边最近、还没说过话的村民说话：站到他跟前，开对话窗（头像按当天穿的版本取）。
func _talk_near() -> void:
	var area: String = farm.session.current_area()
	var best := ""
	var bd := INF
	for c in farm.session.live_characters():
		var id := str(c.id)
		if talked.has(id) or str(c.get("area", "")) != area: continue
		var p := Vector2(c.position[0], c.position[1])
		var d := p.distance_to(farm.player.position)
		if d < bd:
			bd = d
			best = id
	if best == "":
		print("TOUR 附近没有村民")
		return
	talked[best] = true
	var node = farm.npc_nodes.get(best)
	var at: Vector2 = node.position if node != null else farm.player.position
	for off in [Vector2(0, 14), Vector2(14, 0), Vector2(-14, 0), Vector2(0, -14)]:
		if TileMaps.walkable(area, at + off):
			farm.player.position = at + off
			break
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()
	farm._talk(best)
	print("TOUR 说话 ", best)


func _menu(page: String) -> void:
	farm._close_modal()
	farm.show_menu(page)


## 跳到百鬼夜行祭当天开场后，走进会场。
func _festival() -> void:
	farm._close_modal()
	while int(farm.session.view().day) < FESTIVAL_DAY:
		var r: Dictionary = farm.session.advance_time(1200.0, false)
		if not r.get("ok", false):
			print("TOUR 推日子失败 ", r.get("error", ""))
			break
	var fest: Dictionary = farm.session.festival_status()
	var start := int(fest.get("from", 1080))
	var minute := int(farm.session.view().get("minute", 360))
	if minute < start + 20: farm.session.advance_time(float(start + 20 - minute), false)
	farm._sync_view()
	fest = farm.session.festival_status()
	var area := str(fest.get("area", "shop_street"))
	print("TOUR 节日 ", fest.get("name", ""), " 在 ", area, " 第 ", farm.session.view().day, " 天 ", farm.session.view().minute)
	var at := Vector2(TileMaps.facts(area).size) * 8.0
	for c in farm.session.live_characters():
		if str(c.get("area", "")) == area:
			at = Vector2(c.position[0], c.position[1]) + Vector2(0, 40)
			break
	_go(area, at)
	farm._sync_view()
