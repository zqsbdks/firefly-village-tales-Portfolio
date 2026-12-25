extends SceneTree
## 户外图摆设细查（2026-11-22 商店街返工，主管：拼接是缝、东西互相重叠、树挡房子、牌子挡塔）。各图通用：
##   Godot_console --headless --path . --script res://tools/qa/map_overlap_check.gd -- map=<图编号> [out=<报告.md>]
## 查三样，按每件素材实际不透明的像素算（不是包围盒）：
## 1. 重叠：摆设层、桥码头层所有单件图和石垣横条两两之间，不透明像素重叠超过 THRESHOLD 个采样点（1 世界单位一个）的列出来。
##    不算的：边上林子里的树和林缘灌木之间（成片的林子本来就是树冠连成一片，脚底都在布局的林子、灌木格上）；挂在别的东西身上的动画小件。
## 2. 挡房子正面：比人高的东西（不透明部分高过 TALL 单位）脚底在房子前面（比房子底边靠南），又和房子的图重叠的。
## 3. 门前：每扇门往南 FRONT_ROWS 行、左右各一列的格子里有任何摆设脚底的；房子正面往南 TALL_ROWS 行、房子宽度内有比人高的东西脚底的。
## 4. 比例尺（2026-11-22 用户：“石灯笼一个大一个小，之前不是已经把比例尺定好了吗”）：图名对得上 config/outdoor_scale.json
##    map_object_models 的，画面大小（可见外框 × 缩放）要等于按型号装框的大小（宽高进 ±8%；原图长宽比装不进框的按装框摆、另列“要重画”）；
##    同一型号或同一张图、相距 PAIR_CELLS 格以内的（成对、成排摆的）大小必须一样；map_pair_same_image 里的型号（石灯笼、路灯、长椅……）不能混用两张图；
##    既没型号、也不在 map_object_exempt（房子、树、灌木、篱笆、地标……）里的，列成“比例尺里没写的”，交主管定（不算问题）。
## 另外把游戏运行时才摆上的件（塔前告示木牌，游戏里按“告示板”型号装框）按 ui/clear_farm/farm.gd 里的位置补进来一起查。
## 退出码：有问题 1，没问题 0。

const TileMaps := preload("res://runtime/tile_maps.gd")
const Ruler := preload("res://ui/components/outdoor_scale.gd")
const PAIR_CELLS := 8.0       # 同类东西相距这么多格以内算成对、成排
const T := 16.0
const THRESHOLD := 6          # 重叠采样点（1 单位一个）超过这么多才算
const TALL := 28.0            # 比人高（成人约 1.8 格 ≈ 28.8 单位）
const FRONT_ROWS := 2         # 门前空出几行
const TALL_ROWS := 4          # 房子正面往南几行不放高物
const FOREST := "fb"          # 布局里林子、灌木格（林子成片的树、林缘灌木在这些格上，彼此重叠不算）

var items := []
var rows: Array = []
var lines := []
var problems := 0


func _initialize() -> void:
	var map_id := "shop_street"
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="): map_id = a.substr(4)
		if a.begins_with("out="): out = a.substr(4)
	var layout := "res://tools/art/map_grid/layouts/%s.json" % map_id
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout)) if FileAccess.file_exists(layout) else {}
	rows = data.get("rows", [])
	var m: Node = load(TileMaps.MAPS[map_id].scene).instantiate()
	for layer in ["摆设", "桥码头"]:
		for o in m.get_node(layer).get_children():
			_collect(o)
	_runtime_extras(map_id)
	_check_overlaps()
	_check_houses(data)
	_check_scale()
	var head := "# %s 摆设细查：%d 个问题（重叠、挡房子正面、门前）\n\n共 %d 件。\n\n" % [map_id, problems, items.size()]
	var text := head + "\n".join(lines) + "\n"
	print(text)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(text)
	m.free()
	quit(1 if problems > 0 else 0)


## 一件东西：名字、图、世界坐标下的画面矩形（图片左上角、每源像素多大）、脚底格、不透明的世界矩形、高度
func _collect(o: Node) -> void:
	if o is Sprite2D and o.texture != null:
		var tex: Texture2D = o.texture
		var img := tex.get_image()
		if img == null: return
		if img.is_compressed(): img.decompress()
		var sc: Vector2 = o.scale.abs()
		var top_left: Vector2 = o.position + (o.offset if not o.centered else -tex.get_size() / 2.0) * o.scale
		if o.flip_h:   # 左右翻：图左上角仍按未翻算，取像素时 x 反过来
			pass
		var used := img.get_used_rect()
		var r := Rect2(top_left + Vector2(used.position) * sc, Vector2(used.size) * sc)
		items.append({"name": String(o.name), "file": tex.resource_path.get_file(), "img": img, "tl": top_left, "sc": sc, "flip": o.flip_h, "tex": tex,
			"w": tex.get_width(), "rect": r, "foot": Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T)), "pos": o.position,
			"strip": false, "dressing": o.has_meta("dressing")})
	elif o.get_script() != null and o.get_script().resource_path.get_file() == "art_strip.gd" and o.texture != null:
		var tex: Texture2D = o.texture
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		var len_w: float = float(o.length_px) * 0.25
		var h := tex.get_height() * 0.25
		var r := Rect2(o.position + Vector2(0, -h), Vector2(len_w, h))
		items.append({"name": String(o.name), "file": tex.resource_path.get_file(), "img": img, "tl": r.position, "sc": Vector2(0.25, 0.25), "flip": false,
			"w": tex.get_width(), "rect": r, "foot": Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T)), "pos": o.position,
			"strip": true, "start": float(o.start_px)})


## 游戏运行时才摆的件：塔前告示木牌（ui/clear_farm/farm.gd 的 TOWER_BOARD）
func _runtime_extras(map_id: String) -> void:
	var src := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
	var re := RegEx.create_from_string('const TOWER_BOARD := \\{"area": "([a-z_]+)", "cell": Vector2i\\((\\d+), (\\d+)\\), "art": "([^"]+)"')
	var mm := re.search(src)
	if mm == null or mm.get_string(1) != map_id: return
	var tex: Texture2D = load(mm.get_string(4))
	var img := tex.get_image()
	if img.is_compressed(): img.decompress()
	var cell := Vector2i(int(mm.get_string(2)), int(mm.get_string(3)))
	var foot := (Vector2(cell) + Vector2(0.5, 1.0)) * T
	var sc := Vector2.ONE * Ruler.texture_scale(tex, "board")   # 和 farm.gd 的 _place_tower_board 一样按告示板型号装框
	var tl := foot + Vector2(-tex.get_width() / 2.0, -tex.get_height()) * sc
	var used := img.get_used_rect()
	items.append({"name": "运行时_塔前告示木牌", "file": tex.resource_path.get_file(), "img": img, "tl": tl, "sc": sc, "flip": false, "w": tex.get_width(), "tex": tex,
		"rect": Rect2(tl + Vector2(used.position) * sc, Vector2(used.size) * sc), "foot": cell, "pos": foot, "strip": false})


func _alpha(it: Dictionary, p: Vector2) -> bool:
	var img: Image = it.img
	var q: Vector2 = (p - Vector2(it.tl)) / Vector2(it.sc)
	var x := int(q.x)
	var y := int(q.y)
	if it.strip:
		x = int(fposmod(float(it.start) + q.x, float(it.w)))
	elif it.flip:
		x = int(it.w) - 1 - x
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): return false
	return img.get_pixel(x, y).a > 0.5


func _forest(it: Dictionary) -> bool:
	var c: Vector2i = it.foot
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= String(rows[c.y]).length(): return false
	return FOREST.contains(String(rows[c.y])[c.x]) and (String(it.name).begins_with("美术_林子") or String(it.name).begins_with("美术_林缘灌木") or String(it.name).begins_with("美术_灌木"))


## 同一结构的拼件（成片的林子：林子、林缘灌木、林子边的灌木；同一道篱笆；同一道石垣的横条、端头、转角、石阶）彼此不算重叠，
## 它们的接缝在分屏自查里看。手摆的东西（meta dressing，含村里的树“村树”）一律算。
const FOREST_KINDS := ["林子", "林缘灌木", "灌木"]
func _cat(it: Dictionary) -> String:
	return String(it.name).trim_prefix("美术_").get_slice("_", 0)
func _same_structure(a: Dictionary, b: Dictionary) -> bool:
	var ca := _cat(a)
	var cb := _cat(b)
	if ca.begins_with("石垣") and cb.begins_with("石垣"): return true
	if ca == "围栏" and cb == "围栏": return true
	return not a.get("dressing", false) and not b.get("dressing", false) and ca in FOREST_KINDS and cb in FOREST_KINDS


func _kind(it: Dictionary) -> String:
	var n := String(it.name).trim_prefix("美术_")
	return n.get_slice("_", 0) + "（" + String(it.file).get_basename() + "）"


func _overlap(a: Dictionary, b: Dictionary) -> int:
	var r: Rect2 = Rect2(a.rect).intersection(Rect2(b.rect))
	if r.size.x <= 0.0 or r.size.y <= 0.0: return 0
	var n := 0
	var y := r.position.y + 0.5
	while y < r.end.y:
		var x := r.position.x + 0.5
		while x < r.end.x:
			if _alpha(a, Vector2(x, y)) and _alpha(b, Vector2(x, y)): n += 1
			x += 1.0
		y += 1.0
	return n


func _check_overlaps() -> void:
	var found := []
	for i in items.size():
		var a: Dictionary = items[i]
		for j in range(i + 1, items.size()):
			var b: Dictionary = items[j]
			if not Rect2(a.rect).intersects(Rect2(b.rect)): continue
			if _same_structure(a, b): continue
			var n := _overlap(a, b)
			if n > THRESHOLD: found.append([n, a, b])
	found.sort_custom(func(x, y): return x[0] > y[0])
	lines.append("## 重叠（%d 对）\n" % found.size())
	for f in found:
		lines.append("- %s 脚底 %s ↔ %s 脚底 %s：重叠 %d 单位²" % [_kind(f[1]), f[1].foot, _kind(f[2]), f[2].foot, f[0]])
	problems += found.size()


func _check_houses(data: Dictionary) -> void:
	var houses := items.filter(func(it): return String(it.name).begins_with("美术_房子"))
	var cover := []
	var front := []
	for h in houses:
		var hr: Rect2 = h.rect
		var bottom: float = float(h.pos.y)
		for it in items:
			if it == h or String(it.name).begins_with("美术_房子"): continue
			var r: Rect2 = it.rect
			var tall: bool = r.size.y > TALL
			if not tall: continue
			var fy: float = float(it.pos.y)
			# 挡正面：在房子前面（脚底比房子底边靠南）又和房子的图重叠
			if fy > bottom + 1.0 and r.intersects(hr):
				var n := _overlap(it, h)
				if n > THRESHOLD: cover.append("- %s 脚底 %s 挡住 %s 正面：%d 单位²" % [_kind(it), it.foot, _kind(h), n])
			# 房子正面往南 TALL_ROWS 行、房子宽度内的高物
			if fy > bottom and fy <= bottom + TALL_ROWS * T and float(it.pos.x) > hr.position.x and float(it.pos.x) < hr.end.x:
				front.append("- %s 脚底 %s 在 %s 正面往南 %d 行内（高 %.0f 单位）" % [_kind(it), it.foot, _kind(h), TALL_ROWS, r.size.y])
	var doors := []
	for d in data.get("doors", []):
		var dc := Vector2i(int(d.at[0]), int(d.at[1]))
		for it in items:
			var f: Vector2i = it.foot
			if f.x >= dc.x - 1 and f.x <= dc.x + 1 and f.y > dc.y and f.y <= dc.y + FRONT_ROWS and not String(it.name).begins_with("美术_房子"):
				doors.append("- %s 脚底 %s 在 %s 门前" % [_kind(it), f, str(d.get("text", d.to))])
	lines.append("\n## 挡房子正面（%d 处）\n" % cover.size())
	lines.append_array(cover)
	lines.append("\n## 房子正面往南 %d 行内的高物（%d 处）\n" % [TALL_ROWS, front.size()])
	lines.append_array(front)
	lines.append("\n## 门前 %d 行内的摆设（%d 处）\n" % [FRONT_ROWS, doors.size()])
	lines.append_array(doors)
	problems += cover.size() + front.size() + doors.size()


## 比例尺：型号大小、成对成排一致、比例尺里没写的
func _model_of(file: String) -> String:
	var models: Dictionary = Ruler.TABLE.data.get("map_object_models", {})
	for prefix in models:
		if file.begins_with(prefix): return String(models[prefix])
	return ""


func _exempt(file: String) -> bool:
	for prefix in Ruler.TABLE.data.get("map_object_exempt", []):
		if file.begins_with(prefix): return true
	return false


func _check_scale() -> void:
	var tol := float(Ruler.TABLE.data.tolerance)
	var wrong := []
	var redraw := {}
	var unknown := {}
	var sized := []
	for it in items:
		if it.strip or it.get("ribbon", false) or not it.has("tex"): continue
		var file: String = String(it.file).get_basename()
		var used: Rect2i = Ruler.bounds(it.tex)
		var vis: Vector2 = Vector2(used.size) * Vector2(it.sc) / T   # 画面上可见宽高（格）
		var model := _model_of(file)
		if model != "":
			var target: Vector2 = Ruler.frame_tiles(model) / T
			var want := Ruler.texture_scale(it.tex, model)
			var ok: bool = absf(vis.x / target.x - 1.0) <= tol + 0.005 and absf(vis.y / target.y - 1.0) <= tol + 0.005
			if absf(float(it.sc.x) - want) > 0.002:
				wrong.append("- %s 脚底 %s：型号 %s 应摆 %.2f×%.2f 格，实际 %.2f×%.2f（缩放 %.3f，应为 %.3f）" % [_kind(it), it.foot, model, (Vector2(used.size) * want / T).x, (Vector2(used.size) * want / T).y, vis.x, vis.y, it.sc.x, want])
			elif not ok and absf(maxf(vis.x, vis.y) / maxf(target.x, target.y) - 1.0) > tol + 0.005:
				# 细长、扁平的东西按长边对型号（2026-11-21 主管定）：长边进 ±8% 就算合格，短边不硬凑；长边也对不上才要重画
				redraw[file] = "- %s：型号 %s %.1f×%.1f，原图比例装不进框，按装框摆成 %.2f×%.2f（要按型号比例重画）" % [file, model, target.x, target.y, vis.x, vis.y]
			sized.append({"it": it, "model": model, "vis": vis, "file": file})
		elif not _exempt(file):
			if not unknown.has(file): unknown[file] = {"n": 0, "vis": vis, "name": _kind(it)}
			unknown[file].n += 1
			sized.append({"it": it, "model": "", "vis": vis, "file": file})
	# 成对、成排：同型号（或没型号的同一张图）相距 PAIR_CELLS 格以内，大小要一样、图要一样
	var pair := []
	var seen := {}
	for i in sized.size():
		var a: Dictionary = sized[i]
		for j in range(i + 1, sized.size()):
			var b: Dictionary = sized[j]
			var same_kind: bool = (a.model != "" and a.model == b.model) or (a.model == "" and b.model == "" and a.file == b.file)
			if not same_kind: continue
			if Vector2(a.it.pos).distance_to(Vector2(b.it.pos)) > PAIR_CELLS * T: continue
			var key := "%s|%s" % [a.file, b.file]
			if a.file != b.file:
				if a.model in Ruler.TABLE.data.get("map_pair_same_image", []) and not seen.has(key):   # 石灯笼、路灯、长椅这类同一种东西成对成排必须同图；晾架、地上杂物这类一个型号放几种东西的不算
					seen[key] = true
					pair.append("- 同一型号 %s 混用两张图：%s 脚底 %s 和 %s 脚底 %s" % [a.model, a.file, a.it.foot, b.file, b.it.foot])
			elif absf(a.vis.x / b.vis.x - 1.0) > 0.03 or absf(a.vis.y / b.vis.y - 1.0) > 0.03:
				pair.append("- %s 脚底 %s（%.2f×%.2f）和脚底 %s（%.2f×%.2f）大小不一样" % [a.file, a.it.foot, a.vis.x, a.vis.y, b.it.foot, b.vis.x, b.vis.y])
	lines.append("\n## 比例尺：大小和型号对不上（%d 处）\n" % wrong.size())
	lines.append_array(wrong)
	lines.append("\n## 比例尺：成对、成排的同类东西大小或图不一样（%d 处）\n" % pair.size())
	lines.append_array(pair)
	problems += wrong.size() + pair.size()
	lines.append("\n## 比例尺：原图比例装不进型号框、按装框摆的（%d 种，要重画，不算问题）\n" % redraw.size())
	lines.append_array(redraw.values())
	lines.append("\n## 比例尺里没写的（%d 种，交主管定型号，不算问题）\n" % unknown.size())
	var names := unknown.keys()
	names.sort()
	for f in names:
		lines.append("- %s × %d：现在 %.2f×%.2f 格" % [f, unknown[f].n, unknown[f].vis.x, unknown[f].vis.y])
