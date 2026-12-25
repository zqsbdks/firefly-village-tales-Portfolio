extends SceneTree
## 钓鱼旧特效重画的游戏内前后对比（2026-11-15）：开新档，
## screen：铺上全屏钓鱼的池塘背景（1280×720），照 fishing_screen.gd 的显示宽度画全屏警示、下潜、装死、脱钩、断线、完美纸片；
## map：站到新农场池塘边，照地图比例在水面上画地图警示、下潜、装死、脱钩、举鱼闪光、稀有鱼闪光。
## 每种画两帧（进度 0.3、0.55），横着排开。dir= 给特效图所在目录（含 fx.json），用来画旧图（git 里取出来的旧版本）或新图。
## 画法同 ui/components/fishing_fx.gd 的 draw：按 fx.json 的帧数取帧、按显示宽度等比缩放、锚点对准位置。不改任何玩法。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/capture_fishing_fx.gd -- out=<png> mode=screen|map [dir=<目录>]
const SCREEN := [["s_warn", 240.0], ["s_dive", 240.0], ["s_feint", 240.0], ["s_escape", 220.0], ["snap", 110.0], ["perfect", 200.0]]
const MAP := [["warn", 30.0], ["dive", 30.0], ["feint", 30.0], ["escape", 28.0], ["sparkle", 30.0], ["sparkle_rare", 32.0]]
var out := "res://.test_runs/fishing_fx.png"
var mode := "screen"
var dir := "res://assets/minigames/fishing/fx/"
var farm
var meta := {}
var tex := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("mode="): mode = a.substr(5)
		elif a.begins_with("dir="): dir = a.substr(4)
	call_deferred("_start")


func _load(name: String) -> void:
	var path := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	if meta.is_empty(): meta = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("fx.json")))
	tex[name] = ImageTexture.create_from_image(Image.load_from_file(path.path_join(name + ".png")))


func _draw_fx(ci: CanvasItem, name: String, at: Vector2, width: float, progress: float) -> void:
	var m: Dictionary = meta[name]
	var fw := float(m.size[0])
	var fh := float(m.size[1])
	var f := clampi(int(progress * int(m.frames)), 0, int(m.frames) - 1)
	var k := width / fw
	ci.draw_set_transform(at, 0.0, Vector2(k, k))
	ci.draw_texture_rect_region(tex[name], Rect2(-Vector2(float(m.anchor[0]), float(m.anchor[1])), Vector2(fw, fh)), Rect2(f * fw, 0, fw, fh))
	ci.draw_set_transform(Vector2.ZERO)


func _start() -> void:
	if mode != "map":
		await _screen()
		return
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://fishing_fx_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080) if mode == "map" else Vector2i(1280, 720)
	for i in 5: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	var list: Array = MAP if mode == "map" else SCREEN
	for e in list: _load(str(e[0]))
	if mode == "map":
		var pond := _pond_point()
		farm.session._area = "farm"
		farm.session.player_position = pond
		farm.player.position = pond
		farm._arrive({"ok": true})
		farm._update_camera()
		farm.player.visible = false  # 只借主角定镜头，人站在水里不好看，藏起来
		var n := Node2D.new()
		n.z_index = 50
		n.position = pond
		n.draw.connect(func():
			for i in list.size():
				for j in 2:
					_draw_fx(n, str(list[i][0]), Vector2(((i % 3) - 1) * 34.0 + (j - 0.5) * 16.0, -30.0 + (i / 3) * 34.0 + j * 12.0), float(list[i][1]), [0.3, 0.55][j]))
		farm.area_roots["farm"].add_child(n)
	else:
		var layer := CanvasLayer.new()
		layer.layer = 60
		farm.add_child(layer)
		var c := Control.new()
		c.size = Vector2(1280, 720)
		c.draw.connect(func():
			c.draw_texture_rect(load("res://assets/minigames/fishing/water_pond.png"), Rect2(Vector2.ZERO, Vector2(1280, 720)), false)
			for i in list.size():
				for j in 2:
					var col := i % 3
					var row := i / 3
					_draw_fx(c, str(list[i][0]), Vector2(220 + col * 420 + (j - 0.5) * 210, 200 + row * 330), float(list[i][1]) * 0.8, [0.3, 0.55][j]))
		layer.add_child(c)
	for i in 12: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
	print("FISHFX done ", out)
	quit()


## 全屏：不开游戏场景（游戏会改窗口缩放），直接按 1280×720 界面像素铺池塘背景、画特效
func _screen() -> void:
	root.size = Vector2i(1280, 720)
	for e in SCREEN: _load(str(e[0]))
	var bg := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/minigames/fishing/water_pond.png")))
	var c := Control.new()
	c.size = Vector2(1280, 720)
	c.draw.connect(func():
		c.draw_texture_rect(bg, Rect2(Vector2.ZERO, Vector2(1280, 720)), false)
		for i in SCREEN.size():
			for j in 2:
				_draw_fx(c, str(SCREEN[i][0]), Vector2(220 + (i % 3) * 420 + (j - 0.5) * 200, 220 + (i / 3) * 320), float(SCREEN[i][1]) * 0.8, [0.3, 0.55][j]))
	root.add_child(c)
	for i in 6: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
	print("FISHFX done ", out)
	quit()


## 农场上离家门口最近、四周 3 格都是水的一格（画特效的地方全在水面上）
func _pond_point() -> Vector2:
	var TM = load("res://runtime/tile_maps.gd")
	var World = load("res://runtime/clear_world.gd")
	var f: Dictionary = TM.facts("farm")
	var size: Vector2i = f.size
	var home := Vector2(f.points.get("家门口", Vector2(size) * 8.0))
	var best := home + Vector2(0, 96)
	var best_d := INF
	for y in size.y:
		for x in size.x:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
			if World.water_kind_at("farm", p) == "": continue
			var ok := true
			for d in [Vector2(-48, 0), Vector2(48, 0), Vector2(0, -32), Vector2(0, 32)]:
				if World.water_kind_at("farm", p + d) == "": ok = false
			if ok and p.distance_to(home) < best_d:
				best_d = p.distance_to(home)
				best = p
	return best
