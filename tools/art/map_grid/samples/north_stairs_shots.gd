extends SceneTree
## 北路石阶口试做截图（2026-11-22，方法分析第四节）：正式游戏里固定上午九点、春天，进商店街，
## 同一机位（格中心 48,20、镜头 4 倍、1920×1080）先拍正式版（完整、只留地形和人），再对内存里这张图做试做改动（north_stairs_trial.gd）
## 拍试做版和两头特写；主角站在石阶脚下作身高参照。另把试做前后的挡路表逐格比对、从台下沿可走格找上台的路，写进 walk.md。
## 要开窗口跑（不能 headless）：Godot_console --path . --script res://tools/art/map_grid/samples/north_stairs_shots.gd -- out=res://.test_runs/north_stairs/

const Trial := preload("res://tools/art/map_grid/samples/north_stairs_trial.gd")
const Stage2 := preload("res://tools/art/map_grid/samples/north_stairs_stage2.gd")
var stage := 1
const T := 16.0
var farm
var out_dir := "res://.test_runs/north_stairs/"
var tiles_dir := ""
const MAIN := Vector2(48, 20)
const ENDS := {"两头特写_西头": Vector2(8, 20), "两头特写_东头": Vector2(60, 20)}
const PLAYER_AT := Vector2(39.5, 25.0)        # 石阶东边的墙脚下（台下），身高参照
## 第三关：同一套岸块换到泉川上试拼（分屏 t07 河弯、t12 桥头的原机位），人站在石桥上作身高参照
const RIVER := {"t07_河弯": Vector2(73, 24.5), "t12_桥头": Vector2(85, 40.5)}
## 摆件和房前：斗虫塔、集会所两屏（原分屏机位），试做改动后带摆设拍
const FRONTS := {"t09_斗虫塔": Vector2(15, 40.5), "t10_集会所": Vector2(44, 40.5)}
## 第三关补图（主管 11-22：用户说只看到一小块）：整道北台从西头到东头连续四屏、北台往南到杂货店和集会所那一排各一屏、商店街全图
const TERRACE := [["北台连续_1_西头", Vector2(15, 20)], ["北台连续_2", Vector2(30, 20)], ["北台连续_3", Vector2(45, 20)], ["北台连续_4_东头", Vector2(59, 20)]]
const SOUTH := [["北台往南_杂货店", Vector2(27, 29)], ["北台往南_集会所", Vector2(46, 29)]]
## 全图拼接：镜头 4 倍一屏 30×16.875 格，100×80 格的图横 4 屏、竖 5 屏（最后一屏和前一屏重叠），按世界坐标拼
const FULL_X := [15.0, 45.0, 75.0, 85.0]
const FULL_Y := [8.4375, 25.3125, 42.1875, 59.0625, 71.5625]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("stage="): stage = int(arg.substr(6))
		if arg.begins_with("tiles="): tiles_dir = arg.substr(6)
	call_deferred("_run")


func _shot(name: String, cell: Vector2) -> void:
	farm.camera.zoom = Vector2(4, 4)
	farm.camera.position = cell * T
	farm.camera.position_smoothing_enabled = false
	farm.camera.force_update_scroll()
	farm.aim_target.modulate = Color(1, 1, 1, 0)   # 目标格的框别出现在截图里（游戏每帧会重新打开它，只能调透明）
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/north_stairs/save/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(float(540 - farm.session.view().minute), false)
	farm._sync_view()
	load("res://tools/art/map_format/map_env.gd").minute = 540
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	for tween in get_processed_tweens(): tween.kill()
	var pos := PLAYER_AT * T
	farm.session._area = "shop_street"
	farm.session.player_position = pos
	farm._apply_area()
	farm.player.position = pos
	farm._update_npcs()
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	farm.mouse_screen_position = Vector2(-9999, -9999)   # 鼠标悬停框别出现在截图里
	var m: Node2D = farm.tile_maps["shop_street"]
	if stage == 3:
		await _river(m)
		quit()
		return
	if stage == 7:   # 五法对比共用：同机位改前（正式图）两张
		await _shot("改前_带摆设", MAIN)
		Trial.hide_decor(m)
		await _shot("改前_只留地形和人", MAIN)
		quit()
		return
	if stage == 6:   # 五法对比“逐格贴图”：tiles= 文件夹里每格一张图（文件名 x33_y12.png 这样带格坐标，64×64），按坐标盖住地面和台地
		Trial.apply(m, false)   # 碰撞、台地通行、石阶口灯笼照北阶试做样例
		Stage2.apply(m)
		print("逐格贴图 ", _tiles(m, tiles_dir), " 张；图层顺序 ", m.get_children().map(func(c): return c.name))
		Trial.hide_decor(m)
		_hide_flat(m)
		await _shot("只留地形和人", MAIN)
		Trial.show_decor()
		_hide_flat(m)
		await _shot("带摆设", MAIN)
		quit()
		return
	if stage == 5:   # 第三关补图：连续四屏、往南两屏、河两处、北阶主屏（放大对比用），再把村民藏起来拍全图拼接块
		Trial.apply(m, false)
		print("第三关补图 ", Stage2.apply(m))
		for v in TERRACE: await _shot(v[0], v[1])
		for v in SOUTH: await _shot(v[0], v[1])
		for n in RIVER: await _shot("第三关_" + n, RIVER[n])
		await _shot("第三关_北阶主屏", MAIN)
		for id in farm.npc_nodes:
			if farm.npc_nodes[id] is CanvasItem: farm.npc_nodes[id].visible = false
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir.path_join("全图")))
		for j in FULL_Y.size():
			for i in FULL_X.size():
				await _shot("全图/块_%d_%d" % [j, i], Vector2(FULL_X[i], FULL_Y[j]))
		quit()
		return
	if stage == 4:   # 第三关四季版：试做屏和 t07 河弯，春夏秋冬同机位
		Trial.apply(m, false)
		print("第三关四季 ", Stage2.apply(m))
		for sn in ["spring", "summer", "autumn", "winter"]:
			print(sn, " ", Stage2.season(m, sn))
			for i in 3: await process_frame
			Stage2.hide_old_cliff(m)
			await _shot("四季_%s_北阶" % sn, MAIN)
			await _shot("四季_%s_t07河弯" % sn, RIVER["t07_河弯"])
		quit()
		return
	# 改前：正式版完整一张、只留地形和人一张
	await _shot("改前_正式版", MAIN)
	var before: PackedByteArray = m.blocked_grid()
	Trial.hide_decor(m)
	await _shot("改前_只留地形和人", MAIN)
	Trial.show_decor()
	if stage == 1:
		# 改后：现有崖套件、原岸块，只留地形和人
		var rep1: Dictionary = Trial.apply(m, true)
		await _shot("改后_只留地形和人", MAIN)
		for n in ENDS: await _shot(n, ENDS[n])
		farm.player.position = Vector2(36.5, 19.0) * T   # 台上一张：人站在石阶顶
		await _shot("改后_人在台上", MAIN)
		_walk_report(m, before, rep1)
		quit()
		return
	# 第二关：新订的米色石台地套件、北池石岸、墙脚投影（碰撞照第一关）
	var rep: Dictionary = Trial.apply(m, false)
	var info: Dictionary = Stage2.apply(m)
	print("第二关 ", info)
	await _shot("第二关_带摆设", MAIN)
	Trial.hide_decor(m)
	await _shot("第二关_只留地形和人", MAIN)
	for n in ENDS: await _shot("第二关_" + n, ENDS[n])
	farm.player.position = Vector2(36.5, 22.4) * T   # 人走到石阶中间
	await _shot("第二关_人在石阶上", MAIN)
	farm.player.position = Vector2(36.5, 19.0) * T
	await _shot("第二关_人在台上", MAIN)
	_walk_report(m, before, rep)
	quit()


func _river(m: Node2D) -> void:
	farm.player.position = Vector2(79.5, 42.0) * T
	for n in RIVER: await _shot("改前_" + n, RIVER[n])
	Trial.hide_decor(m)
	for n in RIVER: await _shot("改前_只留地形和人_" + n, RIVER[n])
	Trial.show_decor()
	Trial.apply(m, false)
	print("第三关 ", Stage2.apply(m))
	for n in RIVER: await _shot("改后_" + n, RIVER[n])
	for n in FRONTS: await _shot("改后_" + n, FRONTS[n])
	Trial.hide_decor(m)
	for n in RIVER: await _shot("改后_只留地形和人_" + n, RIVER[n])


## 逐格贴图：放在“高台”后面（盖住地面、水、台地石墙），摆设、人在它上面；贴地层（草斑、小花）在这个模式里一律不显示
func _tiles(m: Node2D, dir: String) -> int:
	var holder := Node2D.new()
	holder.name = "逐格贴图"
	m.add_child(holder)
	m.move_child(holder, m.get_node("高台").get_index() + 1)
	var re := RegEx.create_from_string("x(-?[0-9]+)_y(-?[0-9]+)[.]png$")
	var n := 0
	var d := DirAccess.open(dir)
	if d == null:
		push_error("逐格贴图：打不开文件夹 " + dir)
		return 0
	for f in d.get_files():
		var mt := re.search(f)
		if mt == null: continue
		var img := Image.load_from_file(dir.path_join(f))
		if img == null: continue
		var sp := Sprite2D.new()
		sp.texture = ImageTexture.create_from_image(img)
		sp.centered = false
		sp.scale = Vector2.ONE * (T / img.get_width())
		sp.position = Vector2(int(mt.get_string(1)), int(mt.get_string(2))) * T
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		holder.add_child(sp)
		n += 1
	return n


func _hide_flat(m: Node2D) -> void:
	for o in m.get_node("贴地").get_children():
		if o is CanvasItem: o.visible = false


## 挡路表比对和上下台的通路
func _walk_report(m: Node2D, before: PackedByteArray, rep: Dictionary) -> void:
	var after: PackedByteArray = rep.blocked
	var W: int = m.size.x
	var H: int = m.size.y
	var newly_blocked := []
	var newly_open := []
	for i in W * H:
		if before[i] == 0 and after[i] == 1: newly_blocked.append(Vector2i(i % W, i / W))
		if before[i] == 1 and after[i] == 0: newly_open.append(Vector2i(i % W, i / W))
	var lines := ["# 北路石阶口试做：通行核对", "", "撤掉的正式北坎件：%s" % ", ".join(rep.removed), "", "藏掉的层：%s" % ", ".join(rep.hidden), ""]
	lines.append("## 挡路表和正式版不一样的格")
	lines.append("")
	lines.append("- 新挡住 %d 格：%s" % [newly_blocked.size(), _runs(newly_blocked)])
	lines.append("- 新放开 %d 格：%s" % [newly_open.size(), _runs(newly_open)])
	# 从台下 (36,26) 能不能走到台上 (36,18)；把石阶三列堵上后还能不能走到（台上台下另有没有通口）
	var low := Vector2i(36, 26)
	var high := Vector2i(36, 18)
	lines.append("")
	lines.append("## 上下台")
	lines.append("")
	var path := _bfs(after, W, H, low, high, [])
	lines.append("- 台下 %s → 台上 %s：%s" % [low, high, ("走得通，%d 步，经过石阶格 %s" % [path.size(), path.filter(func(c): return c.y >= 21 and c.y <= 23)]) if not path.is_empty() else "走不通"])
	var sealed := []
	for c in Trial.STAIRS:
		for r in 3: sealed.append(c + Vector2i(0, r))
	var alt := _bfs(after, W, H, low, high, sealed)
	lines.append("- 把石阶三列堵上：%s" % ("还能走到（台上台下另有通口，要查）：经过 %s" % _runs(alt) if not alt.is_empty() else "走不到，石阶是这张图里唯一的上下口"))
	var f := FileAccess.open(out_dir.path_join("walk.md"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	print("\n".join(lines))


func _bfs(grid: PackedByteArray, W: int, H: int, a: Vector2i, b: Vector2i, extra_block: Array) -> Array:
	var prev := {a: a}
	var q := [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			var out := [c]
			while prev[c] != c:
				c = prev[c]
				out.push_front(c)
			return out
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H or prev.has(n) or grid[n.y * W + n.x] == 1 or n in extra_block: continue
			prev[n] = c
			q.append(n)
	return []


## 格子按行合并成“y 行 x 起～止”
func _runs(cells: Array) -> String:
	var rows := {}
	for c in cells: rows.get_or_add(c.y, []).append(c.x)
	var ys := rows.keys()
	ys.sort()
	var parts := []
	for y in ys:
		var xs: Array = rows[y]
		xs.sort()
		var s: int = xs[0]
		var p: int = xs[0]
		for x in xs.slice(1) + [99999]:
			if x != p + 1:
				parts.append("y%d x%d～%d" % [y, s, p] if s != p else "y%d x%d" % [y, s])
				s = x
			p = x
	return "；".join(parts)
