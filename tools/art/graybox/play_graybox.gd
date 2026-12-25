extends Node2D
## 商店街可走灰盒：只用色块，读 make_graybox.py 导出的格子数据，不接正式世界和存档。
## 镜头按星露谷：每格 16 世界单位、默认 4 倍，每格 64 屏幕像素（720p 约 20×11 格，1080p 约 30×17 格）。

const TILE := 16.0
const WALK_SPEED := 4.7 * TILE
const RUN_SPEED := 7.0 * TILE
const ZOOMS := [2.0, 3.0, 4.0, 6.0]
const FOOT := Vector2(10.0, 4.0)
const WALL_SHARE := 0.55
const COLORS := {
	".": Color("93c06c"), "F": Color("2f5a33"), "~": Color("4a8fc6"), "r": Color("c9a66b"), "b": Color("9a6b3c"),
	"p": Color("b9b5ab"), "y": Color("d8c08e"), "C": Color("5e4330"), "#": Color("93c06c"),
	"d": Color("80b05c"), "g": Color("8a6440"), "f": Color("93c06c"), "h": Color("3f6b35"),
}
const BLOCKING := "F~C#fh"

var map_key := "c"
var data: Dictionary
var W := 0
var H := 0
var blocked := PackedByteArray()
var font: SystemFont
var world: Node2D
var player: Node2D
var camera: Camera2D
var hud: Label
var hint: Label
var zoom_index := 2
var overview := false
var input_enabled := true
var _occluders: Array = []  # [节点, 遮挡矩形]
var _doors: Array = []  # [门前格, 名称]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_key = a.substr(6)
		if a == "--capture-only":
			input_enabled = false
	data = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/graybox/graybox_%s.json" % map_key))
	W = int(data.size[0])
	H = int(data.size[1])
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC"])
	var window := get_window()
	window.title = "商店街灰盒 · " + String(data.name)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_build_blocked()
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_build_buildings()
	_build_trees()
	_build_player()
	_build_overlay()
	_build_hud()
	queue_redraw()


func _build_blocked() -> void:
	blocked.resize(W * H)
	for y in H:
		var row: String = data.rows[y]
		for x in W:
			blocked[y * W + x] = 1 if BLOCKING.contains(row[x]) else 0


func _block_rect(x: int, y: int, w: int, h: int) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and xx < W and yy >= 0 and yy < H:
				blocked[yy * W + xx] = 1


func _build_buildings() -> void:
	for b in data.buildings:
		var x := int(b.x); var y := int(b.y); var w := int(b.w); var h := int(b.h)
		var wall := maxi(2, ceili(h * WALL_SHARE))
		_block_rect(x, y + h - wall, w, wall)
		var node := Node2D.new()
		node.position = Vector2(x * TILE, (y + h) * TILE)
		node.draw.connect(_draw_building.bind(node, b, wall))
		world.add_child(node)
		_occluders.append([node, Rect2(x * TILE, y * TILE, w * TILE, (h - 0.5) * TILE)])
		_doors.append([Vector2i(x + w / 2, y + h), String(b.name)])


func _draw_building(node: Node2D, b: Dictionary, wall: int) -> void:
	var w := float(b.w) * TILE
	var h := float(b.h) * TILE
	var roof := h - wall * TILE
	node.draw_rect(Rect2(0, -h, w, h), Color("e8e0cf"))
	node.draw_rect(Rect2(0, -h, w, roof), Color(b.color))
	node.draw_line(Vector2(0, -h + roof), Vector2(w, -h + roof), Color(0, 0, 0, 0.5), 1.0)
	node.draw_rect(Rect2(0, -h, w, h), Color("222222"), false, 1.0)
	var dx := int(b.w) / 2 * TILE
	node.draw_rect(Rect2(dx + 2, -TILE * 1.4, TILE - 4, TILE * 1.4), Color("3b2a1a"))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.25, 0.25))
	var label := String(b.name)
	node.draw_string(font, Vector2(0, (-h + roof + wall * TILE * 0.45) * 4), label, HORIZONTAL_ALIGNMENT_CENTER, w * 4, 22, Color("111111"))
	node.draw_set_transform(Vector2.ZERO)


func _build_trees() -> void:
	for t in data.trees:
		var tx := int(floor(t[0])); var ty := int(floor(t[1]))
		_block_rect(tx, ty, 1, 1)
		var node := Node2D.new()
		node.position = Vector2((tx + 0.5) * TILE, (ty + 1) * TILE)
		node.draw.connect(_draw_tree.bind(node))
		world.add_child(node)
		_occluders.append([node, Rect2((tx - 1.5) * TILE, (ty - 2.6) * TILE, 4 * TILE, 3 * TILE)])


func _draw_tree(node: Node2D) -> void:
	node.draw_rect(Rect2(-3, -TILE * 1.2, 6, TILE * 1.2), Color("6b4a2c"))
	node.draw_circle(Vector2(0, -TILE * 2.0), TILE * 1.7, Color("3d7a3c"))
	node.draw_arc(Vector2(0, -TILE * 2.0), TILE * 1.7, 0, TAU, 32, Color("24502a"), 1.0)


func _build_player() -> void:
	player = Node2D.new()
	player.position = (Vector2(data.start[0], data.start[1]) + Vector2(0.5, 0.9)) * TILE
	player.draw.connect(func() -> void:
		player.draw_rect(Rect2(-6, -28, 12, 28), Color("e03a3a"))
		player.draw_rect(Rect2(-5, -27, 10, 9), Color("f2c9a0")))
	world.add_child(player)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(W * TILE)
	camera.limit_bottom = int(H * TILE)
	player.add_child(camera)
	_apply_zoom()


func _build_overlay() -> void:
	var overlay := Node2D.new()
	overlay.z_index = 10
	overlay.draw.connect(func() -> void:
		overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.25, 0.25))
		for l in data.labels:
			overlay.draw_string_outline(font, Vector2(l.x, l.y) * TILE * 4, l.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color.BLACK)
			overlay.draw_string(font, Vector2(l.x, l.y) * TILE * 4, l.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
		for e in data.exits:
			var p := (Vector2(clampf(e.x, 1, W - 8), clampf(e.y, 2, H - 1))) * TILE * 4
			overlay.draw_string_outline(font, p, "→" + String(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color.BLACK)
			overlay.draw_string(font, p, "→" + String(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffe680")))
	add_child(overlay)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_font_override("font", font)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 5)
	layer.add_child(hud)
	hint = Label.new()
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -70
	hint.offset_left = -300
	hint.offset_right = 300
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(hint)


func _draw() -> void:
	for y in H:
		var row: String = data.rows[y]
		for x in W:
			var c: Color = COLORS.get(row[x], COLORS["."])
			if (x + y) % 2 == 0:
				c = c.darkened(0.035)
			draw_rect(Rect2(x * TILE, y * TILE, TILE, TILE), c)
			if row[x] == "C" and y > 0 and String(data.rows[y - 1])[x] != "C":
				draw_rect(Rect2(x * TILE, y * TILE, TILE, 3), Color("7d5c40"))
			elif row[x] == "g":
				for i in 3:
					draw_rect(Rect2(x * TILE, y * TILE + 2 + i * 5, TILE, 2), Color("6e4e30"))
			elif row[x] == "f":
				draw_rect(Rect2(x * TILE + 6, y * TILE + 2, 4, 12), Color("8a5a2b"))
				draw_rect(Rect2(x * TILE, y * TILE + 5, TILE, 3), Color("a0703a"))
			elif row[x] == "h":
				draw_circle(Vector2(x + 0.5, y + 0.4) * TILE, TILE * 0.62, Color("355d2d"))
	for p in data.get("props", []):
		var r := Rect2(p.x * TILE + 2, p.y * TILE + 2, p.w * TILE - 4, p.h * TILE - 4)
		draw_rect(r, Color("6d6d6d"))
		draw_rect(r, Color("333333"), false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.25, 0.25))
	for p in data.get("props", []):
		var at := Vector2(p.x * TILE, p.y * TILE - 1) * 4
		draw_string_outline(font, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color.BLACK)
		draw_string(font, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	for s in data.stairs:
		var r := Rect2(s[0] * TILE, s[1] * TILE, s[2] * TILE, s[3] * TILE)
		draw_rect(r, Color("a89a86"))
		for i in range(1, int(s[3]) * 3):
			draw_line(Vector2(r.position.x, r.position.y + i * TILE / 3.0), Vector2(r.end.x, r.position.y + i * TILE / 3.0), Color("7d6a55"), 1.0)


func is_blocked_at(p: Vector2) -> bool:
	var x := int(floor(p.x / TILE)); var y := int(floor(p.y / TILE))
	if x < 0 or y < 0 or x >= W or y >= H:
		return true
	return blocked[y * W + x] == 1


func _feet_free(pos: Vector2) -> bool:
	var r := Rect2(pos - Vector2(FOOT.x * 0.5, FOOT.y), FOOT)
	for c in [r.position, Vector2(r.end.x - 0.01, r.position.y), Vector2(r.position.x, r.end.y - 0.01), r.end - Vector2(0.01, 0.01)]:
		if is_blocked_at(c):
			return false
	return true


func _physics_process(delta: float) -> void:
	if input_enabled and not overview:
		var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
			if Input.is_physical_key_pressed(k[0]):
				dir += k[1]
		dir = dir.limit_length(1.0)
		var step := dir * (RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED) * delta
		var p := player.position
		if _feet_free(Vector2(p.x + step.x, p.y)):
			p.x += step.x
		if _feet_free(Vector2(p.x, p.y + step.y)):
			p.y += step.y
		player.position = p
	update_occlusion(delta)
	_update_hud()


func update_occlusion(delta: float) -> void:
	var body := Rect2(player.position - Vector2(6, 28), Vector2(12, 28))
	for o in _occluders:
		var node: Node2D = o[0]
		var target := 0.45 if (o[1] as Rect2).intersects(body) and player.position.y < node.position.y else 1.0
		node.modulate.a = move_toward(node.modulate.a, target, delta * 3.0)


func _update_hud() -> void:
	var t := Vector2i(int(player.position.x / TILE), int(player.position.y / TILE))
	var vp := get_viewport_rect().size
	var z: float = camera.zoom.x
	hud.text = "格 (%d, %d)　一屏 %.0f×%.1f 格　%s\nWASD 走　Shift 跑　滚轮缩放　M 全图　R 回起点　Esc 退出" % [
		t.x, t.y, vp.x / (TILE * z), vp.y / (TILE * z), "全图" if overview else "镜头 %d%%" % int(z / 4.0 * 100)]
	var text := ""
	for d in _doors:
		if (d[0] as Vector2i).distance_to(t) <= 1.0:
			text = String(d[1]) + " · 门口"
	for e in data.exits:
		if Vector2(e.x, e.y).distance_to(Vector2(t)) <= 3.0:
			text = "→ " + String(e.name)
	hint.text = text


func _apply_zoom() -> void:
	if overview:
		var vp := get_viewport_rect().size
		var z := minf(vp.x / (W * TILE), vp.y / (H * TILE))
		camera.zoom = Vector2(z, z)
		camera.position_smoothing_enabled = false
		camera.global_position = Vector2(W, H) * TILE * 0.5
		camera.top_level = true
		camera.limit_right = 1000000
		camera.limit_bottom = 1000000
	else:
		camera.top_level = false
		camera.position = Vector2.ZERO
		camera.position_smoothing_enabled = true
		camera.limit_right = int(W * TILE)
		camera.limit_bottom = int(H * TILE)
		camera.zoom = Vector2.ONE * ZOOMS[zoom_index]


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_index = mini(zoom_index + 1, ZOOMS.size() - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_index = maxi(zoom_index - 1, 0)
		_apply_zoom()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M:
				overview = not overview
				_apply_zoom()
			KEY_R:
				player.position = (Vector2(data.start[0], data.start[1]) + Vector2(0.5, 0.9)) * TILE
			KEY_F11:
				var win := get_window()
				win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_ESCAPE:
				get_tree().quit()


## 供截图和验收：从起点按真实脚底碰撞做格子连通，返回走不到的门口和出口。
func unreachable() -> Array:
	var seen := {}
	var start := Vector2i(int(data.start[0]), int(data.start[1]))
	var queue := [start]
	seen[start] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and not seen.has(n) and blocked[n.y * W + n.x] == 0:
				seen[n] = true
				queue.append(n)
	var bad := []
	for d in _doors:
		if not seen.has(d[0]):
			bad.append(d[1])
	for e in data.exits:
		if not seen.has(Vector2i(int(e.x), int(e.y))):
			bad.append("出口 " + String(e.name))
	return bad
