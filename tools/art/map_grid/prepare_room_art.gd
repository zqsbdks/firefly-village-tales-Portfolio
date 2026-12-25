extends "res://tools/art/village_c_tilemap/prepare_season_art.gd"
## 室内美术处理（2026-11-09，设计见 docs/history/室内设计说明.md）：ChatGPT 原图（art_work/interiors_20261109/raw/）去品红底、按块切件、
## 按占的格宽缩成正式大小（每格 64 源像素，只缩不放），存进 assets/map_interior/；家具母版（assets/items/furniture/）同样缩；
## 墙面竖条、地板纹理存进 assets/map_format/interior/（同 prepare_season_art.gd 的 walls、floors）。
## Godot_console --headless --path . --script res://tools/art/map_grid/prepare_room_art.gd -- <命令> …
## 命令：
##   sheet <原图> <每排件数，如 1,3> <名字:宽像素,…>：按排从上到下、每排从左到右，名字写 - 的跳过。
##   furn <名字:家具编号:宽像素,…>：家具母版 assets/items/furniture/furn_<编号>_master.png 去透明边后缩到这个宽。
##   walls <原图> <名字,…>：墙面竖条 64×192，左右无缝。
##   floors <物品地板编号:名字,…>：assets/items/tile/tile_<编号>_texture.png → 无缝后缩成 128×128。
##   strip <竖条名> <物品墙纸编号> <新名字>：用竖条的顶梁和踢脚板夹物品墙纸图案，拼成新竖条（自己家的樱花墙纸等）。
##   style：风格多样化新家具、装饰的地图版原样复制进 assets/map_interior/style_variety/（2026-11-09）。
##   batch <批次名> [only=<图片文件名>] [raw=<原图目录>]：照 art_work/<批次名>/sheets.json 把 raw/ 里画好的图全切完（2026-11-10，村民室内物件；
##     一般由 npc_interior_art.py 调）。

const ROOM_OUT := "res://assets/map_interior/"
const INTERIOR_DIR := "res://assets/map_format/interior/"
const FURN := "res://assets/items/furniture/furn_%s_master.png"
const TILE := "res://assets/items/tile/tile_%s_texture.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOM_OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(INTERIOR_DIR))
	match args[0]:
		"sheet": _sheet(args[1], args[2], args[3])
		"furn": _furn(args[1])
		"walls": _walls(args[1], args[2])
		"floors": _floors(args[1])
		"strip": _strip(args[1], args[2], args[3])
		"tatami": _tatami(args[1], args[2])
		"style": _style()
		"placeholders": _placeholders()
		"batch": _batch(args[1])
	quit()


## 新格局用到、还没画的墙面和地板（2026-11-09，用户：没画的先用色块代替）：纯色加简单花纹，墙是 64×192 竖条（墙顶有梁、墙脚有踢脚板），
## 地板 128×128。只是占位，正式图画好后同名覆盖（设计见 art_work/npc_interiors_20261109/设计清单.md 第三节）。
const PH_WALLS := {"wall_brick": ["a85a44", "8a4434", "brick"], "wall_concrete": ["a4a49e", "8e8e88", "speck"], "wall_stripe": ["ebe0c4", "cdb88c", "vstripe"],
	"wall_floral": ["f1e5da", "d79a9a", "dots"], "wall_pine": ["e6cc9c", "c9a872", "vboards"], "wall_log": ["a8744a", "7e5434", "hlogs"],
	"wall_retro": ["eac87e", "c96a4a", "diamond"], "wall_coastal": ["f0f0ea", "8fb4d0", "hboards"], "wall_shrine": ["f3ede2", "b8402e", "pillars"],
	"wall_cafe": ["f4ecda", "6b4a33", "wainscot"], "wall_grey": ["dadad4", "c4c4be", "plain"], "wall_kids": ["f6ecd2", "e08a6a", "dots"],
	"wall_timber": ["f1e7d2", "7a5232", "beams"]}
const PH_FLOORS := {"floor_concrete": ["aaaaa4", "929290", "speck"], "floor_brick": ["b2664e", "8a4a38", "brick"], "floor_herringbone": ["bc8c58", "946a3e", "diag"],
	"floor_pine": ["e8cf9c", "c9aa74", "hboards"], "floor_checker": ["eeeae0", "3a3a3a", "checker"], "floor_lino": ["bcd6b2", "a6c49c", "speck"],
	"floor_oldplank": ["a98858", "7c6038", "hboards"], "floor_cork": ["c89c66", "a87c4c", "speck"], "floor_log": ["bb8650", "8e6034", "hboards"],
	"floor_carpet": ["bcaea4", "a8988e", "speck"]}


func _placeholders() -> void:
	for id in PH_WALLS:
		var c: Array = PH_WALLS[id]
		var img := Image.create(64, 192, false, Image.FORMAT_RGBA8)
		_pattern(img, Color(c[0]), Color(c[1]), c[2])
		img.fill_rect(Rect2i(0, 0, 64, 14), Color("6b4a33"))
		img.fill_rect(Rect2i(0, 14, 64, 3), Color("4a3222"))
		img.fill_rect(Rect2i(0, 178, 64, 14), Color("5a3d28"))
		img.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + id + ".png"))
	for id in PH_FLOORS:
		var c: Array = PH_FLOORS[id]
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		_pattern(img, Color(c[0]), Color(c[1]), c[2])
		img.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + id + ".png"))
	print("色块占位墙 %d 种、地 %d 种" % [PH_WALLS.size(), PH_FLOORS.size()])


func _pattern(img: Image, base: Color, line: Color, kind: String) -> void:
	img.fill(base)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var on := false
			match kind:
				"brick": on = y % 16 < 2 or (x + (16 if (y / 16) % 2 else 0)) % 32 < 2
				"speck": on = (x * 7 + y * 13) % 29 == 0
				"vstripe": on = x % 16 < 5
				"dots": on = (x % 16 - 8) * (x % 16 - 8) + (y % 16 - 8) * (y % 16 - 8) < 6
				"vboards": on = x % 16 == 0
				"hlogs", "hboards": on = y % 16 == 0 or (y % 16 == 1 and kind == "hlogs")
				"diamond": on = (x + y) % 32 < 2 or (x - y + 256) % 32 < 2
				"pillars": on = x < 6 or x >= w - 6
				"wainscot": on = y >= h * 3 / 5
				"beams": on = x < 4 or y % 64 < 4
				"diag": on = (x + y) % 16 < 2 if (x / 16) % 2 == 0 else (x - y + 256) % 16 < 2
				"checker": on = ((x / 32) + (y / 32)) % 2 == 1
			if on: img.set_pixel(x, y, line)


## 风格多样化的新家具、装饰（2026-11-09）：assets/items/ 不导入（.gdignore），把两份索引里的地图版原样复制到
## assets/map_interior/style_variety/（文件名不变），导入后村民室内（build_room_art.gd 的 "sv:" 图名）和以后的玩家家具都用这份。
func _style() -> void:
	var out := ROOM_OUT + "style_variety/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var n := 0
	for kind in ["furniture", "decor"]:
		var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/items/style_variety/index_%s.json" % kind))
		for f in index.files:
			if f.use != "map": continue
			var src := ProjectSettings.globalize_path("res://assets/items/" + String(f.file))
			DirAccess.copy_absolute(src, ProjectSettings.globalize_path(out + String(f.file).get_file()))
			n += 1
	print("复制了 %d 张地图版到 %s" % [n, out])


## 榻榻米：物品地板图里取一块没有布边的草席面和一段布边，按真实铺法拼成 128×128：每块席两格长、一格宽，草纹顺长边，
## 长边（上下）有布边，短边只有一道接缝；上下两排错开一格（同砌砖），2 格一循环。
func _tatami(tile_id: String, new_name: String) -> void:
	var src := _load(TILE % tile_id)
	src.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var straw := src.get_region(Rect2i(90, 272, 320, 226))
	straw.resize(128, 58, Image.INTERPOLATE_LANCZOS)
	var border := src.get_region(Rect2i(100, 220, 300, 40))
	border.resize(128, 6, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for row in 2:
		var y := row * 64
		out.blit_rect(border, Rect2i(0, 0, 128, 6), Vector2i(0, y))
		var shift := row * 64
		out.blit_rect(straw, Rect2i(0, 0, 128 - shift, 58), Vector2i(shift, y + 6))
		if shift > 0:
			out.blit_rect(straw, Rect2i(128 - shift, 0, shift, 58), Vector2i(0, y + 6))
		# 短边的接缝：一道比草席暗的细线。
		for yy in range(y + 6, y + 64):
			for dx in 2:
				var x := (shift + dx) % 128
				out.set_pixel(x, yy, out.get_pixel(x, yy).darkened(0.32))
	out.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + new_name + ".png"))
	print("FLOOR %s %dx%d" % [new_name, out.get_width(), out.get_height()])


func _load(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	img.convert(Image.FORMAT_RGBA8)
	return img


## 只缩不放：要的宽比原图宽时报出来，照原图宽存（不拉大）。
func _scale_to(img: Image, w: int, name: String) -> Image:
	var out := img.duplicate()
	if w > out.get_width():
		print("WARN %s 原图只有 %d 宽，要 %d，不放大" % [name, out.get_width(), w])
		return out
	out.resize(w, maxi(1, roundi(out.get_height() * float(w) / out.get_width())), Image.INTERPOLATE_LANCZOS)
	return out


func _save_piece(img: Image, name: String) -> void:
	img.save_png(ProjectSettings.globalize_path(ROOM_OUT + name + ".png"))
	print("PIECE %s %dx%d" % [name, img.get_width(), img.get_height()])


func _sheet(raw_path: String, rows_spec: String, names_spec: String) -> void:
	var raw := _load(raw_path)
	_clear_background(raw)
	var counts: Array = Array(rows_spec.split(",")).map(func(s): return int(s))
	var total := 0
	for c in counts: total += c
	var parts := _pieces(raw, total)
	# 按排：先按中心的高低排，每排取规定的件数，再从左到右。
	parts.sort_custom(func(a, b): return a.get_center().y < b.get_center().y)
	var ordered := []
	var at := 0
	for c in counts:
		var line := parts.slice(at, at + c)
		line.sort_custom(func(a, b): return a.position.x < b.position.x)
		ordered.append_array(line)
		at += c
	var names := names_spec.split(",")
	for k in mini(names.size(), ordered.size()):
		var spec := names[k].split(":")
		if spec[0] == "-": continue
		var piece := raw.get_region(_tight(raw, ordered[k]))
		_save_piece(_scale_to(piece, int(spec[1]), spec[0]), spec[0])


func _furn(spec_all: String) -> void:
	for spec in spec_all.split(","):
		var s := spec.split(":")
		var img := _load(FURN % s[1])
		var piece := img.get_region(_bbox(img))
		_save_piece(_scale_to(piece, int(s[2]), s[0]), s[0])


func _walls(raw_path: String, names_spec: String) -> void:
	var raw := _load(raw_path)
	_clear_background(raw)
	var names := names_spec.split(",")
	var parts := _pieces(raw, names.size())
	parts.sort_custom(func(a, b): return a.position.x < b.position.x)
	for k in names.size():
		var piece := raw.get_region(_tight(raw, parts[k]))
		var img := _wall(piece)
		img.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + names[k] + ".png"))
		print("WALL %s %dx%d" % [names[k], img.get_width(), img.get_height()])


func _floors(spec_all: String) -> void:
	for spec in spec_all.split(","):
		var s := spec.split(":")
		var img := _load(TILE % s[0])
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		var out := _seamless(img)
		out.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		out.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + s[1] + ".png"))
		print("FLOOR %s %dx%d" % [s[1], out.get_width(), out.get_height()])


## 新竖条：顶上 16 像素（顶梁）和底下 16 像素（踢脚板）取自已有竖条，中间 64×160 是物品墙纸图案（取图案中间一条，缩成一格宽）。
func _strip(base_name: String, tile_id: String, new_name: String) -> void:
	var base := _load(INTERIOR_DIR + base_name + ".png")
	var pat := _load(TILE % tile_id)
	pat.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var mid := pat.get_region(Rect2i(128, 0, 256, 512))
	mid.resize(64, 128, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(64, 192, false, Image.FORMAT_RGBA8)
	out.blit_rect(mid, Rect2i(0, 0, 64, 128), Vector2i(0, 16))
	out.blit_rect(mid, Rect2i(0, 0, 64, 48), Vector2i(0, 144))
	out.blit_rect(base, Rect2i(0, 0, 64, 20), Vector2i.ZERO)
	out.blit_rect(base, Rect2i(0, 174, 64, 18), Vector2i(0, 174))
	out = _wall(out)
	out.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + new_name + ".png"))
	print("WALL %s %dx%d" % [new_name, out.get_width(), out.get_height()])


## ---- 按 sheets.json 整批切（2026-11-10，村民室内物件 art_work/npc_interiors_20261109/）----
## 每张图按清单里的顺序对名字：物件（落地、挂墙、台面、平铺）去品红底后切件，缩进 px 给的最大宽高（每格 64 源像素，只缩不放），
## 存成 assets/map_interior/npc/<id>.png；墙竖条做成 64×192 左右无缝、地板做成 128×128 无缝，存进 assets/map_format/interior/
## （同名盖掉色块占位）。还没画的图跳过，可以画一批跑一批；块数对不上的整张不切（名字会错位），报出来等人看图。
## 切好的记进 npc/index.json，搭图（build_room_art.gd）和登记（register_room_art.py）照它来。
const NPC_OUT := "res://assets/map_interior/npc/"
## 黑白格地砖（4×4 格）切四边再融合会打乱周期、接缝发糊（2026-11-11 看平铺图发现），改成直接裁切。
const CROP_TILES := ["floor_checker"]


func _batch(batch: String) -> void:
	var dir := "res://art_work/%s/" % batch
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "sheets.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NPC_OUT))
	var index := {}
	if FileAccess.file_exists(NPC_OUT + "index.json"):
		index = JSON.parse_string(FileAccess.get_file_as_string(NPC_OUT + "index.json"))
	var only := ""
	var raw_dir := ProjectSettings.globalize_path(dir + "raw/")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
		if a.begins_with("raw="): raw_dir = a.substr(4).trim_suffix("/") + "/"
	var waiting := []
	var problems := []
	var cut := 0
	for file in sheets:
		if only != "" and file != only: continue
		var raw_path: String = raw_dir + String(file)
		if not FileAccess.file_exists(raw_path):
			waiting.append(file)
			continue
		var items: Array = sheets[file]
		var raw := _load(raw_path)
		_clear_background(raw)
		var counts := {}
		for it in items: counts[int(it.row)] = int(counts.get(int(it.row), 0)) + 1
		var found := _ordered_blocks(raw, items.size(), counts, file, problems)
		if found.is_empty(): continue
		for k in items.size():
			var it: Dictionary = items[k]
			var piece := raw.get_region(_tight(raw, found[k]))
			var out: Image
			var path := NPC_OUT + String(it.id) + ".png"
			match String(it.kind):
				"wallstrip":
					out = _wall(piece)
					path = INTERIOR_DIR + String(it.id) + ".png"
				"floortile":
					if String(it.id) in CROP_TILES:  # 图上本来就是整数个周期的几何花样：只削掉描边直接缩，不做融合
						var e := int(mini(piece.get_width(), piece.get_height()) * 0.02)
						out = piece.get_region(Rect2i(e, e, piece.get_width() - 2 * e, piece.get_height() - 2 * e))
					else:
						out = _seamless(_square(piece))
					out.resize(128, 128, Image.INTERPOLATE_LANCZOS)
					path = INTERIOR_DIR + String(it.id) + ".png"
				_:
					out = _fit_box(piece, int(it.px[0]), int(it.px[1]), "%s %s" % [file, it.name], problems)
			out.save_png(ProjectSettings.globalize_path(path))
			index[String(it.id)] = {"name": it.name, "title": it.get("title", it.name), "use": it.use, "kind": it.kind, "size": it["size"],
				"sheet": file, "path": path, "canvas_px": [out.get_width(), out.get_height()]}
			cut += 1
	var keys := index.keys()
	keys.sort()
	var sorted_index := {}
	for k in keys: sorted_index[k] = index[k]
	var f := FileAccess.open(NPC_OUT + "index.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sorted_index, "\t", false) + "\n")
	f.close()
	print("BATCH %s 切了 %d 件，登记共 %d 件；还没画的图 %d 张" % [batch, cut, index.size(), waiting.size()])
	print("WAITING " + JSON.stringify(waiting))
	print("PROBLEMS %d %s" % [problems.size(), JSON.stringify(problems)])


## 一张图里的 n 件，按清单顺序（先按上下分排、每排几件照 counts，排里从左到右）。散开的小块并进挨着的大块；块数不够，
## 或者剩下的散块和最小那件差不多大（多画了一件，或者有一件断成两截），返回空，整张不切。
func _ordered_blocks(img: Image, n: int, counts: Dictionary, file: String, problems: Array) -> Array:
	var blocks := _blocks(img)
	if blocks.size() < n:
		problems.append("%s 只找到 %d 块，清单是 %d 件（有的件连在一起了），没切" % [file, blocks.size(), n])
		return []
	var big := blocks.slice(0, n)
	var smallest := int(big[n - 1].count)
	for b in blocks.slice(n):
		var best = null
		var gap := INF
		for g in big:
			var d := _gap(g.rect, b.rect)
			if d < gap:
				gap = d
				best = g
		if gap <= 32.0:
			best.rect = best.rect.merge(b.rect)
		elif int(b.count) * 5 >= smallest * 2:
			problems.append("%s 多出一块 %s（和最小那件差不多大：可能多画了一件，或有一件断开了），没切" % [file, b.rect])
			return []
	big.sort_custom(func(a, b): return a.rect.get_center().y < b.rect.get_center().y)
	var rows := counts.keys()
	rows.sort()
	var ordered := []
	var at := 0
	for r in rows:
		var line := big.slice(at, at + int(counts[r]))
		line.sort_custom(func(a, b): return a.rect.position.x < b.rect.position.x)
		ordered.append_array(line)
		at += int(counts[r])
	return ordered.map(func(g): return g.rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))


## 不透明像素连成的块（缩小 4 倍找，快），从大到小；不到 4 个小格的碎点不要。
func _blocks(img: Image) -> Array:
	var s := 4
	var w := img.get_width() / s
	var h := img.get_height() / s
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			solid[y * w + x] = 1 if img.get_pixel(x * s + s / 2, y * s + s / 2).a > 0.5 else 0
	var boxes := []
	for i in w * h:
		if solid[i] != 1: continue
		var lo := Vector2i(i % w, i / w)
		var hi := lo
		var count := 0
		var stack := [i]
		solid[i] = 2
		while not stack.is_empty():
			var c: int = stack.pop_back()
			count += 1
			var p := Vector2i(c % w, c / w)
			lo = lo.min(p)
			hi = hi.max(p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and solid[q.y * w + q.x] == 1:
					solid[q.y * w + q.x] = 2
					stack.append(q.y * w + q.x)
		if count >= 4: boxes.append({"count": count, "rect": Rect2i(lo * s, (hi - lo + Vector2i.ONE) * s)})
	boxes.sort_custom(func(a, b): return a.count > b.count)
	return boxes


## 两个方框之间隔多远（像素；挨着或叠着是 0）。
func _gap(a: Rect2i, b: Rect2i) -> float:
	var dx := maxi(0, maxi(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxi(0, maxi(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


## 缩进最大宽高里（只缩不放，原图比要的小就照原图存并报出来）。
func _fit_box(img: Image, max_w: int, max_h: int, name: String, problems: Array) -> Image:
	var out := img.duplicate()
	var k := minf(float(max_w) / out.get_width(), float(max_h) / out.get_height())
	if k >= 1.0:
		if k > 1.02: problems.append("%s 原图只有 %d×%d，比要的 %d×%d 小，没放大" % [name, out.get_width(), out.get_height(), max_w, max_h])
		return out
	out.resize(maxi(1, roundi(out.get_width() * k)), maxi(1, roundi(out.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return out
