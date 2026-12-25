extends SceneTree
## 玩家体验试玩（2026-11-11，玩家体验会话）：像新玩家一样从标题画面开新档，玩第 1 年春天前 7 天。
## 第 1 天：建人物、开场动画和开场剧情、看引导便签、开垦播种浇水、去流萤商店街和村民说话、进杂货店买种子、
## 回农场池塘钓鱼、草地捉虫、出货、进屋、翻手账（背包、设置）、上床睡觉存档；第 2～7 天：看结算、浇水、收菜出货、
## 看信、送礼、钓鱼、捉虫，按时睡觉。移动、用工具、互动、钓鱼拉扯都按真实键位注入按键事件（WASD、C、X、E、数字键），
## 窗口里的按钮按文字找到再按（等于鼠标点）。等店开门之类的空档直接快进时间，字幕里写明。
## 每一步截一张图、记一行日志（out 目录的 steps.json、steps.srt），引导便签和底部提示一出现也截图。
## 录像：Godot_console --path . --resolution 1280x720 --position -6000,-6000 --fixed-fps 30 --write-movie <out>/play.avi
##        --script res://tools/qa/play_experience/play_first_week.gd -- out=<目录> days=7
## 只截图：去掉 --write-movie（--fixed-fps 30 仍要带，跑得比实时快）。原片和截图放 .test_runs/，挑出来的证据放 reports/。

const TileMaps := preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Loc = preload("res://runtime/localization.gd")

const FPS := 30.0
const MOVE_KEYS := {"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D}
const SLOT_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]

var farm
var out_dir := "res://.test_runs/play_experience/run/"
var days := 7
var mode := "week"             # week：连玩几天；compare：约 1 分钟的界面对比片段
var frames := 0
var steps: Array = []          # {frame, day, time, step, shot}
var captions: Array = []       # [frame, 文字]
var shot_count := 0
var held := {}                 # 驱动按着的键
var astar := AStarGrid2D.new()
var grid_area := ""
var last_tip := ""
var last_message := ""
var plots_rows: Array = []     # 开垦的格子
var stand_row := 0
var stopped_at_battle := false
var problems: Array = []       # 驱动自己发现的卡点（走不到、按了没反应……）


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("days="): days = int(a.substr(5))
		elif a.begins_with("mode="): mode = a.substr(5)
	if not out_dir.ends_with("/"): out_dir += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	var save_dir := "user://play_experience/%s/" % ProjectSettings.globalize_path(out_dir).md5_text()
	_wipe(save_dir)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = save_dir
	root.add_child(farm)
	process_frame.connect(_watch)
	await _wait(1.0)
	await _play()
	_write_logs()
	print("PX 结束，帧数 ", frames, "，截图 ", shot_count, "，卡点 ", problems.size())
	quit(1 if stopped_at_battle else 0)


func _wipe(dir: String) -> void:
	var abs := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs): return
	for f in DirAccess.get_files_at(abs): DirAccess.remove_absolute(abs.path_join(f))
	for d in DirAccess.get_directories_at(abs): _wipe(dir.path_join(d))


## 每帧：窗口在屏幕外不在前台时游戏会当成失焦暂停，这里一直当作有焦点；引导便签、底部提示一变就截图。
func _watch() -> void:
	frames += 1
	if farm == null: return
	farm.focused = true
	if frames > FPS * 60 * 40:
		print("PX 超时")
		_write_logs()
		quit()
	var tip: String = str(farm.guide.current)
	if tip != last_tip:
		last_tip = tip
		if tip != "": _later_shot("便签_" + tip)
	var msg: String = str(farm.message) if farm.message_time > 0 else ""
	if msg != last_message:
		last_message = msg
		if msg != "": print("PX 提示 ", _clock(), " ", msg)


var _pending_shot := ""
func _later_shot(name: String) -> void:
	_pending_shot = name
	create_timer(0.4).timeout.connect(func():
		if _pending_shot != "": shot(_pending_shot)
		_pending_shot = "")


# ---------- 基础动作 ----------

func _wait(seconds: float) -> void:
	for i in maxi(1, int(seconds * FPS)): await process_frame


func _clock() -> String:
	if farm == null or not farm.started: return "开局前"
	var m := int(farm.state.get("minute", 360))
	return "第%d天 %02d:%02d" % [int(farm.state.get("day", 1)), m / 60, m % 60]


func caption(text: String) -> void:
	captions.append([frames, text])
	print("PX 步骤 ", _clock(), " ", text)


func shot(name: String) -> String:
	shot_count += 1
	var file := "%03d_%s.png" % [shot_count, name]
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir + file))
	steps.append({"frame": frames, "time": _clock(), "step": name, "shot": file,
		"tip": str(farm.guide.current) if farm != null else "", "message": str(farm.message) if farm != null and farm.message_time > 0 else "",
		"modal": str(farm.modal_kind) if farm != null and is_instance_valid(farm.modal) else "", "area": str(farm.area) if farm != null else ""})
	return file


func problem(text: String) -> void:
	problems.append("%s %s" % [_clock(), text])
	print("PX 卡点 ", _clock(), " ", text)


func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	if down: held[code] = true
	else: held.erase(code)


func tap(code: int, hold_frames := 2) -> void:
	_key(code, true)
	for i in hold_frames: await process_frame
	_key(code, false)
	await process_frame
	await process_frame


func release_all() -> void:
	for code in held.keys(): _key(code, false)
	await process_frame


## 窗口里按文字找按钮按下（等于鼠标点），找不到返回 false。
func press(text: String) -> bool:
	var b := _find_button(farm.canvas, text)
	if b == null:
		problem("找不到按钮“%s”" % text)
		return false
	b.pressed.emit()
	await _wait(0.6)
	return true


## 按节点名找按钮按下（标题画面书签、建人物页这类没有字的按钮）。
func press_node(node_name: String) -> bool:
	var b = farm.canvas.find_child(node_name, true, false)
	if b == null or not b is BaseButton:
		problem("找不到按钮 " + node_name)
		return false
	b.pressed.emit()
	await _wait(0.6)
	return true


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.is_visible_in_tree() and not node.disabled and text in str(node.text): return node
	for c in node.get_children():
		var b := _find_button(c, text)
		if b != null: return b
	return null


func select_item(id: String) -> bool:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] != null and str(slots[i].id) == id:
			# 不在当前这一行：按 Tab 换行（真按键），再按数字键
			var tries := 0
			while int(farm.hotbar_row) != i / 12 and tries < 4:
				await tap(KEY_TAB)
				tries += 1
			await tap(SLOT_KEYS[i % 12])
			return true
	problem("背包里没有 " + id)
	return false


func _story_open() -> bool:
	return is_instance_valid(farm.story_view) and not farm.story_view.is_queued_for_deletion()


## 剧情、结算窗口、黑幕：剧情一句约 1.6 秒（读得完），结算窗口看 2 秒再关。
func settle(max_seconds := 90.0) -> void:
	var t := 0.0
	var story_shot := false
	while t < max_seconds:
		if _story_open():
			if not story_shot:
				await _wait(1.0)
				if not _story_open(): continue
				shot("剧情_" + str(farm.story_view.event_id))
				story_shot = true
			if farm.story_view.waiting_choice:
				await _wait(1.2)
				shot("剧情选项")
				if _story_open(): farm.story_view.choose(0)
			else:
				farm.story_view.advance()  # 先出完整句
				await _wait(0.4)
				if _story_open(): farm.story_view.advance()  # 再翻下一句
			await _wait(1.2)
			t += 1.6
			continue
		if is_instance_valid(farm.day_curtain) and not farm.day_curtain.is_queued_for_deletion():
			await _wait(0.3)
			t += 0.3
			continue
		if is_instance_valid(farm.modal) and farm.modal_kind == "insect_look":
			await _wait(2.0)
			shot("窗口_虫子画风")
			farm.set_insect_look("real")
			await _wait(0.5)
			t += 2.5
			continue
		if is_instance_valid(farm.modal) and farm.modal_kind in ["day_report", "confirm", "letter", "message", "diary", "lore", "chronicle", "weather", "board", "grandparents", "fortune"]:
			await _wait(2.0)
			shot("窗口_" + str(farm.modal_kind))
			farm._close_modal()
			await _wait(0.5)
			t += 2.5
			continue
		break


# ---------- 走路 ----------

func _build_grid() -> void:
	grid_area = str(farm.area)
	var size := Vector2i((farm._world_size() / 16.0).ceil())
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in size.y:
		for x in size.x:
			astar.set_point_solid(Vector2i(x, y), not farm._walkable((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0))


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i((pos / 16.0).floor())


func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0


func _nearest_open(c: Vector2i) -> Vector2i:
	if astar.region.has_point(c) and not astar.is_point_solid(c): return c
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if astar.region.has_point(n) and not astar.is_point_solid(n): return n
	return c


## 按住方向键走到格子中心（会斜着走）；卡住 1.5 秒算卡点，直接放到下一个路点。
func walk_to(c: Vector2i) -> bool:
	if grid_area != str(farm.area): _build_grid()
	var from := _nearest_open(cell_of(farm.player.position))
	var to := _nearest_open(c)
	var cells := astar.get_id_path(from, to)
	if cells.is_empty():
		problem("走不到 %s → %s（%s）" % [from, to, farm.area])
		return false
	for cell in cells.slice(1):
		var wp := center(cell)
		var best := INF
		var still := 0
		while true:
			var d: Vector2 = wp - farm.player.position
			if absf(d.x) <= 4.0 and absf(d.y) <= 4.0: break
			_set_dir(d)
			await process_frame
			if (farm.is_paused() and not is_instance_valid(farm.story_view)) or (is_instance_valid(farm.modal) and farm.modal_kind in ["insect_look", "diary", "letter", "message", "lore", "grandparents"]):
				await release_all()
				await settle()
			var left := d.length()
			if left < best - 0.5:
				best = left
				still = 0
			else:
				still += 1
			if still > 45:
				problem("卡住了，在 %s 走不到 %s（%s）" % [cell_of(farm.player.position), cell, farm.area])
				farm.player.position = wp
				farm.session.set_player_position(wp)
				break
			if str(farm.area) != grid_area: break
		if str(farm.area) != grid_area: break
	await release_all()
	if str(farm.area) == grid_area:
		farm.player.position = center(to)
		farm.session.set_player_position(farm.player.position)
	return true


func _set_dir(d: Vector2) -> void:
	var want := {"right": d.x > 2.0, "left": d.x < -2.0, "down": d.y > 2.0, "up": d.y < -2.0}
	for k in want:
		var code: int = MOVE_KEYS[k]
		# 别的程序抢走焦点时游戏会清空按着的键，所以看游戏自己的 held_keys，丢了就再按一次
		if want[k] and not farm.held_keys.has(code): _key(code, true)
		elif not want[k] and (held.has(code) or farm.held_keys.has(code)): _key(code, false)


## 走出地图边上的出口：走到出口格里面一格，再朝外按住方向键直到换图。
func walk_out(to_map: String) -> bool:
	var exit := {}
	for e in TileMaps.facts(farm.area).exits:
		if e.kind == "出口" and _exit_to_id(e) == to_map: exit = e
	if exit.is_empty():
		problem("%s 没有通往 %s 的出口" % [farm.area, to_map])
		return false
	var cell: Vector2i = exit.cells[exit.cells.size() / 2]
	var size: Vector2i = TileMaps.facts(farm.area).size
	var dir := Vector2i(-1 if cell.x == 0 else (1 if cell.x == size.x - 1 else 0), -1 if cell.y == 0 else (1 if cell.y == size.y - 1 else 0))
	var start_area := str(farm.area)
	await walk_to(cell - dir * 2)
	if str(farm.area) != start_area: return true  # 路上已经走进了别的出口
	var before := str(farm.area)
	_set_dir(Vector2(dir) * 10.0)
	for i in int(FPS * 3):
		await process_frame
		if str(farm.area) != before: break
	await release_all()
	if str(farm.area) == before:
		problem("从 %s 走不出去到 %s" % [before, to_map])
		return false
	await _wait(1.2)
	return true


## 跨几张图走到 to_map（按地图边上的出口找最短的图序列，一张一张走过去）。2026-11-16 加。
func travel(to_map: String) -> bool:
	for hop in 10:
		if str(farm.area) == to_map: return true
		var nxt := _next_hop(to_map)
		if nxt == "":
			problem("找不到从 %s 到 %s 的路" % [farm.area, to_map])
			return false
		if not await walk_out(nxt) and str(farm.area) != nxt and str(farm.area) == to_map: return true
	return str(farm.area) == to_map


## 出口通到哪张图（出口上写的可能是别名，如 farm_formal → farm）。
func _exit_to_id(e: Dictionary) -> String:
	var t: Dictionary = World.tile_target(e)
	return str(t.get("area", e.to)) if not t.is_empty() else str(e.to)


## 从现在这张图往 to_map 走，下一张该去哪张（按出口找最短的图序列）。
func _next_hop(to_map: String) -> String:
	var here := str(farm.area)
	var prev := {here: ""}
	var queue := [here]
	while not queue.is_empty():
		var m: String = queue.pop_front()
		if m == to_map: break
		if not TileMaps.has(m): continue
		for e in TileMaps.facts(m).exits:
			if e.kind != "出口": continue
			var nxt := _exit_to_id(e)
			if prev.has(nxt): continue
			prev[nxt] = m
			queue.append(nxt)
	if not prev.has(to_map): return ""
	var step := to_map
	while prev[step] != here: step = prev[step]
	return step


## 进某家店（门在当前图上）、走到柜台前按 X、按“和……打招呼”领见面礼。2026-11-16 加（鱼竿第 2 天起在渔具摊领、捕虫网在斗虫用品店领）。
func greet_shop(shop_id: String, map_with_shop: String, room: String) -> bool:
	if not await travel(map_with_shop): return false
	if room != "":
		var door := ""
		for e in TileMaps.facts(farm.area).exits:
			if e.kind == "门" and str(World.tile_target(e).get("area", "")) == room: door = str(e.name)
		if door == "" or not await enter_door(door):
			problem("进不去 " + room)
			return false
	var m: Dictionary = farm._merchant(shop_id)
	if not m.get("open", false):
		var open := int(m.get("open_minute", 540))
		var now := int(farm.state.get("minute", 360))
		if open > now: await skip_minutes(open - now + 2, "店还没开门")
	var counter: Vector2 = TileMaps.facts(farm.area).points.get("柜台前", farm._site_position(shop_id))
	await walk_to(cell_of(counter))
	farm.player.facing = Vector2.UP
	await tap(KEY_X)
	await _wait(1.0)
	farm.finish_rows()
	shot("店_" + shop_id)
	if not (is_instance_valid(farm.modal) and farm.modal_kind == "shop"):
		problem("%s 柜台前按 X 没开店：%s" % [shop_id, farm.message])
		return false
	var ok: bool = await press("打招呼")
	await _wait(1.0)
	shot("见面礼_" + shop_id)
	await settle(15.0)
	if is_instance_valid(farm.modal): farm._close_modal()
	await _wait(0.5)
	if room != "": await leave_room()
	return ok


## 鱼竿自春二起领取。看本日营业状态，离柜时在后续日子重访。
func collect_rod() -> void:
	if farm._quantity("rod") > 0: return
	var merchant: Dictionary = farm._merchant("laozhou_fishing")
	if not merchant.get("open", false):
		if int(farm.state.minute) == int(merchant.get("open_minute", -1)) and merchant.get("keeper_away", false):
			await skip_minutes(10, "等渔具摊店主到柜台")
			merchant = farm._merchant("laozhou_fishing")
		if not merchant.get("open", false):
			caption("渔具摊未营业，次日再查（%s）" % farm.state.weather)
			return
	caption("去汐见港渔具摊领鱼竿")
	await greet_shop("laozhou_fishing", "shiomi_harbor", "")
	if farm._quantity("rod") == 0: problem("到渔具摊后仍未领到鱼竿")


## 门：站在门下一格朝上按互动键（X）。
func enter_door(door_name: String) -> bool:
	var door := {}
	for e in TileMaps.facts(farm.area).exits:
		if e.kind == "门" and str(e.name) == door_name: door = e
	if door.is_empty():
		problem("找不到门 " + door_name)
		return false
	var cell: Vector2i = door.cells[0]
	await walk_to(cell + Vector2i(0, 1))
	farm.player.facing = Vector2.UP
	var before := str(farm.area)
	await tap(KEY_X)
	await _wait(1.0)
	# 自家门口按 X 先弹“家”菜单，要再点“进屋”
	if str(farm.area) == before and is_instance_valid(farm.modal) and farm.modal_kind == "home":
		shot("家门口菜单")
		await press("进屋")
		await _wait(0.8)
	# 门锁着：等到开门时间再进（字幕写明快进）
	if str(farm.area) == before and "门锁着" in str(farm.message):
		var m := RegEx.create_from_string("(\\d+):(\\d+)～").search(str(farm.message))
		if m != null:
			var open := int(m.get_string(1)) * 60 + int(m.get_string(2))
			var now := int(farm.state.get("minute", 360))
			shot("门锁着")
			if open > now: await skip_minutes(open - now + 1, "门还锁着")
			await tap(KEY_X)
			await _wait(1.0)
	if str(farm.area) == before:
		problem("在 %s 门口按 X 没进去（%s）" % [door_name, farm.message])
		return false
	return true


## 屋里出门：店里走到最下一排的出口格再往下走；家里走回进门时的落脚点再往下走。
func leave_room() -> bool:
	var before := str(farm.area)
	var target := cell_of(_home_entry)
	if _home_entry == Vector2.ZERO:  # 第 1 天在家里醒来，没从门进来过：找家里的出口
		for id in World.EXITS:
			if str(World.EXITS[id].area) == str(farm.area) and str(World.EXITS[id].to) == "farm": target = cell_of(World.exit_rect(id).get_center()) - Vector2i(0, 1)
	if not farm.area in ["home", "home_2f"]:
		for e in TileMaps.facts(farm.area).exits:
			if e.kind == "出口" and not str(e.to).ends_with("_2f"): target = e.cells[0] - Vector2i(0, 1)
	await walk_to(target)
	_set_dir(Vector2(0, 10))
	for i in int(FPS * 6):
		await process_frame
		if str(farm.area) != before: break
		# 往门口走的途中弹了窗口（按键会被清掉）：先处理窗口，再接着按住往下
		if is_instance_valid(farm.modal):
			await release_all()
			await settle(10.0)
		_set_dir(Vector2(0, 10))
	await release_all()
	if str(farm.area) == before:
		problem("从 %s 出不去" % before)
		return false
	await _wait(1.0)
	return true


var _home_entry := Vector2.ZERO


## 屋里找离某个互动点（床、灶台、电视）够得着的格子：逐格放一下人试 _home_spot，同一帧放回去，画面上看不出来。
func find_home_spot(kind: String) -> Vector2i:
	if grid_area != str(farm.area): _build_grid()
	var keep: Vector2 = farm.player.position
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in astar.region.size.y:
		for x in astar.region.size.x:
			var c := Vector2i(x, y)
			if astar.is_point_solid(c): continue
			farm.player.position = center(c)
			if farm._home_spot() == kind:
				var d := center(c).distance_to(keep)
				if d < best_d:
					best_d = d
					best = c
	farm.player.position = keep
	return best


## 走到村民身边（人在走，每 1.5 秒重新找一次路），面朝他按 X。
func talk_to_nearest(max_tiles := 40.0, before_shot := "") -> String:
	for attempt in 6:
		var best := ""
		var best_d := max_tiles * 16.0
		for c in farm.local_characters:
			var at := Vector2(c.position[0], c.position[1])
			var d: float = farm.player.position.distance_to(at)
			if d < best_d and bool(c.get("available", true)) and not _behind_counter(at):
				best_d = d
				best = str(c.id)
		if best == "":
			return ""
		var c: Dictionary = farm._character(best)
		var at := Vector2(c.position[0], c.position[1])
		if best_d <= 20.0:
			farm.player.facing = (at - farm.player.position).normalized() if best_d > 1.0 else Vector2.DOWN
			if before_shot != "":
				await _wait(0.6)
				shot(before_shot)
				print("PX 头顶提示：", farm._world_hint())
			await tap(KEY_X)
			await _wait(0.8)
			if is_instance_valid(farm.modal) and farm.modal_kind in ["dialogue", "confirm"]: return best  # 2026-11-16：按互动键直接对话（举着能送的东西就是送礼）
		await walk_to(cell_of(at) + Vector2i(0, 1))
	problem("追不上村民")
	return ""


## 这个人是不是站在店的柜台、摊位后面（对着他按互动键开的是店，说话在店的窗口里）。
func _behind_counter(at: Vector2) -> bool:
	for id in Map.SITES:
		if str(Map.SITES[id].area) == str(farm.area) and farm._site_position(id).distance_to(at) <= float(Map.SITES[id].reach) + 24.0: return true
	return false


func skip_minutes(minutes: int, why: String) -> void:
	caption("（快进 %d 分钟：%s）" % [minutes, why])
	farm.session.advance_time(float(minutes), false)
	farm._sync_view(false)
	await _wait(0.5)


# ---------- 试玩流程 ----------

func _play() -> void:
	if mode == "compare":
		await compare()
		return
	if mode == "indoor":
		await indoor()
		return
	await day_one()
	for d in range(2, days + 1):
		await later_day(d)
		if stopped_at_battle: break


## 进屋模式（约 1 分钟）：开新档、跳过开场，进自己家、出门去商店街进杂货店、到柜台开店——看进门时主角会不会被挡、能不能买。
func indoor() -> void:
	await _quick_start()
	caption("进自己家")
	var door := ""
	for e in TileMaps.facts("farm").exits:
		if e.kind == "门" and str(e.to) == "home": door = e.name
	await enter_door(door)
	_home_entry = farm.player.position
	await _wait(1.5)
	shot("对比_进家")
	await leave_room()
	caption("进杂货店")
	await travel("shop_street")
	await enter_door("门_27_31")
	await _wait(1.5)
	shot("对比_进店")
	var grocery: Dictionary = farm._merchant("mira_grocery")
	if not grocery.get("open", false) and int(grocery.get("open_minute", 540)) > int(farm.state.get("minute", 360)):
		await skip_minutes(int(grocery.open_minute) - int(farm.state.minute) + 2, "杂货店还没开门")
	var counter: Vector2 = TileMaps.facts(farm.area).points.get("柜台前", farm.player.position)
	await walk_to(cell_of(counter))
	farm.player.facing = Vector2.UP
	await tap(KEY_X)
	await _wait(1.5)
	shot("对比_杂货店窗口")
	if await press("买1"): shot("对比_买了东西")


func _quick_start() -> void:
	await _wait(1.0)
	await press("开始游戏")
	await press("新建人物")
	farm.create_name_edit.text = "小禾"
	await press(Loc.t("ui.create.start"))
	await _wait(1.5)
	if is_instance_valid(farm.opening_view):
		await tap(KEY_SPACE)
		await tap(KEY_SPACE)
	var t := 0.0
	while _story_open() and t < 60.0:
		if farm.story_view.waiting_choice: farm.story_view.choose(0)
		else: farm.story_view.advance()
		await _wait(0.15)
		t += 0.15
	await _wait(1.0)


## 对比模式（约 1 分钟，界面修改前后各录一遍）：开新档、跳过开场，看开局便签和顶部按键说明，开垦两格，
## 去池塘北岸朝下抛竿钓两竿（第一条上钩后会出“出货”便签，第二竿就在便签还在的时候抛）。
func compare() -> void:
	await _wait(1.0)
	await press("开始游戏")
	await press("新建人物")
	farm.create_name_edit.text = "小禾"
	await press(Loc.t("ui.create.start"))
	await _wait(1.5)
	if is_instance_valid(farm.opening_view):
		await tap(KEY_SPACE)
		await tap(KEY_SPACE)
	var t := 0.0
	while _story_open() and t < 60.0:
		if farm.story_view.waiting_choice: farm.story_view.choose(0)
		else: farm.story_view.advance()
		await _wait(0.15)
		t += 0.15
	caption("开局：第一条小提示、顶部按键说明")
	await _wait(5.0)
	shot("对比_开局便签")
	pick_field()
	caption("开垦（便签还在）")
	if await select_item("hoe"):
		for i in 2:
			await walk_to(Vector2i(plots_rows[i].x, stand_row))
			farm.player.facing = Vector2.UP
			await tap(KEY_C)
			await _wait(0.6)
	shot("对比_开垦")
	await go_fishing(2, true)
	await _wait(2.0)
	shot("对比_钓完")


func day_one() -> void:
	caption("标题画面")
	await _wait(2.0)
	shot("标题画面")
	# 2026-11-16 标题画面改成书签（title_new）、选人物、建人物三页，按节点名找按钮（等于鼠标点）
	await press_node("title_new")
	await _wait(0.8)
	shot("选人物")
	await press_node("hero_next")
	await _wait(0.8)
	shot("新建人物")
	for ch in "小禾":
		farm.create_name_edit.insert_text_at_caret(ch)
		farm.create_name_edit.text_changed.emit(farm.create_name_edit.text)
		await _wait(0.25)
	await _wait(0.5)
	await press_node("create_start")
	caption("开场动画")
	await _wait(4.0)
	shot("开场动画")
	var t := 0.0
	while is_instance_valid(farm.opening_view) and t < 60.0:
		await _wait(1.0)
		t += 1.0
		if int(t) == 20: shot("开场动画_后段")
	if is_instance_valid(farm.opening_view):
		problem("开场动画 60 秒还没放完，按两下跳过")
		await tap(KEY_SPACE)
		await tap(KEY_SPACE)
	caption("开场剧情")
	# 2026-11-16：开场动画后在游戏里接着演（终点站下车、跟村长走、农场门口、第一晚在家，opening_village.gd），
	# 对白之间人在走、没有对白框，要等整段演完（farm.opening_village 清空）才轮到玩家
	var t0 := frames
	var t2 := 0.0
	var village_shots := 0
	while farm.opening_village != null and t2 < 400.0:
		await settle(4.0)
		if is_instance_valid(farm.modal) and not farm.modal_kind in ["day_report", "confirm", "letter", "message", "insect_look"]:
			await _wait(1.5)
			shot("开场_窗口_" + str(farm.modal_kind))
			await tap(KEY_ESCAPE)
		await _wait(0.5)
		t2 += 0.5
		if int(t2) % 20 == 0 and village_shots < 8:
			village_shots += 1
			shot("开场_村子_%d" % village_shots)
	steps.append({"frame": frames, "day": 1, "time": _clock(), "step": "开场村子演出用了 %.0f 秒" % ((frames - t0) / FPS), "shot": ""})
	print("PX 计时 开场村子演出 %.0f 秒" % ((frames - t0) / FPS))
	await settle(180.0)
	await _wait(1.5)
	shot("开局_第一眼")
	# 2026-11-16：第 1 天早上在家里醒来，先出门
	await _wait(2.0)
	await settle(20.0)
	# 第 1 天：便签说床边的种子袋里有种子，先去打开（2026-11-12 开局规则）
	if str(farm.area) == "home" and farm.state.get("seed_bag", false):
		caption("打开床边的种子袋")
		var bag := find_home_spot("seed_bag")
		await walk_to(bag)
		await tap(KEY_X)
		await _wait(1.5)
		shot("打开种子袋")
		await settle(10.0)
	if str(farm.area) in ["home", "home_upstairs"]:
		caption("出门")
		await leave_room()
		await _wait(1.0)
	caption("等引导便签")
	await _wait(6.0)
	shot("开局_便签")
	await farm_work_day_one()
	await zoom_demo()
	await go_village()
	await ship_things()
	await go_home_and_sleep(true)


## 在家附近找一行 6 格能开垦的地：上下两行开垦、中间那行站人。
func pick_field() -> void:
	var home := cell_of(farm.player.position)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(home.y - 4, home.y + 25):
		for x in range(home.x - 25, home.x + 25):
			var ok := true
			for dx in 6:
				for row in [0, 2]:
					var tl := Vector2i(x + dx, y + row)
					if not Map.cultivable(tl, farm.cleared) or Map.obstacle_at(tl, farm.cleared) != "" or Map.reserved(tl): ok = false
				if not farm._walkable(center(Vector2i(x + dx, y + 1))): ok = false
			if ok:
				var d := Vector2(x - home.x, y - home.y).length()
				if d < best_d:
					best_d = d
					best = Vector2i(x, y)
	if best.x < 0:
		problem("家附近找不到 6×3 的空地")
		best = home + Vector2i(-3, 3)
	stand_row = best.y + 1
	plots_rows = []
	for dx in 6: plots_rows.append(Vector2i(best.x + dx, best.y))
	for dx in 6: plots_rows.append(Vector2i(best.x + dx, best.y + 2))
	print("PX 田地 ", best, " 站行 ", stand_row)


## 沿站人那行走，每格朝上、朝下各用一次手上的东西（C 键）。
func work_rows(item: String, label: String, only: Callable = Callable()) -> void:
	if not await select_item(item): return
	caption(label)
	var first := true
	for i in 6:
		var x: int = plots_rows[i].x
		await walk_to(Vector2i(x, stand_row))
		for face in [Vector2.UP, Vector2.DOWN]:
			var tile := Vector2i(x, stand_row) + Vector2i(face)
			if only.is_valid() and not only.call(tile): continue
			farm.player.facing = face
			await tap(KEY_C)
			await _wait(0.55)
			if first:
				shot(label)
				first = false


func _plot(tile: Vector2i) -> Dictionary:
	return farm.plots.get(Map.plot_id(tile), {})


func farm_work_day_one() -> void:
	pick_field()
	await work_rows("hoe", "开垦")
	shot("开垦完")
	await _wait(1.0)
	var turnips := 0
	if await select_item("turnip_seed"):
		caption("播种芜菁")
		for i in 6:
			var x: int = plots_rows[i].x
			await walk_to(Vector2i(x, stand_row))
			for face in [Vector2.UP, Vector2.DOWN]:
				if turnips >= 8: break
				var tile := Vector2i(x, stand_row) + Vector2i(face)
				if not _plot(tile).get("cultivated", false) or str(_plot(tile).get("crop", "")) != "": continue
				farm.player.facing = face
				await tap(KEY_C)
				await _wait(0.35)
				turnips += 1
		shot("播种芜菁")
	await work_rows("potato_seed", "播种土豆", func(tile): return _plot(tile).get("cultivated", false) and str(_plot(tile).get("crop", "")) == "")
	await work_rows("watering_can", "浇水", func(tile): return str(_plot(tile).get("crop", "")) != "" and not _plot(tile).get("watered", false))
	await _wait(1.0)
	shot("种完浇完")
	var dry := plots_rows.filter(func(t): return str(_plot(t).get("crop", "")) != "" and not _plot(t).get("watered", false)).size()
	var sown := plots_rows.filter(func(t): return str(_plot(t).get("crop", "")) != "").size()
	print("PX 田地状态 播了 ", sown, " 格，没浇到 ", dry, " 格，体力 ", farm.state.get("stamina"))


func go_village() -> void:
	caption("去流萤商店街")
	await travel("shop_street")
	shot("商店街_进村")
	caption("去杂货店")
	await enter_door("门_27_31")
	shot("杂货店里")
	var grocery: Dictionary = farm._merchant("mira_grocery")
	if not grocery.get("open", false):
		var open := int(grocery.get("open_minute", 540))
		var now := int(farm.state.get("minute", 360))
		if open > now: await skip_minutes(open - now + 2, "杂货店还没开门")
	var counter: Vector2 = TileMaps.facts(farm.area).points.get("柜台前", farm.player.position)
	await walk_to(cell_of(counter))
	farm.player.facing = Vector2.UP
	await tap(KEY_X)
	await _wait(1.0)
	if not (is_instance_valid(farm.modal) and farm.modal_kind == "shop"):
		problem("柜台前按 X 没开店：" + str(farm.message))
		farm.show_shop("mira_grocery"); farm.finish_rows()
		await _wait(0.6)
	shot("杂货店窗口")
	farm.finish_rows()
	await _wait(0.5)
	# 2026-11-16 货架：点一格种子 → 物品卡加到 5 个 → 买（等于鼠标点三处）
	var seed_cell = null
	for c in farm.modal.find_children("offer_*", "", true, false):
		if str(c.name).ends_with("_seed") and c is BaseButton and not c.disabled:
			seed_cell = c
			break
	if seed_cell != null:
		seed_cell.pressed.emit()
		await _wait(0.6)
		for i in 4:
			if not await press_node("shop_more"): break
			await _wait(0.2)
		shot("物品卡_买5个")
		if await press_node("shop_buy"):
			for i in 20: await process_frame
			shot("买了种子")
	elif true:
		var m: Dictionary = farm._merchant("mira_grocery")
		problem("杂货店买不了：营业 %s，店主不在 %s，离柜台 %.0f，钱 %d，可买 %d 样" % [m.get("open"), m.get("keeper_away", false),
			farm.session.player_position.distance_to(farm._site_position("mira_grocery")), int(farm.state.get("money", 0)),
			m.get("offers", []).filter(func(o): return o.can_buy).size()])
	# 柜台前的店窗口最后有“和店主说话”（2026-11-16：只说话；手上拿着给得出去的东西另有一颗）
	if await press("说话"):
		await _wait(1.8)
		shot("和店主说话")
		await tap(KEY_X)
		await _wait(0.8)
		await settle(10.0)
	if is_instance_valid(farm.modal): farm._close_modal()
	await _wait(0.5)
	caption("买完东西，和店里的人说话")
	await select_item("hoe")  # 手上拿着工具：对着村民按互动键是说话
	var who: String = await talk_to_nearest(40.0, "村民跟前_头顶气泡")
	if who != "":
		await _wait(1.8)
		shot("村民交谈")
		await _wait(1.0)
		await tap(KEY_X)  # 互动键是“继续”
		await _wait(0.8)
		if is_instance_valid(farm.modal):
			shot("村民交谈_按继续后")
			await settle(20.0)
		if is_instance_valid(farm.modal): farm._close_modal()
		await _wait(0.5)
	else: problem("杂货店里找不到能说话的村民")
	await sit_down_once()
	await leave_room()
	caption("回农场")
	await travel("farm")
	shot("回到农场")


func _exit_to(map_id: String) -> bool:
	for e in TileMaps.facts(farm.area).exits:
		if str(e.to) == map_id: return true
	return false


func go_fishing(casts: int, face_down := false) -> void:
	caption("去池塘钓鱼")
	var spot: Vector2 = TileMaps.facts("farm").points.get("池塘边", Vector2.ZERO)
	if face_down:
		# 北岸朝下抛：浮漂在主角下方，正好落在原来便签和底部提示栏的位置
		if grid_area != str(farm.area): _build_grid()
		var best := Vector2i(-1, -1)
		var best_d := INF
		var c0 := cell_of(spot)
		for dy in range(-20, 21):
			for dx in range(-20, 21):
				var c := c0 + Vector2i(dx, dy)
				if not astar.region.has_point(c) or astar.is_point_solid(c): continue
				var p := center(c)
				if World.water_kind_at(farm.area, p + Vector2(0, 26)) == "" or World.fishing_site_near(farm.area, p, Vector2.DOWN) == "": continue
				var d := p.distance_to(spot)
				if d < best_d:
					best_d = d
					best = c
		if best.x >= 0: spot = center(best)
		else: problem("池塘找不到朝下能钓的岸")
	await walk_to(cell_of(spot))
	if face_down: farm.player.facing = Vector2.DOWN
	if farm._water_direction() == Vector2.ZERO:
		# 池塘边那点不一定贴着水，附近找面前有水的格子
		var c0 := cell_of(farm.player.position)
		for r in range(1, 8):
			var found := false
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var c := c0 + Vector2i(dx, dy)
					if not farm._walkable(center(c)): continue
					var keep: Vector2 = farm.player.position
					farm.player.position = center(c)
					var ok: bool = farm._water_direction() != Vector2.ZERO and World.fishing_site_near(farm.area, center(c), farm._water_direction()) != ""
					farm.player.position = keep
					if ok:
						await walk_to(c)
						found = true
						break
				if found: break
			if found: break
	if not await select_item("rod"): return
	# 抛竿只往正前方：先转向有水的那边（等于按一下那个方向键）
	if not face_down and farm._water_direction() != Vector2.ZERO: farm.player.facing = farm._water_direction()
	for n in casts:
		if face_down: farm.player.facing = Vector2.DOWN
		await tap(KEY_C)
		await _wait(1.2)
		if farm.fishing_id.is_empty():
			problem("按 C 没抛竿：" + str(farm.message))
			return
		shot("抛竿")
		var t := 0.0
		var bit := false
		while t < 40.0 and not farm.fishing_id.is_empty():
			var fs = farm.session.fishing_session
			if fs != null and str(fs.snapshot().get("state", "")) == "BITE":
				bit = true
				break
			await process_frame
			t += 1.0 / FPS
			if absf(t - 6.0) < 0.02: shot("等咬钩")
		if not bit:
			problem("等了 %d 秒没咬钩" % int(t))
			continue
		await _wait(0.12)
		shot("咬钩")
		await tap(KEY_C)
		await _wait(0.5)
		shot("钓鱼小游戏")
		var mid := false
		t = 0.0
		while farm.session.fishing_session != null and is_instance_valid(farm.fishing_canvas) and t < 40.0:
			var s: Dictionary = farm.session.fishing_session.snapshot()
			var pull: bool = float(s.get("tension", 0.0)) < 0.60
			var d: float = float(s.get("swim_direction", 0.0))
			_hold(KEY_A, pull and d >= 0.0)
			_hold(KEY_D, pull and d < 0.0)
			await process_frame
			t += 1.0 / FPS
			if not mid and t > 4.0:
				shot("钓鱼拉扯")
				mid = true
		await release_all()
		await _wait(0.8)
		shot("钓鱼结果")
		await _wait(2.0)
		await settle(6.0)


func _hold(code: int, on: bool) -> void:
	if on and not held.has(code): _key(code, true)
	elif not on and held.has(code): _key(code, false)


func catch_bugs() -> void:
	if not await select_item("net"): return
	caption("去草地捉虫")
	var best := ""
	var best_d := INF
	for id in Map.CAPTURE_SPOTS:
		if Map.capture_area(id) != farm.area or not farm._capture_point(id).get("available", false): continue
		var d: float = farm.player.position.distance_to(Map.capture_spot(id))
		if d < best_d:
			best_d = d
			best = id
	if best == "":
		problem("农场上今天没有能捉的虫")
		return
	# 跑过去会把虫惊跑（游戏提示按住 Shift 慢慢走）：先跑到 3 格外，再按住 Shift 走近，朝上挥网（C）
	var bug_cell := cell_of(Map.capture_spot(best) + farm._roam_offset(best)) + Vector2i(0, 1)
	# 跑步经过别的虫点也会把那只吓跑，所以挑的是离人最近的一只；到它 5 格外（惊动范围以外）就按住 Shift 慢走
	var stop := bug_cell + Vector2i(0, 5)
	for dy in [5, 4, -5, -4]:
		if _ok_cell(bug_cell + Vector2i(0, dy)):
			stop = bug_cell + Vector2i(0, dy)
			break
	_key(KEY_SHIFT, true)  # 全程慢走过去，不赌路上会不会跑进惊动范围
	await walk_to(stop)
	_key(KEY_SHIFT, true)  # walk_to 结束会松开所有键，再按住
	await walk_to(bug_cell)
	await _wait(0.5)
	farm.player.facing = Vector2.UP
	shot("走到虫子旁")
	if farm._nearby_capture() == "":
		problem("慢慢走到捕虫点旁却没有“捕虫”提示（虫还是跑了或够不着）")
		await release_all()
		return
	await tap(KEY_C)
	await _wait(1.5)
	shot("捉虫结果")
	await settle(5.0)


## 清农场（2026-11-16 加）：离人最近的几样开局杂物，按星露谷的工具规则打——杂草用镰刀、小石头用镐子、树枝用斧头、树用斧头（8 下倒）。
## 走到它下面一格朝上，按住 C 连挥（真按键），打掉或挥满 12 下为止。
func clear_some() -> void:
	caption("清农场：割草、敲石头、捡树枝、砍树")
	var plan := [[["weeds"], "tool_05_1", 2], [["pebble"], "pickaxe", 2], [["twig"], "axe", 1], [["tree", "oak", "maple", "cedar"], "axe", 1]]
	for row in plan:
		var tiles: Array = []
		for t in farm.obstacle_props:
			if str(Map.obstacle_at(t, farm.cleared)) in row[0] and _ok_cell(t + Vector2i(0, 1)): tiles.append(t)
		tiles.sort_custom(func(a, b): return center(a).distance_to(farm.player.position) < center(b).distance_to(farm.player.position))
		for t in tiles.slice(0, row[2]):
			if not await select_item(row[1]): break
			await walk_to(t + Vector2i(0, 1))
			farm.player.facing = Vector2.UP
			_key(KEY_C, true)
			var n := 0
			var kind0 := str(Map.obstacle_at(t, farm.cleared))
			if kind0 == "": continue  # 已经被前面那一下连带清掉了（镰刀一下割一片）
			while n < 12 * int(FPS * 0.7) and str(Map.obstacle_at(t, farm.cleared)) == kind0:
				await process_frame
				n += 1
			await release_all()
			await _wait(0.8)
			shot("清掉_" + str(row[0][0]))
			if str(Map.obstacle_at(t, farm.cleared)) == kind0: problem("%s 挥了 12 下还没打掉（%s）" % [kind0, t])
			else: print("PX 计时 打掉 %s 用了 %.1f 秒" % [kind0, n / FPS])


func _ok_cell(c: Vector2i) -> bool:
	if grid_area != str(farm.area): _build_grid()
	return astar.region.has_point(c) and not astar.is_point_solid(c)


func ship_things() -> void:
	caption("去出货箱")
	var bin: Vector2 = farm._site_position("shipping_bin")
	await walk_to(cell_of(bin) + Vector2i(0, 1))
	farm.player.facing = Vector2.UP
	await tap(KEY_X)
	await _wait(0.8)
	if not (is_instance_valid(farm.modal) and farm.modal_kind == "shipping"):
		problem("出货箱前按 X 没开出货窗口：" + str(farm.message))
		return
	shot("出货窗口")
	var shipped := 0
	while shipped < 3 and _find_button(farm.canvas, "全部") != null:
		await press("全部")
		shipped += 1
	shot("出货之后")
	farm._close_modal()
	await _wait(0.5)


func go_home_and_sleep(tour: bool) -> void:
	caption("回家")
	var door := ""
	for e in TileMaps.facts("farm").exits:
		if e.kind == "门" and str(e.to) == "home": door = e.name
	if str(farm.area) != "farm":
		problem("睡觉前不在农场，在 " + str(farm.area))
	await enter_door(door)
	_home_entry = farm.player.position
	await _wait(0.8)
	shot("家里")
	if tour:
		await _wait(2.0)
		await settle(10.0)  # 第 1 天回家会翻开奶奶的日记：先看完关掉
		caption("翻手账：背包")
		await tap(KEY_E)
		await _wait(1.0)
		shot("手账_默认页")
		farm.show_menu("bag")
		await _wait(0.8)
		shot("手账_背包")
		for page in ["skills", "social", "calendar", "map", "settings"]:
			farm.show_menu(page)
			await _wait(0.8)
			shot("手账_" + page)
		await tap(KEY_E)
		await _wait(0.6)
		if is_instance_valid(farm.modal):
			problem("手账开着按 E 没关上")
			farm._close_modal()
	caption("上床睡觉")
	var bed := find_home_spot("bed")
	if bed.x < 0:
		problem("家里找不到能睡的床边")
		return
	await walk_to(bed)
	await tap(KEY_X)
	await _wait(0.8)
	shot("睡觉确认")
	var day := int(farm.state.get("day", 1))
	await press("确认")
	await _wait(1.0)
	shot("睡觉黑幕")
	var t := 0.0
	while int(farm.state.get("day", 1)) == day and t < 10.0:
		await _wait(0.5)
		t += 0.5
	await _wait(2.5)
	shot("新一天黑幕")
	await settle(20.0)


func later_day(d: int) -> void:
	grid_area = ""  # 每天早上地上会新补杂物（挡路），寻路格子重建
	await _wait(1.0)
	caption("第 %d 天早上" % d)
	shot("第%d天_起床" % d)
	await settle(30.0)
	if farm.area in ["home", "home_2f"]:
		await leave_room()
	await _wait(1.0)
	shot("第%d天_出门" % d)
	if int(farm.session.letters_status().get("unread", 0)) > 0 and d == 2:
		caption("看信")
		farm.show_mailbox()
		await _wait(1.0)
		shot("信箱")
		farm._close_modal()
		await _wait(0.5)
	await tend_field(d)
	if d > 2 and farm._quantity("rod") == 0:
		await collect_rod()
		if farm.area != "farm": await travel("farm")
	if d == 2: await clear_some()
	match d:
		2:
			await go_village_gift()
			await collect_rod()
			caption("去斗虫用品店领捕虫网")
			await greet_shop("ahu_insect_shop", "shop_street", "room_bug_shop")
			caption("回农场")
			await travel("farm")
		3:
			if farm._quantity("rod") > 0: await go_fishing(2)
			await catch_bugs()
		4:
			await catch_bugs()
			await practice_match()
			if farm.match_active or is_instance_valid(farm.battle_overlay) or is_instance_valid(farm.insect_box_view) or is_instance_valid(farm.insect_detail) or farm.area != "farm":
				problem("练习赛后未回到农场，停止首周走查")
				stopped_at_battle = true
				return
		5:
			if farm._quantity("rod") > 0: await go_fishing(1)
		6:
			await catch_bugs()
		_:
			pass
	await ship_things()
	await go_home_and_sleep(d == 7)


func tend_field(d: int) -> void:
	var ripe := plots_rows.filter(func(t): return str(_plot(t).get("stage", "")) == "harvest")
	if not ripe.is_empty():
		caption("收菜")
		for t in ripe:
			await walk_to(Vector2i(t.x, stand_row))
			farm.player.facing = Vector2.UP if t.y < stand_row else Vector2.DOWN
			await tap(KEY_X)
			await _wait(0.4)
		shot("第%d天_收菜" % d)
	if not str(farm.state.get("weather", "")) in ["rain", "storm"]:
		await work_rows("watering_can", "第%d天_浇水" % d, func(tile): return str(_plot(tile).get("crop", "")) != "" and not _plot(tile).get("watered", false))
	else:
		caption("下雨不用浇水")
		shot("第%d天_下雨" % d)


func go_village_gift() -> void:
	if int(farm.state.get("minute", 360)) < 600:
		await skip_minutes(600 - int(farm.state.get("minute", 360)), "上午在农场忙，10 点再去村里")
	caption("去村里送礼")
	await travel("shop_street")
	shot("第2天_商店街")
	await sit_down_once()  # 街边的长椅
	await enter_door("门_27_31")
	await _wait(0.8)
	# 2026-11-16：送礼是把东西拿在手上对着村民按互动键。先换到背包里一样能送的东西
	var present := ""
	for slot in farm.state.get("bag", {}).get("slots", []):
		if slot != null and not bool(slot.get("tool", false)) and farm.session._gift_allowed(str(slot.id)): present = str(slot.id)
	if present == "": problem("背包里没有能送的东西")
	else: await select_item(present)
	var who: String = await talk_to_nearest(40.0, "送礼前_头顶气泡")
	if who != "":
		if farm.modal_kind == "confirm":  # 贵重的、村里人多半不爱收的（木材、石头）先问一句
			await _wait(1.0)
			shot("送礼确认")
			await press_node("ConfirmYes")
		await _wait(1.5)
		shot("送礼之后")
		await settle(10.0)
		if is_instance_valid(farm.modal): farm._close_modal()
		# 今天送过了：再举着东西找同一个人是照常说话，话下面写一句原因
		await _wait(0.8)
		var again: String = await talk_to_nearest(40.0, "送过以后_头顶气泡")
		if again != "":
			await _wait(1.8)
			shot("送过以后再说话")
			await tap(KEY_X)
			await _wait(0.8)
			if is_instance_valid(farm.modal): await tap(KEY_X)
			await _wait(0.6)
			if is_instance_valid(farm.modal): farm._close_modal()
	else: problem("杂货店里找不到能送礼的村民")
	# 柜台前：手上拿着给得出去的东西时，店窗口第一屏多一颗“把手上的××给××”（送掉一件以后手上可能空了，再换一样能送的）
	if farm._held() == null or not farm.session._gift_allowed(str(farm._held().id)):
		for slot in farm.state.get("bag", {}).get("slots", []):
			if slot != null and not bool(slot.get("tool", false)) and farm.session._gift_allowed(str(slot.id)): present = str(slot.id)
		if present != "": await select_item(present)
	var counter: Vector2 = TileMaps.facts(farm.area).points.get("柜台前", farm.player.position)
	await walk_to(cell_of(counter))
	farm.player.facing = Vector2.UP
	await tap(KEY_X)
	await _wait(1.0)
	if is_instance_valid(farm.modal) and farm.modal_kind == "shop":
		farm.finish_rows()
		await _wait(0.4)
		var give := _find_button(farm.canvas, "把手上的")
		if give != null:
			farm.modal_scroll.ensure_control_visible(give)
			await _wait(0.4)
			shot("店窗口_把手上的给店主")
			give.pressed.emit()
			await _wait(1.0)
			if farm.modal_kind == "confirm":
				shot("给店主_送礼确认")
				await press_node("ConfirmYes")
			await _wait(1.8)
			shot("给店主_之后")
			await settle(10.0)
		else: problem("柜台前的店窗口里没有“把手上的××给××”")
	if is_instance_valid(farm.modal): farm._close_modal()
	await leave_room()
	await travel("farm")


## 按住 Ctrl 滚一格（往上放大、往下缩小）：真的鼠标滚轮事件。
func _wheel(dir: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if dir > 0 else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	e.ctrl_pressed = true
	e.position = Vector2(640, 360)
	Input.parse_input_event(e)


## 缩放（2026-11-16 用户定：像星露谷一样能缩放）：Ctrl+滚轮缩到最小看全貌、放到最大看细处，再回到 100%，每档走两步。
func zoom_demo() -> void:
	caption("Ctrl+滚轮缩放地图")
	for step in [[-1, 5, "缩放_最小"], [1, 12, "缩放_最大"]]:
		for i in int(step[1]):
			_wheel(int(step[0]))
			await _wait(0.2)
		await _wait(0.6)
		shot(str(step[2]))
		print("PX 缩放 %s：%d%%，镜头 %.3f" % [str(step[2]), roundi(float(farm.settings.get_value("view_scale")) * 100.0), farm.view_zoom])
		for k in [KEY_D, KEY_A]:
			_key(k, true)
			await _wait(0.7)
			_key(k, false)
	var guard := 0
	while absf(float(farm.settings.get_value("view_scale")) - 1.0) > 0.01 and guard < 30:
		_wheel(-1 if float(farm.settings.get_value("view_scale")) > 1.0 else 1)
		guard += 1
		await _wait(0.15)
	await _wait(0.5)
	shot("缩放_回到100")
	if absf(float(farm.settings.get_value("view_scale")) - 1.0) > 0.01: problem("Ctrl+滚轮回不到 100%%（停在 %d%%）" % roundi(float(farm.settings.get_value("view_scale")) * 100.0))


## 在这张图上找一个椅凳坐一下再起身（2026-11-16 椅凳是单独的物件：拉出来坐上去、走了推回去）。真按键：走到旁边朝着它按 X，按方向键起身。
func sit_down_once() -> void:
	var seats: Array = farm.session.seats(str(farm.area)).filter(func(seat): return str(seat.get("pose", "")) != "lie")
	if seats.is_empty():
		problem("%s 里没有能坐的椅凳" % str(farm.area))
		return
	caption("在椅凳上坐一下")
	for seat in seats:
		if str(seat.get("pose", "")) == "lie" or str(farm.session.who_sits(str(seat.id))) != "": continue
		var c := cell_of(seat.pos)
		for step in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
			if not _ok_cell(c + step): continue
			if not await walk_to(c + step): continue
			farm.player.facing = Vector2(-step)
			farm.mouse_target = false
			await _wait(0.5)
			shot("椅凳前_提示")
			print("PX 椅凳前的提示：", farm._world_hint())
			await tap(KEY_X)
			await _wait(2.0)
			if str(farm.player.seat_pose) == "":
				continue
			shot("坐下")
			await _wait(2.0)
			_key(KEY_S if step.y >= 0 else KEY_W, true)
			await _wait(0.4)
			_key(KEY_S if step.y >= 0 else KEY_W, false)
			await _wait(1.2)
			shot("起身")
			if str(farm.player.seat_pose) != "": problem("坐着按方向键没站起来")
			return
	problem("%s 里的椅凳走到旁边按 X 都坐不上（%d 个座位）" % [str(farm.area), seats.size()])


## 鼠标点画面上一点（画面坐标）：真的鼠标移动、左键事件。
func _click_at(spot: Vector2) -> void:
	var to_window: Transform2D = root.get_final_transform()
	var move := InputEventMouseMotion.new()
	move.position = to_window * spot
	move.global_position = move.position
	Input.parse_input_event(move)
	await _wait(0.3)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = to_window * spot
		b.global_position = b.position
		Input.parse_input_event(b)
		await _wait(0.1)


## 打一场练习赛（2026-11-16 斗虫新界面：摇签、派虫、对决画面、开打前、战报）。新玩家的真实路线：按 K 看虫子总览（只能看）→
## 回家走到虫箱前按 X → 点入箱图标（第一次问名字）→ 点一只虫看详情 → 放进虫包 → 练习赛。回车派虫和开打。打完出门回农场。
func practice_match() -> void:
	caption("按 K 看虫子")
	await tap(KEY_K)
	await _wait(1.2)
	shot("虫子总览")
	if not is_instance_valid(farm.modal): problem("按 K 什么都没打开")
	await tap(KEY_ESCAPE)
	await _wait(0.6)
	if is_instance_valid(farm.modal): farm._close_modal()
	caption("回家把笼里的虫放进虫箱")
	var door := ""
	for e in TileMaps.facts("farm").exits:
		if e.kind == "门" and str(e.to) == "home": door = e.name
	await enter_door(door)
	_home_entry = farm.player.position
	await _wait(2.0)
	shot("进屋_虫箱引导")  # 2026-11-16 一路引导第 1 步：走到虫箱前打开
	var spot := find_home_spot("insect_box")
	if spot.x < 0:
		problem("家里找不到虫箱")
		await leave_room()
		return
	await walk_to(spot)
	await _wait(0.5)
	shot("虫箱前_提示")
	print("PX 虫箱前的提示：", farm._world_hint())
	await tap(KEY_X)
	await _wait(1.8)
	if not is_instance_valid(farm.insect_box_view):
		problem("虫箱前按 X 没打开虫箱：%s" % str(farm.message))
		await leave_room()
		return
	await _wait(1.5)
	shot("虫箱里面")
	var put := farm.insect_box_view.find_child("PutAll", true, false) as BaseButton
	if put != null and put.is_visible_in_tree() and not put.disabled:
		put.pressed.emit()
		await _wait(1.5)
	else: problem("虫箱入箱图标 PutAll 不可用")
	if is_instance_valid(farm.modal) and farm.modal_kind == "insect_rename":
		shot("给虫子取名字")
		await _wait(1.5)
		var save = farm.modal.find_child("insect_name_save", true, false)
		if save != null: save.pressed.emit()
		else: await tap(KEY_ESCAPE)
		await _wait(1.2)
	await _wait(1.5)
	shot("虫放进箱子以后")
	var view = farm.insect_box_view
	var pick := ""
	for bug in farm.state.get("insects", []):
		if pick == "" and bug.get("adult", true) and is_instance_valid(view) and view.bugs.has(str(bug.id)): pick = str(bug.id)
	if pick == "":
		problem("虫箱里没有成虫（%d 只）" % farm.state.get("insects", []).size())
		if is_instance_valid(view): await tap(KEY_ESCAPE)
		await _wait(0.8)
		await leave_room()
		return
	view.set_view(view.zoom, view.bugs[pick].pos)
	await _click_at(view.get_global_transform_with_canvas() * view.to_screen(view.bugs[pick].pos))
	await _wait(1.2)
	if not is_instance_valid(farm.insect_detail):
		problem("鼠标点箱子里的虫没打开详情")
		await _leave_box_and_home()
		return
	await _wait(1.5)
	shot("虫子详情")
	var bag_button = farm.insect_detail.find_child("detail_bag", true, false) if is_instance_valid(farm.insect_detail) else null
	if bag_button != null and not farm._insect_entry(pick).get("in_bag", false):
		bag_button.pressed.emit()
		await _wait(2.0)
		shot("放进虫包")
	if not farm._insect_entry(pick).get("in_bag", false): problem("详情里点“放进虫包”没放进去：%s" % str(farm.message))
	var practice = farm.insect_detail.find_child("detail_practice", true, false) if is_instance_valid(farm.insect_detail) else null
	if practice == null or practice.disabled:
		problem("详情里没有能点的“练习赛”")
	else:
		practice.pressed.emit()
	await _wait(1.5)
	if is_instance_valid(farm.modal) and farm.modal_kind == "insect_rename":
		shot("开打前问名字")
		await tap(KEY_ESCAPE)
		await _wait(1.0)
	if not farm.match_active:
		shot("练习赛没开成")
		problem("点了练习赛没开赛，提示：%s" % str(farm.message))
		if is_instance_valid(farm.modal): farm._close_modal()
		await _leave_box_and_home()
		return
	for pair in 4:
		var show = farm.battle_canvas
		if not farm.match_active or show == null or not is_instance_valid(show) or not ("phase" in show): break
		if str(show.phase) == "dispatch":
			shot("斗虫_摇签")
			var t := 0.0
			while show.lots.active() and t < 8.0:
				await _wait(0.25)
				t += 0.25
			await _wait(1.2)
			shot("斗虫_派虫")
			await tap(KEY_ENTER)  # 首次确认选中虫卡，再确认派出
			await _wait(0.5)
			if is_instance_valid(show) and show.phase == "dispatch": await tap(KEY_ENTER)
			await _wait(0.8)
		var w := 0.0
		while farm.match_active and is_instance_valid(farm.battle_canvas) and not str(farm.battle_canvas.phase) in ["prefight", "fight"] and w < 6.0:
			await _wait(0.25)
			w += 0.25
		if not farm.match_active: break
		show = farm.battle_canvas
		shot("斗虫_对决画面")
		w = 0.0
		while show.cutscene.active() and w < 6.0:
			await _wait(0.25)
			w += 0.25
		await _wait(0.8)
		if str(show.phase) == "prefight":
			shot("斗虫_开打前")
			await tap(KEY_ENTER)
			await _wait(0.5)
		var fought := 0.0
		while is_instance_valid(show) and str(show.phase) in ["prefight", "fight", "ending", "replay"] and fought < 200.0:
			if show.coach.active():
				shot("首次斗虫便签_" + show.coach.current())
				await tap(KEY_ENTER)
			await _wait(0.5)
			fought += 0.5
			if fought in [3.0, 8.0, 20.0, 45.0]: shot("斗虫_打斗_%d秒" % int(fought))
		print("PX 计时 练习赛第 %d 对打了 %.0f 秒" % [pair + 1, fought])
		w = 0.0
		while is_instance_valid(show) and str(show.phase) != "report" and farm.match_active and w < 12.0:
			await _wait(0.5)
			w += 0.5
		if not farm.match_active: break
		if not is_instance_valid(show) or show.phase != "report": break
		await _wait(1.0)
		shot("斗虫_战报")
		await _wait(2.5)
		await tap(KEY_ENTER)
		await _wait(1.2)
	var end_wait := 0.0
	while farm.match_active and end_wait < 6.0:
		await _wait(0.5)
		end_wait += 0.5
	if farm.match_active:
		problem("练习赛打完按回车回不到地图")
		return
	await _wait(1.5)
	shot("斗虫_回到地图")
	await settle(8.0)
	if is_instance_valid(farm.modal):
		shot("斗虫_结束后的窗口")
		farm._close_modal()
	await _leave_box_and_home()


## 合上虫子详情和虫箱（Esc，真按键），出门回农场。
func _leave_box_and_home() -> void:
	for i in 3:
		if is_instance_valid(farm.insect_detail) or is_instance_valid(farm.insect_box_view) or is_instance_valid(farm.modal):
			await tap(KEY_ESCAPE)
			await _wait(0.8)
	if is_instance_valid(farm.insect_box_view): problem("按 Esc 合不上虫箱")
	if str(farm.area) in ["home", "home_upstairs"]: await leave_room()
	await _wait(0.8)


func _write_logs() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(out_dir + "steps.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"steps": steps, "problems": problems, "frames": frames}, "\t"))
	f.close()
	var srt := ""
	for i in captions.size():
		var a: int = captions[i][0]
		var b: int = captions[i + 1][0] if i + 1 < captions.size() else frames
		srt += "%d\n%s --> %s\n%s\n\n" % [i + 1, _srt_time(a), _srt_time(maxi(b, a + 30)), captions[i][1]]
	var s := FileAccess.open(ProjectSettings.globalize_path(out_dir + "steps.srt"), FileAccess.WRITE)
	s.store_string(srt)
	s.close()


func _srt_time(frame: int) -> String:
	var ms := int(frame * 1000.0 / FPS)
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000]
