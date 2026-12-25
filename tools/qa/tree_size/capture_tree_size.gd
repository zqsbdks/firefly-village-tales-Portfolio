extends SceneTree
## 树的大小对照截图（2026-11-15，主管派：用户问树的大小是不是照星露谷——星露谷的树约 3 格宽、5～6 格高，主角约 2 格高）。
## 同一处、同一个镜头拍两张：现在的大小（*_current）和放大后（*_enlarged）。放大：长成的野树、果树按“每种树长成那张图
## 不透明部分高 ≈ target 世界单位（默认 80，即 5 格）”等比放大，宽度跟着走、照实打印；三段幼苗（冒芽、小苗、小树）乘同种长成的树同一个倍数。
## 拍三处（1920×1080、默认缩放 DEFAULT_ZOOM，一格 = 64 屏幕像素；为了看清楚整个画面，截图时把界面层 farm.canvas 藏起来）：
##   farm_*        农场房子前的空地（房子、门前的路、竖路、牧棚在画面里）：一排替身——野树（麻栎）冒芽、小苗、小树、大树，主角，
##                 竖路，果树（苹果）大树、小树、树苗、发芽。替身照 farm.gd 现在的画法：农场上种的野树同 _sync_farm_trees
##                （冒芽用 WILD_SPROUT_ART，小苗、小树是大树图乘 WILD_STAGE_SCALE），果树用 farm_creature_art.gd 的 draw_tree。
##   farm_field_*  农场南边开局就有的三棵树（橡树＝麻栎、枫、杉，游戏里的真东西，不加替身），主角站在橡树右边一格。
##   forest_*      蝉时雨森林左下角：一片能砍的榉树林（地图里画的“美术_能砍的树”全部放大）、护林员小屋、通往农场出口的路、林缘；
##                 主角站在林子右边一棵树右边一格；小屋前加三段榉树幼苗替身（照野外的画法：冒芽是 WildMark 那张图，小苗、小树是大树图缩小）。
## 只在运行时改节点的 scale、加替身节点、藏界面层，不改游戏代码、数据和存档（新档存在 user://tree_size/）。
## 用法（要出画面，窗口放到屏幕外；在仓库根目录跑）：
##   Godot_v4.6.3-stable_win64_console.exe --path . --position -6000,-6000 --resolution 1920x1080 --script res://tools/qa/tree_size/capture_tree_size.gd [-- out=res://reports/tree_size_20261115/ target=80 hud]
##   hud：截图时不藏界面（快捷栏、时钟照常画）。打印 TREE 开头的行：每种树的不透明大小、倍数、放大后的宽高，镜头位置，画面里的大件摆设。

const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const CreatureArt = preload("res://ui/clear_farm/farm_creature_art.gd")

const WILD := "oak"        # 农场替身的野树（Map.WILD_SPECIES 的编号，图是 sawtooth_oak）
const FRUIT := "apple"     # 农场替身的果树
const FOREST := "cicada_forest"
const TILE := 16.0

var farm
var out_dir := "res://reports/tree_size_20261115/"
var target := 80.0
var keep_hud := false
var _rects := {}           # 图路径 → 不透明范围（源像素）
var scaled: Array = []     # [节点, 现在的 scale, 放大倍数]
var stand_ins: Array = []  # 本处加的替身（拍完删掉）
## 幼苗画法读 farm.gd 现在的常量（名字改了就用 2026-11-15 的值）
var sprout_art := "res://assets/items/ftree_stages/ftree_01_stages_1_map_sprout.png"
var stage_scale := {"sapling": 0.4, "young": 0.7}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("target="): target = float(a.substr(7))
		elif a == "hud": keep_hud = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _frames(n: int) -> void:
	for i in n: await process_frame


func _start() -> void:
	# 项目设置把窗口覆盖成 1280×720；按 1080p 看（一格 64 屏幕像素），开游戏前后各设一次窗口（同 tools/art/audit/capture_audit.gd）。
	root.size = Vector2i(1920, 1080)
	await _frames(3)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://tree_size/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tree_size/"))
	root.add_child(farm)
	await _frames(10)
	root.size = Vector2i(1920, 1080)
	await _frames(5)
	print("TREE 开新档 ", farm.start_new_game().get("ok", false))
	var consts: Dictionary = farm.get_script().get_script_constant_map()
	sprout_art = str(consts.get("WILD_SPROUT_ART", sprout_art))
	stage_scale = consts.get("WILD_STAGE_SCALE", stage_scale)
	print("TREE 幼苗画法 冒芽图 %s 小苗、小树按大树缩 %s" % [sprout_art, stage_scale])
	farm._close_modal()
	farm.guide.enabled = false
	farm.session.advance_time(240.0, false)  # 上午 10 点，日光不偏色
	farm._sync_view()
	await _frames(5)
	_measure()
	await _farm_house()
	await _farm_field()
	await _forest()
	print("TREE 完 图在 ", ProjectSettings.globalize_path(out_dir))
	quit()


# ---------------------------------------------------------------- 量大小

func _used(tex: Texture2D) -> Rect2i:
	var key := tex.resource_path
	if not _rects.has(key): _rects[key] = tex.get_image().get_used_rect()
	return _rects[key]


## 长成那张图放大到不透明部分高 target 世界单位的倍数（图按 1/4 画：世界单位 = 源像素 ÷ 4）。
func _factor(tex: Texture2D) -> float:
	return target / (_used(tex).size.y / 4.0)


## 一张图按 scale（世界单位 / 源像素）画出来的不透明大小：“宽×高 世界 = 宽×高 格”。
func _size_text(tex: Texture2D, scale: float) -> String:
	var s := Vector2(_used(tex).size) * scale
	return "%.1f×%.1f 世界 = %.2f×%.2f 格" % [s.x, s.y, s.x / TILE, s.y / TILE]


func _line(label: String, tex: Texture2D, scale: float, k: float) -> void:
	var r := _used(tex)
	print("TREE 尺寸 %s %s 不透明 %d×%d 源像素 → 现在 %s；倍数 %.3f → 放大后 %s" % [label, tex.resource_path.get_file(), r.size.x, r.size.y, _size_text(tex, scale), k, _size_text(tex, scale * k)])


func _wild_path(art: String) -> String:
	var path := "res://assets/map_world/%s/wildtree_%s.png" % [farm._art_season(), art]
	return path if ResourceLoader.exists(path) else "res://assets/map_world/spring/wildtree_%s.png" % art


func _measure() -> void:
	# 界面按 640×360 整数倍放大（farm.gd _enter_tree）：1080p 是 3 倍，再乘镜头缩放
	var stretch := floorf(minf(root.size.x / float(root.content_scale_size.x), root.size.y / float(root.content_scale_size.y)))
	print("TREE 窗口 %s 界面放大 %d 倍 镜头缩放 %.4f 一格 %.1f 屏幕像素 季节 %s 目标高 %.0f 世界单位（%.2f 格）" % [root.size, int(stretch), farm.view_zoom, TILE * farm.view_zoom * stretch, farm._art_season(), target, target / TILE])
	var kinds: Array = Map.WILD_SPECIES.keys()
	kinds.sort()
	for kind in kinds:
		var tex: Texture2D = load(_wild_path(str(Map.WILD_SPECIES[kind].art)))
		var k := _factor(tex)
		_line("野树 %s 大树" % kind, tex, 0.25, k)
		if kind in [WILD, "zelkova"]:
			_line("野树 %s 冒芽（WILD_SPROUT_ART）" % kind, load(sprout_art), 0.25, k)
			_line("野树 %s 小苗（大树×%.1f）" % [kind, float(stage_scale.get("sapling", 1.0))], tex, 0.25 * float(stage_scale.get("sapling", 1.0)), k)
			_line("野树 %s 小树（大树×%.1f）" % [kind, float(stage_scale.get("young", 1.0))], tex, 0.25 * float(stage_scale.get("young", 1.0)), k)
	var mature := CreatureArt.tree_texture(FRUIT, 1.0, farm._art_season())
	if mature == null: print("TREE 果树 %s 没有图" % FRUIT)
	for g in ([1.0, 0.8, 0.5, 0.1] if mature != null else []):
		var tex := CreatureArt.tree_texture(FRUIT, g, farm._art_season())
		if tex != null: _line("果树 %s 长了%d成" % [FRUIT, int(g * 10)], tex, CreatureArt.PIXEL, _factor(mature))
	# 主角：走路图朝下站姿那一格（各层合起来）的不透明范围
	var walk: Dictionary = farm.player.hero.get("walk", {})
	var u := Rect2i()
	for layer in walk:
		var r: Rect2i = walk[layer].get_image().get_region(Rect2i(0, 0, 96, 128)).get_used_rect()
		if r.size.x > 0: u = r if u.size.x == 0 else u.merge(r)
	print("TREE 尺寸 主角 朝下站姿 不透明 %d×%d 源像素 = %.2f×%.2f 世界 = %.2f×%.2f 格" % [u.size.x, u.size.y, u.size.x / 4.0, u.size.y / 4.0, u.size.x / 64.0, u.size.y / 64.0])


# ---------------------------------------------------------------- 摆位、截图

## 测试用的瞬移（同 tests/clear_farm/test_clear_farm_ui.gd 的 goto）：换图、放人、朝下、默认缩放、镜头跟人。
func _place(area: String, pos: Vector2) -> void:
	farm._close_modal()
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = pos
	farm.player.facing = Vector2.DOWN
	farm.player.moving = false
	farm.view_zoom = farm.DEFAULT_ZOOM
	farm.overview = false
	farm._update_camera()


func _apply(enlarged: bool) -> void:
	for e in scaled:
		if is_instance_valid(e[0]): e[0].scale = Vector2.ONE * float(e[1]) * (float(e[2]) if enlarged else 1.0)


func _quiet() -> void:
	if is_instance_valid(farm.area_banner): farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false
	farm.message_time = 0.0
	farm.key_help_until = 0.0
	farm.story_check = false
	if is_instance_valid(farm.story_view): farm.story_view.skip_all()
	farm.player.facing = Vector2.DOWN
	farm.player.moving = false
	if farm.canvas != null: farm.canvas.visible = keep_hud
	farm._hud_dirty = true


func _shot(name: String, enlarged: bool) -> void:
	for i in 25:
		_quiet()
		_apply(enlarged)  # 每帧都设一次：游戏自己同步野树时会把 scale 改回去
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("TREE 截图 %s %s 地图=%s 人=%s 镜头中心=%s 缩放=%s" % [name, img.get_size(), farm.area, farm.player.position, farm.camera.get_screen_center_position(), farm.camera.zoom])


## 镜头框住的世界范围。
func _view_rect() -> Rect2:
	var size: Vector2 = farm.get_viewport_rect().size / farm.camera.zoom
	return Rect2(farm.camera.get_screen_center_position() - size / 2.0, size)


## 画面里的大件摆设（不透明部分高 ≥ 100 源像素）按图归类打印：几件、不透明大小、放没放大。
func _report_view(area: String) -> void:
	var view := _view_rect()
	print("TREE 画面 %s 世界范围 %s（%.1f×%.1f 格）" % [area, view, view.size.x / TILE, view.size.y / TILE])
	var big := {}
	var stack: Array = [farm.tile_maps[area]] if farm.tile_maps.has(area) else []
	while not stack.is_empty():
		var n = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is Sprite2D) or n.texture == null or not n.is_visible_in_tree(): continue
		var r := _used(n.texture)
		if r.size.y < 100: continue
		var xf: Transform2D = n.get_global_transform()
		if not view.intersects(xf * n.get_rect()): continue
		var key := "%s|%s|%.3f" % [String(n.name).rstrip("_0123456789"), n.texture.resource_path.get_file(), xf.get_scale().x]
		if not big.has(key): big[key] = [0, n.texture, xf.get_scale().x]
		big[key][0] += 1
	for key in big:
		var p: PackedStringArray = key.split("|")
		print("TREE 画面里 %s ×%d %s 按 %.3f 画 → %s" % [p[0], big[key][0], p[1], big[key][2], _size_text(big[key][1], big[key][2])])


# ---------------------------------------------------------------- 替身

## 农场上种的野树的样子（同 farm.gd 的 _sync_farm_trees）：树脚在格子中心往下 6，图里不透明部分的底边对脚。
func _farm_wild(parent: Node, tile: Vector2i, stage: String, art: String, k: float) -> void:
	var path: String = sprout_art if stage == "sprout" else _wild_path(art)
	var tex: Texture2D = load(path)
	var used := _used(tex)
	var s := Sprite2D.new()
	s.name = "TreeSize_%s_%s" % [art, stage]
	s.texture = tex
	s.centered = false
	s.offset = -Vector2(used.position.x + used.size.x / 2.0, used.end.y - 2)
	s.position = Map.tile_center(tile) + Vector2(0, 6)
	parent.add_child(s)
	var base := 0.25 * float(stage_scale.get(stage, 1.0))
	stand_ins.append(s)
	scaled.append([s, base, k])


## 野外的样子（同 farm.gd 的 _sync_wild_sprites）：小苗、小树是地图里那棵树的图缩小，冒芽另放一张图（WildMark），都是图的底边正中对脚。
func _map_wild(parent: Node, foot: Vector2, stage: String, tree_tex: Texture2D, k: float) -> void:
	var tex: Texture2D = load(sprout_art) if stage == "sprout" else tree_tex
	var s := Sprite2D.new()
	s.name = "TreeSize_%s_%s" % [tree_tex.resource_path.get_file().get_basename(), stage]
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = foot
	parent.add_child(s)
	var base := 0.25 * float(stage_scale.get(stage, 1.0))
	stand_ins.append(s)
	scaled.append([s, base, k])


## 果树（同 farm.gd 的 _draw_orchard：树脚在格子中心往下 6，按长了几成取发芽、树苗、小树、长成的图），不结果。
func _fruit(parent: Node, tile: Vector2i, grown: float, k: float) -> void:
	var n := Node2D.new()
	n.name = "TreeSize_%s_%d" % [FRUIT, int(grown * 10)]
	n.position = Map.tile_center(tile) + Vector2(0, 6)
	n.draw.connect(func(): CreatureArt.draw_tree(n, FRUIT, grown, farm._art_season(), 0, null))
	parent.add_child(n)
	stand_ins.append(n)
	scaled.append([n, 1.0, k])


func _clear_stand_ins() -> void:
	for n in stand_ins:
		if is_instance_valid(n): n.queue_free()
	stand_ins.clear()
	scaled.clear()


# ---------------------------------------------------------------- 三处

## ① 农场房子前：第 20 行一排（门前的路在第 45～46 列、竖路在第 59～60 列，门在 46,16），主角站在麻栎大树右边一格。
func _farm_house() -> void:
	_clear_stand_ins()
	var parent: Node = farm.area_roots[World.FARM]
	var art := str(Map.WILD_SPECIES[WILD].art)
	var kw := _factor(load(_wild_path(art)))
	var kf := _factor(CreatureArt.tree_texture(FRUIT, 1.0, farm._art_season()))
	var row := 20
	_farm_wild(parent, Vector2i(48, row), "sprout", art, kw)
	_farm_wild(parent, Vector2i(50, row), "sapling", art, kw)
	_farm_wild(parent, Vector2i(53, row), "young", art, kw)
	_farm_wild(parent, Vector2i(56, row), "tree", art, kw)
	_fruit(parent, Vector2i(62, row), 1.0, kf)
	_fruit(parent, Vector2i(66, row), 0.8, kf)
	_fruit(parent, Vector2i(69, row), 0.5, kf)
	_fruit(parent, Vector2i(71, row), 0.1, kf)
	print("TREE 农场房子前 替身：野树 %s 第 %d 行 48（冒芽）、50（小苗）、53（小树）、56（大树）列，倍数 %.3f；果树 %s 62（长成）、66（小树）、69（树苗）、71（发芽）列，倍数 %.3f" % [art, row, kw, FRUIT, kf])
	# 主角站在大树右边一格、比树脚低 1（排在树前面）
	_place(World.FARM, Map.tile_center(Vector2i(57, row)) + Vector2(0, 7))
	await _shot("farm_current", false)
	_report_view(World.FARM)
	await _shot("farm_enlarged", true)
	_clear_stand_ins()


## ② 农场南边开局的三棵树（游戏里的 Prop，不加替身）：主角站在离 (50,45) 最近那棵橡树右边一格。
func _farm_field() -> void:
	_clear_stand_ins()
	var oak := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		var p = farm.obstacle_props[tile]
		if not is_instance_valid(p) or not p.visible or not str(p.kind) in Map.TREE_KINDS or p.texture == null: continue
		scaled.append([p, p.scale.x, _factor(p.texture)])
		print("TREE 农场开局的树 %s 格 %s 脚 %s 图 %s 倍数 %.3f" % [p.kind, tile, p.position, p.texture.resource_path.get_file(), _factor(p.texture)])
		if str(p.kind) == "oak" and (oak.x < 0 or Vector2(tile).distance_to(Vector2(50, 45)) < Vector2(oak).distance_to(Vector2(50, 45))): oak = tile
	if oak.x < 0:
		print("TREE 农场上没有开局的橡树，跳过 farm_field")
		return
	_place(World.FARM, farm.obstacle_props[oak].position + Vector2(16, 1))
	await _shot("farm_field_current", false)
	_report_view(World.FARM)
	await _shot("farm_field_enlarged", true)
	_apply(false)
	scaled.clear()


## ③ 蝉时雨森林左下角：主角站在离 (408,1358) 最近那棵能砍的树右边一格；小屋前第 86 行加三段幼苗替身（同这片林子的树种）。
func _forest() -> void:
	_clear_stand_ins()
	var parent: Node = farm.area_roots[FOREST]
	var near: Sprite2D = null
	for o in parent.get_children():
		if not (o is Sprite2D and String(o.name).begins_with("美术_能砍的树") and o.texture != null): continue
		scaled.append([o, o.scale.x, _factor(o.texture)])
		if near == null or o.position.distance_to(Vector2(408, 1358)) < near.position.distance_to(Vector2(408, 1358)): near = o
	if near == null:
		print("TREE 森林里没找到能砍的树，跳过")
		return
	var k := _factor(near.texture)
	print("TREE 森林 能砍的树精灵 %d 棵（全部放大，按各自的图算倍数）；主角旁边那棵 %s %s 脚 %s 倍数 %.3f" % [scaled.size(), near.name, near.texture.resource_path.get_file(), near.position, k])
	for e in [[30, "sprout"], [32, "sapling"], [35, "young"]]:
		_map_wild(parent, Map.tile_center(Vector2i(int(e[0]), 86)) + Vector2(0, 6), str(e[1]), near.texture, k)
	print("TREE 森林 幼苗替身 第 86 行 30（冒芽）、32（小苗）、35（小树）列，倍数 %.3f" % k)
	_place(FOREST, near.position + Vector2(16, 2))
	await _shot("forest_current", false)
	_report_view(FOREST)
	await _shot("forest_enlarged", true)
	_apply(false)
	_clear_stand_ins()
