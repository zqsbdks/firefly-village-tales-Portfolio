extends SceneTree
## 野树幼苗三阶段、开局树苗、浅滩找虫点的游戏内截图（2026-11-15 接入，美术批次 art_work/wild_sprouts_20261115/）。
## 正式界面开新档（第一天固定晴），1920×1080（一格 64 屏幕像素），存到 reports/sapling_wire_20261115/：
##   野外三阶段_春.png、野外三阶段_冬.png：野外一片林子里砍出一块空地，两排各三棵并排长到芽、小苗、小树
##     （前排是地图上这片的树种，后排当作种了枫、银杏、柿这些阔叶树），冬天那张把季节换成冬天（地图、树一起换）；
##   开局树苗_春.png（加一张开局树苗_冬.png）：开局农场树苗最密的一块；
##   浅滩点.png：今天地图上一处在岸上的浅滩找虫点；浅滩点_桥面照旧水纹.png：落在桥面、栈道上的那种（照旧画水纹，刷点规则的遗留问题）。
## 季节是改界面拿到的视图（state.season）再按界面换季那条路走一遍，不动存档；截图时停掉界面的帧处理，免得时钟一走又同步回春天。
## 用法：Godot_v4.6.3-stable_win64_console.exe --path . --position -6000,-6000 -s res://tools/qa/wild_stages/capture_wild_stages.gd
##   （要窗口渲染，不能加 --headless；新目录先 --import）
const OUT := "res://reports/sapling_wire_20261115/"
## 依次找这几张图里能并排放三棵的地方（蝉时雨森林是榉树林）
const WILD_AREAS := ["cicada_forest", "hinata_slope", "jizo_path"]
const BACK_ROW := ["maple", "ginkgo", "persimmon"]
var farm
var wild_area := ""


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://sapling_wire_shot_%d/" % OS.get_process_id()
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)  # 上午十点，亮
	farm._sync_view(true)
	farm.set_process(false)
	await _wild_stages()
	await _farm_saplings()
	await _shallow()
	print("SHOT done")
	quit()


func _go(area: String, at: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._update_camera()
	await create_timer(0.6).timeout  # 切图的黑幕 0.3 秒淡出（补间，不靠界面的帧处理）


func _shot(name: String) -> void:
	farm._update_camera()
	# 界面帧处理停着，顶栏的地名、季节不会自己重画
	farm.hud.queue_redraw()
	farm.hud_values.queue_redraw()
	farm.hud_hint.queue_redraw()
	for i in 6: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name))
	print("SHOT ", OUT + name)


## 界面换季：照同步视图时季节变了那条路（地图、开局的树和树苗、野树一起换），不动存档。
func _season(s: String) -> void:
	farm._sync_prev_season = farm._art_season()
	farm.state["season"] = s
	farm._sync_view_apply()
	for i in 4: await process_frame


## 一排三棵：脚底差不多一样高（±4）、往右一棵隔 28～64 单位（小树宽 25～32，不叠在一起）。
## 返回所有排法，按 [分数, [甲, 乙, 丙]] 从好到差：间隔越均匀越好，给了 near_x 再看中间那棵离它多近。
func _rows_of_three(sprites: Dictionary, skip: Array = [], below: float = INF, above: float = -INF, near_x: float = NAN) -> Array:
	var keys: Array = sprites.keys().filter(func(k): return not k in skip and sprites[k].position.y < below and sprites[k].position.y > above)
	var out := []
	for a in keys:
		var pa: Vector2 = sprites[a].position
		var same: Array = keys.filter(func(k): return absf(sprites[k].position.y - pa.y) <= 4.0 and sprites[k].position.x - pa.x >= 28.0)
		for b in same:
			var pb: Vector2 = sprites[b].position
			if pb.x - pa.x > 64.0: continue
			for c in same:
				var pc: Vector2 = sprites[c].position
				if pc.x - pb.x < 28.0 or pc.x - pb.x > 64.0: continue
				out.append([absf((pb.x - pa.x) - (pc.x - pb.x)) + (0.0 if is_nan(near_x) else absf(pb.x - near_x)), [a, b, c]])
	out.sort_custom(func(p, q): return p[0] < q[0])
	return out


## 前排一排三棵，后排在它上面 30～90 单位、x 差不多对着的另一排三棵；优先挑有后排的，都没有就只要前排。
func _rows(sprites: Dictionary) -> Array:
	var fronts := _rows_of_three(sprites)
	if fronts.is_empty(): return []
	for pick in fronts.slice(0, 60):
		var front: Array = pick[1]
		var y: float = sprites[front[0]].position.y
		var backs := _rows_of_three(sprites, front, y - 30.0, y - 90.0, sprites[front[1]].position.x)
		if not backs.is_empty() and float(backs[0][0]) < 24.0: return [front, backs[0][1]]
	return [fronts[0][1], []]


func _wild_stages() -> void:
	var sprites := {}
	var rows := []
	for area in WILD_AREAS:
		sprites = farm._wild_sprites_of(area)
		rows = _rows(sprites)
		if not rows.is_empty():
			wild_area = area
			break
	if rows.is_empty():
		push_error("找不到并排的三棵树")
		return
	var front: Array = rows[0]
	var back: Array = rows[1]
	var stages := ["sprout", "sapling", "young"]
	var wild := {}
	var box := Rect2(sprites[front[0]].position, Vector2.ZERO)
	for i in front + back: box = box.expand(sprites[i].position)
	# 空地：这几棵周围的树都砍光（往下多砍两排，人站在空地上不被挡住）
	for i in sprites:
		if box.grow_individual(48.0, 48.0, 48.0, 110.0).has_point(sprites[i].position): wild["%s|%d" % [wild_area, i]] = {"stage": "empty", "hits": 0}
	for k in 3:
		wild["%s|%d" % [wild_area, front[k]]] = {"stage": stages[k], "hits": 0}
		if k < back.size(): wild["%s|%d" % [wild_area, back[k]]] = {"stage": stages[k], "hits": 0, "species": BACK_ROW[k]}
	print("野外 ", wild_area, " 前排 ", front.map(func(i): return [i, sprites[i].position, farm.World.wood(wild_area).get(i, "")]), " 后排 ", back.map(func(i): return [i, sprites[i].position]))
	farm.state["wild"] = wild
	farm._sync_wild()
	await _go(wild_area, Vector2(box.get_center().x - 20.0, box.end.y + 40.0))
	farm.state["wild"] = wild
	farm._sync_wild()
	await _shot("野外三阶段_春.png")
	await _season("winter")
	farm.state["wild"] = wild
	farm._sync_wild()
	await _shot("野外三阶段_冬.png")
	await _season("spring")
	farm.state["wild"] = {}
	farm._sync_wild()


## 开局农场：找树苗最密的一块站过去。
func _farm_saplings() -> void:
	var saplings := []
	for tile in farm.obstacle_props:
		var p = farm.obstacle_props[tile]
		if is_instance_valid(p) and p.kind == "sapling" and p.visible: saplings.append(p)
	if saplings.is_empty():
		push_error("开局农场没有树苗")
		return
	var best: Vector2 = saplings[0].position
	var most := 0
	for p in saplings:
		var n := saplings.filter(func(q): return absf(q.position.x - p.position.x) < 200.0 and absf(q.position.y - p.position.y) < 110.0).size()
		if n > most:
			most = n
			best = p.position
	print("树苗 ", saplings.size(), " 棵，镜头里约 ", most, " 棵")
	await _go("farm", best + Vector2(0, 20))
	await _shot("开局树苗_春.png")
	await _season("winter")
	await _shot("开局树苗_冬.png")
	await _season("spring")


## 浅滩点：每天挑哪几处随存档种子变，截图固定从候选点（会话的 _shore_spots）里挑：千年杉林河岸边一处（画新图），
## 青叶峡桥面上一处（照旧画水纹，刷点规则的遗留问题）；只在界面的视图里摆出来，不动会话。
const SHALLOW_SHOTS := [["cedar_forest", Vector2(552, 552), "浅滩点.png", true], ["aoba_gorge", Vector2(776, 712), "浅滩点_桥面照旧水纹.png", false]]
func _shallow() -> void:
	for shot in SHALLOW_SHOTS:
		var area: String = shot[0]
		var best := Vector2.INF
		for p in farm.session._shore_spots(area):
			var here := {"area": area, "x": p.x, "y": p.y}
			if farm._shallow_pool_here(here) != bool(shot[3]): continue
			if best == Vector2.INF or p.distance_to(shot[1]) < best.distance_to(shot[1]): best = p
		if best == Vector2.INF:
			push_error("%s 没有合适的浅滩候选点" % area)
			continue
		print("浅滩点 ", area, " ", best, " 画", "新图" if shot[3] else "水纹")
		await _go(area, best + Vector2(-36, 26))
		var spots: Array = farm.state.get("search_spots", []).filter(func(s): return str(s.kind) != "shallow")
		spots.append({"id": "%s|shallow|shot" % area, "kind": "shallow", "area": area, "x": best.x, "y": best.y, "available": true})
		farm.state["search_spots"] = spots
		farm._sync_dynamic_markers()
		await _shot(str(shot[2]))
