extends SceneTree
## 回归固定画面的公用部分（2026-11-20 验收会话建，清单见 docs/qa/回归清单.md）。
## 每段脚本 extends 本文件，实现 _main()；参数 -- out=<绝对目录>。画面存 <目录>/frames/*.png，
## 检查结果写 <目录>/checks.json（[{id, pass, what, value}]），逐帧数值写 <目录>/log.csv。
## 只读游戏、不改游戏数据文件；总入口 tools/qa/regression/run_regression.py 负责起 Godot、拼总览图、和上一轮对比。
## 镜头锁：在 farm 更新完镜头之后再把镜头摆到 goal（世界坐标），zoom > 0 时同时定倍率。
class CamLock extends Node:
	var farm
	var goal = null
	var zoom := 0.0
	func _init() -> void:
		process_priority = 1000
	func _process(_d: float) -> void:
		if farm == null or goal == null: return
		if zoom > 0.0: farm.camera.zoom = Vector2(zoom, zoom)
		farm.camera.position = goal
		farm.camera.force_update_scroll()

var out := ""
## true 时每帧藏起界面层和奶奶手记提示页，只看地图画面（光照、风车用）
var clean := false
var lock: CamLock
var checks: Array = []
var log_lines := PackedStringArray()
var farm
var frames := 0


func _initialize() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var i := s.find("=")
		if i > 0: a[s.substr(0, i)] = s.substr(i + 1)
	out = str(a.get("out", ProjectSettings.globalize_path("res://.test_runs/regression_shot/")))
	DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
	call_deferred("_run")


func _run() -> void:
	await _main()
	finish()


func _main() -> void:
	pass


## 每帧：窗口在屏幕外没焦点会被当成暂停，强制当成有焦点；不弹缩放提示。
func tick() -> void:
	if farm != null and is_instance_valid(farm):
		farm.focused = true
		farm._tools_hover_until = -1.0
		farm._show_tools(false)
		if clean:
			if farm.hud != null: farm.hud.visible = false
			for t in [farm.tip_panel, farm.tip_deco]:
				if is_instance_valid(t): t.visible = false
	root.size = Vector2i(1280, 720)
	frames += 1
	await process_frame


func wait(sec: float) -> void:
	for i in maxi(1, int(sec * 30.0)): await tick()


func now() -> float:
	return frames / 30.0


## 当前画面（1280×720，RGB8）。
func grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


func save(img: Image, name: String) -> void:
	img.save_png(out.path_join("frames").path_join(name + ".png"))


func check(id: String, ok: bool, what: String, value = null) -> void:
	checks.append({"id": id, "pass": ok, "what": what, "value": value})
	print("REG %s %s %s %s" % ["通过" if ok else "不通过", id, what, str(value)])


func logline(s: String) -> void:
	log_lines.append(s)


func finish() -> void:
	var f := FileAccess.open(out.path_join("checks.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(checks, "  "))
	f.close()
	if not log_lines.is_empty():
		var g := FileAccess.open(out.path_join("log.csv"), FileAccess.WRITE)
		g.store_string("\n".join(log_lines))
		g.close()
	print("REG 完 %.1f 秒（游戏时间），检查 %d 项" % [now(), checks.size()])
	quit(0)


## 开新档（女主“小满”），关掉开局弹窗、引导和剧情检查。
func new_farm(tag: String, gender := "female") -> bool:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://regression_%s/" % tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": gender, "farm": ""}
	var ok: bool = farm.start_new_game().get("ok", false)
	for i in 3:
		farm._close_modal()
		await wait(0.1)
	farm.guide.enabled = false
	farm.story_check = false
	lock = CamLock.new()
	lock.farm = farm
	farm.add_child(lock)
	return ok


## 换到某张图某个位置（格子坐标以外直接给世界坐标）。
func goto_area(area: String, at: Vector2, face := Vector2.DOWN) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(at)
	farm.player.position = at
	farm.player.facing = face
	farm.player.visible = true
	farm._sync_view(true)
	farm._update_camera()


## 逻辑画面到截图像素的倍数（工程按小分辨率拉伸到 1280×720 窗口）。
func stretch() -> Vector2:
	return Vector2(root.size) / root.get_visible_rect().size


## 世界坐标在截图上的像素位置。
func to_screen(world: Vector2) -> Vector2:
	return (farm.player.get_canvas_transform() * world) * stretch()


## 颜色亮度。
static func lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## 画面平均色（隔 4 像素取样）。
static func mean_color(img: Image, rect := Rect2i()) -> Color:
	if rect.size == Vector2i.ZERO: rect = Rect2i(Vector2i.ZERO, img.get_size())
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0
	for y in range(rect.position.y, rect.end.y, 4):
		for x in range(rect.position.x, rect.end.x, 4):
			var c := img.get_pixel(x, y)
			r += c.r; g += c.g; b += c.b; n += 1
	return Color(r / maxf(1, n), g / maxf(1, n), b / maxf(1, n))


## 场景里开着的全屏半透明遮罩（ColorRect，alpha > 0.05），用来查演出色调有没有漏到游戏里（“农场变黄昏”）。
func overlays() -> Array:
	var found := []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is ColorRect and n.is_visible_in_tree() and n.color.a > 0.05 and n.size.x >= 1000 and n.size.y >= 600:
			found.append("%s a=%.2f %s" % [n.get_path(), n.color.a, n.color.to_html(false)])
	return found
