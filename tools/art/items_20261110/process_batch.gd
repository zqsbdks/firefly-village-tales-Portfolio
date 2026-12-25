extends "res://tools/art/items_20261108/process_step2.gd"
## 物品缺图批次（2026-11-10，art_work/items_20261110/）的处理：合成和切图。只出图片和索引分片，不改物品表、不接进游戏。
## Godot_console --headless --path . --script res://tools/art/items_20261110/process_batch.gd -- <做什么> [原图名 …]
##   seeds    85 包种子：空白种子袋（assets/items/icon/product_09_1_icon.png）的标签上印作物图标（美术标准 §24）→ assets/items/seed/<种子编号>_icon.png、_map.png
##   tiles    墙纸、地板、小路 52 件：有图标底板（templates/<类别>.png，由 sheets 从 ii_tpl_01.png 切出）就把贴图印到底板的绿色面上；
##            没有底板先用贴图画一块带描边的样板 → assets/items/tile/<编号>_icon.png
##   sheets   raw/ 里已经有的原图按 sheets.json 切：icon 背包图标 + 地图掉落物、placed 摆设（图标 + 地图版，同一张同一比例）、
##            hold_walk 主角举物走路（四层，assets/characters/<主角>/hold_<层>.png，每格 96×144、脚底线和走路图一样）、template 图标底板
##   all      上面三样都做（底板先切，再印贴图）
##   oldmaps  上一批（items_20261108）家具 100 件、装饰 40 件只有母版和图标：照 old_map_widths.json 每件的宽把母版缩成地图版
##            → assets/items/furniture/<编号>_map.png、assets/items/decor/<编号>_map.png（家里、院子里摆出来用）
##   qa       把这一批的成品拼成验收图 → reports/items_20261110/qa_<类>.png
## 每次把这次做的记进 .test_runs/items_index_1110/part_<做什么>.json；再用
##   python tools/art/items_20261108/merge_index.py --patch .test_runs/items_index_1110/part_<做什么>.json  并进 assets/items/index.json。

const B_DIR := "res://art_work/items_20261110/"
const B_RAW := B_DIR + "raw/"
const TPL_DIR := B_DIR + "templates/"
const ITEMS_V2 := "res://config/items_v2.json"
const BAG := "res://assets/items/icon/product_09_1_icon.png"
const QA_DIR := "res://reports/items_20261110/"
const HOLD_CELL := Vector2i(96, 144)  # 举起的手高出走路格（96×128），上面多留 16；下边和走路格对齐
const TILE_CLS := {"wallpaper": "墙纸", "floor": "地板", "path": "小路"}
const HERO_DIR := {"male": "protagonist", "female": "protagonist_female"}

var catalog := {}


func _initialize() -> void:
	ch = load(SLICER).new()
	catalog = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_V2)).items
	var args := Array(OS.get_cmdline_user_args())
	var mode := str(args[0]) if not args.is_empty() else "all"
	match mode:
		"seeds":
			_seeds()
		"tiles":
			_tiles()
		"sheets":
			_batch_sheets(args.slice(1))
		"all":
			_batch_sheets([])
			_seeds()
			_tiles()
		"oldmaps":
			_old_maps()
		"qa":
			_qa_batch()
		_:
			push_error("不认识的参数：" + mode)
	if mode != "qa":
		var dir := "res://.test_runs/items_index_1110/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		var f := FileAccess.open(ProjectSettings.globalize_path(dir + "part_%s.json" % mode), FileAccess.WRITE)
		f.store_string(JSON.stringify(index, " "))
		f.close()
		for n in notes:
			print("NOTE ", n)
		print("DONE %s：%d 条" % [mode, index.size()])
	ch.free()
	quit()


func _img(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _store(img: Image, rel: String, row: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + rel.get_base_dir()))
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + rel))
	row["file"] = rel
	row["size"] = [img.get_width(), img.get_height()]
	index.append(row)


# ---------- 种子：空白袋 + 作物图标 ----------
func _seeds() -> void:
	var bag := _img(BAG)
	var n := 0
	for key in catalog:
		var e: Dictionary = catalog[key]
		if str(e.get("cls", "")) != "seed" or not e.has("icon_from"):
			continue
		var crop_path := str(catalog.get(e.icon_from, {}).get("icon", ""))
		var crop := _img("res://" + crop_path) if crop_path != "" else null
		if crop == null:
			notes.append("%s 找不到作物图标" % e.name)
			continue
		n += 1
		var icon := _seed_label(bag, crop)
		var row := {"sheet": "seed_compose.png", "kind": "seed_compose", "category": "种子", "item": str(e.name), "n": n, "key": str(key),
			"from": [BAG.trim_prefix("res://"), crop_path]}
		var a := row.duplicate()
		a["use"] = "icon"
		_store(icon, "seed/%s_icon.png" % key, a)
		var b := row.duplicate()
		b["use"] = "map"
		_store(_width(icon.get_region(icon.get_used_rect()), MAP_SMALL), "seed/%s_map.png" % key, b)
	print("SEEDS ", n)


## 袋子正面那块米白色标签（袋子下半截里最亮的一片）的范围；作物图标缩到标签的九成放正中。
func _seed_label(bag: Image, crop: Image) -> Image:
	var out := bag.duplicate() as Image
	var lo := Vector2i(ICON, ICON)
	var hi := Vector2i(-1, -1)
	for y in range(ICON / 3, ICON):
		for x in ICON:
			var c := bag.get_pixel(x, y)
			if c.a > 0.9 and c.r > 0.93 and c.g > 0.86 and c.b > 0.7:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	var label := Rect2i(lo, hi - lo + Vector2i.ONE)
	var mark := crop.get_region(crop.get_used_rect())
	var k := minf(label.size.x * 0.9 / mark.get_width(), label.size.y * 0.9 / mark.get_height())
	mark = _scaled(mark, k)
	out.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), label.get_center() - mark.get_size() / 2)
	return out


# ---------- 上一批家具、装饰的地图版 ----------
## 母版去掉透明边后缩到表里的宽（只缩不放，和室内美术那批 prepare_room_art.gd 的 furn 同一个做法）；
## 索引条目照这件图标那一条的原图名、第几件、类别写，用途 map，物品表的 map 照它手填（2026-11-15 起物品表直接改，生成脚本已删）。
func _old_maps() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/items_20261110/old_map_widths.json")).items
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/items/index.json"))
	var icon_rows := {}
	for f in doc.files:
		if str(f.kind) in ["furniture", "decor"] and str(f.use) == "icon":
			icon_rows[str(f.file)] = f
	var n := 0
	for key in table:
		var dir := "furniture" if str(key).begins_with("furn_") else "decor"
		var master := _img("res://assets/items/%s/%s_master.png" % [dir, key])
		var src: Dictionary = icon_rows.get("%s/%s_icon.png" % [dir, key], {})
		if master == null or src.is_empty():
			notes.append("%s 找不到母版或图标登记" % key)
			continue
		var piece := master.get_region(master.get_used_rect())
		if bool(table[key].get("largest_only", false)):
			# 母版带进了隔壁那件的一块：只留最大的一块，背包图标也照清过的重出（同一条索引，文件名不变）
			piece = _largest_blob(piece)
			_box(piece, ICON_BOX, ICON).save_png(ProjectSettings.globalize_path(OUT_DIR + "%s/%s_icon.png" % [dir, key]))
		var w := int(table[key].width)
		if w > piece.get_width():
			notes.append("%s 母版只有 %d 宽，要 %d，不放大" % [key, piece.get_width(), w])
			w = piece.get_width()
		n += 1
		_store(_width(piece, w), "%s/%s_map.png" % [dir, key], {"sheet": str(src.sheet), "kind": str(src.kind), "category": str(src.category),
			"item": str(src.item), "n": int(src.n), "use": "map"})
	print("OLDMAPS ", n)


## 只留最大的一块（按上下左右相连算），裁到它的范围。
func _largest_blob(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	var best := 0
	var best_n := 0
	var id := 0
	for i in w * h:
		if label[i] != 0 or img.get_pixel(i % w, i / w).a <= 0.1:
			continue
		id += 1
		var n := 0
		var stack := [i]
		label[i] = id
		while not stack.is_empty():
			var c: int = stack.pop_back()
			n += 1
			for d in [1, -1, w, -w]:
				var q: int = c + d
				if q < 0 or q >= w * h or (absi(d) == 1 and q / w != c / w):
					continue
				if label[q] == 0 and img.get_pixel(q % w, q / w).a > 0.1:
					label[q] = id
					stack.append(q)
		if n > best_n:
			best_n = n
			best = id
	var out := img.duplicate() as Image
	for i in w * h:
		if label[i] != best:
			out.set_pixel(i % w, i / w, Color.TRANSPARENT)
	return out.get_region(out.get_used_rect())


# ---------- 墙纸、地板、小路 ----------
func _tiles() -> void:
	var n := 0
	var tpl := {}
	for cls in TILE_CLS:
		var p := TPL_DIR + "%s.png" % cls
		if FileAccess.file_exists(ProjectSettings.globalize_path(p)):
			tpl[cls] = _img(p)
	for key in catalog:
		var e: Dictionary = catalog[key]
		var cls := str(e.get("cls", ""))
		if not TILE_CLS.has(cls) or not e.has("texture"):
			continue
		var tex := _img("res://" + str(e.texture))
		n += 1
		var how := "底板印贴图" if tpl.has(cls) else "贴图样板（没有底板，暂用）"
		var icon: Image = _stamp(tpl[cls], tex, cls) if tpl.has(cls) else _swatch(tex, cls)
		_store(icon, "tile/%s_icon.png" % key, {"sheet": "tile_compose.png", "kind": "tile_compose", "category": TILE_CLS[cls], "item": str(e.name), "n": n,
			"key": str(key), "use": "icon", "from": [str(e.texture)], "how": how})
	print("TILES %d（底板：%s）" % [n, ",".join(tpl.keys())])


func _avg(tex: Image) -> Color:
	var acc := Vector3.ZERO
	var k := 0
	for y in range(8, tex.get_height(), 32):
		for x in range(8, tex.get_width(), 32):
			var c := tex.get_pixel(x, y)
			acc += Vector3(c.r, c.g, c.b)
			k += 1
	return Color(acc.x / k, acc.y / k, acc.z / k)


## 圆角矩形里到边的距离（像素；在外面返回负数）。
func _inset(p: Vector2, r: Rect2, radius: float) -> float:
	var q := (p - r.get_center()).abs() - r.size / 2.0 + Vector2(radius, radius)
	return -(Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - radius)


## 没有底板时的样板：墙纸是一卷（上面一个纸筒）、地板是一块带前沿的方板、小路是嵌在泥土边里的圆角方块；描边用贴图平均色压暗的本色线。
func _swatch(tex: Image, cls: String) -> Image:
	var out := Image.create(ICON, ICON, false, Image.FORMAT_RGBA8)
	var avg := _avg(tex)
	var line := Color(avg.r * 0.42, avg.g * 0.38, avg.b * 0.36)
	var face := Rect2(12, 10, 104, 90)
	var body := Rect2(12, 10, 104, 104)
	var radius := 8.0
	if cls == "wallpaper":
		face = Rect2(22, 24, 84, 92)
		body = face
		radius = 3.0
	elif cls == "path":
		body = Rect2(9, 9, 110, 110)
		face = Rect2(19, 19, 90, 90)
		radius = 16.0
	var small := tex.duplicate() as Image
	small.resize(int(face.size.x), int(face.size.x), Image.INTERPOLATE_LANCZOS)
	var soil := Color(0.63, 0.48, 0.31)
	var paper := Color(0.96, 0.93, 0.85)
	var roll := Rect2(15, 10, 98, 20)
	for y in ICON:
		for x in ICON:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _inset(p, body, radius)
			var c := Color.TRANSPARENT
			if d > 0:
				var t := small.get_pixel(clampi(x - int(face.position.x), 0, small.get_width() - 1), posmod(y - int(face.position.y), small.get_height()))
				if cls == "floor":
					c = t if y < face.end.y else Color(avg.r * 0.7, avg.g * 0.68, avg.b * 0.66)
					if absf(p.y - face.end.y) < 1.5:
						c = line
				elif cls == "path":
					var fd := _inset(p, face, 10.0)
					c = t if fd > 2.0 else (line if fd > 0 else soil)
				else:
					c = t
				if d < 3.0:
					c = line if cls != "path" else Color(0.36, 0.26, 0.17)
				c.a = clampf(d, 0.0, 1.0)
			if cls == "wallpaper":
				var rd := _inset(p, roll, 10.0)
				if rd > 0:
					var shade := 1.0 if p.y < roll.get_center().y + 2 else 0.88
					c = Color(paper.r * shade, paper.g * shade, paper.b * shade) if rd >= 3.0 else Color(0.45, 0.33, 0.22)
					c.a = clampf(rd, 0.0, 1.0)
			if c.a > 0:
				out.set_pixel(x, y, c)
	return out


## 底板印贴图：底板上纯绿色（#00C040 一系）的面换成贴图（整张贴图横向铺满绿色面的宽，往下接着铺），保留绿色面原来的亮暗；缩成图标。
func _stamp(tpl: Image, tex: Image, cls: String) -> Image:
	var w := tpl.get_width()
	var h := tpl.get_height()
	var lo := Vector2i(w, h)
	var hi := Vector2i(-1, -1)
	var lum := 0.0
	var k := 0
	for y in h:
		for x in w:
			var c := tpl.get_pixel(x, y)
			if c.a > 0.5 and _green(c) > 0.33:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
				lum += c.g
				k += 1
	if k < 100:
		notes.append("%s 底板上找不到绿色的面" % cls)
		return _swatch(tex, cls)
	lum /= k
	var bw := hi.x - lo.x + 1
	var small := tex.duplicate() as Image
	small.resize(bw, bw, Image.INTERPOLATE_LANCZOS)
	var out := tpl.duplicate() as Image
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := tpl.get_pixel(x, y)
			var a := clampf((_green(c) - 0.12) / 0.25, 0.0, 1.0)
			if c.a < 0.05 or a <= 0.0:
				continue
			var t := small.get_pixel(x - lo.x, posmod(y - lo.y, bw))
			var shade := clampf(c.g / lum, 0.8, 1.15)
			var m := maxf(c.r, c.b)  # 去掉绿色后的底色（描边和面交界的像素）
			out.set_pixel(x, y, Color(lerpf(m, t.r * shade, a), lerpf(m, t.g * shade, a), lerpf(m, t.b * shade, a), c.a))
	return _box(out, ICON_BOX, ICON)


## 有多绿：绿比红蓝高出多少（纯标记绿 #00C040 是 0.5）。
func _green(c: Color) -> float:
	return c.g - maxf(c.r, c.b)


# ---------- 原图：图标、摆设、举物走路、底板 ----------
func _batch_sheets(want: Array) -> void:
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(B_DIR + "sheets.json"))
	var names := sheets.keys()
	names.sort()
	for name in names:
		if not want.is_empty() and not name in want and not name.trim_suffix(".png") in want:
			continue
		var path := ProjectSettings.globalize_path(B_RAW + name)
		if not FileAccess.file_exists(path):
			print("MISS ", name)
			continue
		var entries: Array = sheets[name]
		var kind := str(entries[0].kind)
		if entries[0].has("rejected"):  # 整张不采用（sheets.json 里写了原因）：不切
			print("SKIP %s：%s" % [name, str(entries[0].rejected)])
			continue
		var raw := _img(B_RAW + name)
		var sheet := str(name).trim_suffix(".png")
		if kind == "hold_walk":
			ch._key(raw)
			_hold_walk(raw, sheet, str(entries[0].get("hero", "male")))
			continue
		_clear_background(raw)
		var rects := _pieces2(raw, entries.size())
		if rects.size() != entries.size():
			notes.append("%s 切出 %d 件，名单是 %d 件" % [sheet, rects.size(), entries.size()])
		if _last_split:
			notes.append("%s 有几件挨在一起，按投影硬切的，要看图" % sheet)
		var pieces: Array[Image] = []
		for r in rects:
			pieces.append(_clean_piece(raw.get_region(_tight(raw, r)), _last_split))
		var items := entries.map(func(e): return str(e.name))
		match kind:
			"icon":
				var s := {"kind": "icon", "category": "物品缺图批次"}
				for i in pieces.size():
					if i < entries.size() and entries[i].has("skip"):  # 这一件不采用（原因写在 sheets.json）
						print("SKIP %s 第 %d 件 %s：%s" % [sheet, i + 1, items[i], str(entries[i].skip)])
						continue
					_put(_box(pieces[i], ICON_BOX, ICON), "icon", sheet, i, "icon", s, items)
					_put(_width(pieces[i], MAP_SMALL), "icon", sheet, i, "map", s, items)
			"placed":
				# 同一张里占格数相同的件用同一个比例（画的时候大小关系就是对的）：每件宽不超出自己占的格数（每格 64，留 4），
				# 高不超过 max_h（sheets.json 里写，没写按一格半 96；奖杯另定，免得比主角还高）
				var ks := {}
				for i in mini(pieces.size(), entries.size()):
					var tiles := int(entries[i].get("tiles", 1))
					var k := minf((tiles * 64.0 - 4.0) / pieces[i].get_width(), float(entries[i].get("max_h", 96)) / pieces[i].get_height())
					ks[tiles] = minf(float(ks.get(tiles, 1.0)), k)
				var s := {"kind": "placed", "category": "物品缺图批次"}
				for i in pieces.size():
					var tiles := int(entries[i].get("tiles", 1)) if i < entries.size() else 1
					_put(_box(pieces[i], ICON_BOX, ICON), "placed", sheet, i, "icon", s, items)
					_put(_scaled(pieces[i], float(ks.get(tiles, 1.0))), "placed", sheet, i, "map", s, items)
			"template":
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TPL_DIR))
				for i in mini(pieces.size(), entries.size()):
					pieces[i].save_png(ProjectSettings.globalize_path(TPL_DIR + "%s.png" % str(entries[i].cls)))
				print("TEMPLATE ", pieces.size())


## 举物走路 4×4：逐格按裤子和鞋子（标记色）对齐主角走路图的同一格——比例取各格“走路图腿高 ÷ 这张腿高”的中位数，
## 腿的中线、鞋底和走路图那一格对齐；格子比走路格高 16（上面放举起的手），下边对齐。再照主角走路图拆成身体、上衣、裤子、鞋子四层。
func _hold_walk(raw: Image, sheet: String, hero: String) -> void:
	var cells: Array = ch._cells(raw, 4, 4)
	if cells.size() != 16:
		notes.append("%s 只切出 %d 格" % [sheet, cells.size()])
		return
	var b: Dictionary = _base(hero, "walk")
	var base_legs := []
	var ks := []
	for i in 16:
		var bl := _legs_box(b.img, Rect2i((i % 4) * CHAR_CELL.x, (i / 4) * CHAR_CELL.y, CHAR_CELL.x, CHAR_CELL.y))
		base_legs.append(bl)
		var tl := _legs_box(raw, cells[i])
		if bl.size.y > 4 and tl.size.y > 4:
			ks.append(float(bl.size.y) / float(tl.size.y))
	if ks.is_empty():
		notes.append("%s 找不到裤子和鞋子的标记色" % sheet)
		return
	ks.sort()
	var k: float = ks[ks.size() / 2]
	if k > 1.0:
		notes.append("%s 原图太小，要放大 %.2f 倍" % [sheet, k])
	var out := Image.create(HOLD_CELL.x * 4, HOLD_CELL.y * 4, false, Image.FORMAT_RGBA8)
	var clipped := 0
	var up := HOLD_CELL.y - CHAR_CELL.y
	for i in 16:
		var legs := _legs_box(raw, cells[i])
		var bl: Rect2i = base_legs[i]
		var piece := raw.get_region(cells[i])
		ch._shadow(piece)
		piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var cx := roundi((legs.get_center().x - cells[i].position.x) * k)
		var foot := roundi((legs.end.y - cells[i].position.y) * k)
		var bx := bl.get_center().x - (i % 4) * CHAR_CELL.x
		var by := bl.end.y - (i / 4) * CHAR_CELL.y
		if legs.size.y <= 4 or bl.size.y <= 4:  # 这一格认不出腿：居中、脚底贴格子底往上 2
			cx = piece.get_width() / 2
			foot = piece.get_height()
			bx = CHAR_CELL.x / 2
			by = CHAR_CELL.y - 2
		var cellr := Rect2i((i % 4) * HOLD_CELL.x, (i / 4) * HOLD_CELL.y, HOLD_CELL.x, HOLD_CELL.y)
		var at := cellr.position + Vector2i(bx - cx, up + by - foot)
		var dst := Rect2i(at, piece.get_size()).intersection(cellr)
		var inside := Rect2i(dst.position - at, dst.size)
		var lost := 0
		var total := 0
		for y in piece.get_height():
			for x in piece.get_width():
				if piece.get_pixel(x, y).a > 0.5:
					total += 1
					if not inside.has_point(Vector2i(x, y)):
						lost += 1
		if lost > total * 0.02:
			clipped += 1
		out.blend_rect(piece, inside, dst.position)
	if clipped > 0:
		notes.append("%s 有 %d 帧超出 %s 格子被裁掉" % [sheet, clipped, HOLD_CELL])
	var dir := "res://assets/characters/%s/" % HERO_DIR.get(hero, "protagonist")
	ch.cell_size = HOLD_CELL
	ch.out_dir = dir
	ch._layers(out, "hold", "")  # 存 hold_<层>.png，每帧最高点（举起的手）记进 anchors.json 的 hold
	ch.cell_size = CHAR_CELL
	ch.out_dir = ""
	for layer in ["body", "top", "bottom", "shoes"]:
		index.append({"file": "../characters/%s/hold_%s.png" % [HERO_DIR.get(hero, "protagonist"), layer], "sheet": sheet + ".png", "kind": "hold_walk",
			"category": "主角动作", "item": "举物走路", "n": 1, "use": "layer_" + layer, "size": [out.get_width(), out.get_height()],
			"cell": [HOLD_CELL.x, HOLD_CELL.y], "foot": 2, "hero": hero, "scale": k})
	print("HOLD %s 比例 %.3f" % [sheet, k])


# ---------- 验收图 ----------
func _qa_batch() -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/items/index.json"))
	var groups := {}
	for f in doc.files:
		var kind := str(f.kind)
		var mine := kind in ["seed_compose", "tile_compose"] or str(f.sheet).begins_with("ii_") or (kind in ["furniture", "decor"] and str(f.use) == "map")
		if not mine or kind == "hold_walk":
			continue
		var g := kind if kind.ends_with("_compose") else ("old_" + kind + "_map" if kind in ["furniture", "decor"] else str(f.sheet).trim_suffix(".png").rsplit("_", true, 1)[0])
		if not groups.has(g):
			groups[g] = []
		groups[g].append(f)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(QA_DIR))
	for g in groups:
		var files: Array = groups[g]
		files.sort_custom(func(a, b): return str(a.file) < str(b.file))
		var cols := 10
		var cell := 136
		var rows := (files.size() + cols - 1) / cols
		var board := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
		for y in board.get_height():
			for x in board.get_width():
				board.set_pixel(x, y, Color(0.80, 0.82, 0.80) if (x / 8 + y / 8) % 2 == 0 else Color(0.92, 0.93, 0.92))
		for i in files.size():
			var img := _img(OUT_DIR + str(files[i].file))
			if img == null:
				continue
			if img.get_width() > cell - 8 or img.get_height() > cell - 8:
				img = _scaled(img, minf(float(cell - 8) / img.get_width(), float(cell - 8) / img.get_height()))
			board.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % cols) * cell, (i / cols) * cell) + (Vector2i(cell, cell) - img.get_size()) / 2)
		board.save_png(ProjectSettings.globalize_path(QA_DIR + "qa_%s.png" % g))
		print("QA %s %d 件 → %sqa_%s.png" % [g, files.size(), QA_DIR, g])
	# 摆设的地图版和主角 1:1 并排（底色上的格线每格 64 源像素），看大小合不合适
	var sets := {"placed": [], "old_furniture": [], "old_decor": []}
	for f in doc.files:
		if str(f.use) != "map":
			continue
		if str(f.kind) == "placed" and str(f.sheet).begins_with("ii_"):
			sets["placed"].append(f)
		elif str(f.kind) in ["furniture", "decor"]:
			sets["old_" + str(f.kind)].append(f)
	for name in sets:
		_scale_board(sets[name], name)


func _scale_board(files: Array, name: String) -> void:
	if files.is_empty():
		return
	files.sort_custom(func(a, b): return str(a.file) < str(b.file))
	var hero := _img("res://assets/map_format/player/player_walk.png").get_region(Rect2i(0, 0, 96, 120))
	var width := 64 * 21
	var row_h := 208
	# 先排位置：一行放满换行，每行开头站一个主角
	var places := []
	var x := 128
	var row := 0
	for f in files:
		var w := int(f.size[0])
		if x + w + 16 > width:
			row += 1
			x = 128
		places.append(Vector2i(x, row))
		x += maxi(w, 48) + 24
	var board := Image.create(width, (row + 1) * row_h, false, Image.FORMAT_RGBA8)
	for y in board.get_height():
		for px in board.get_width():
			board.set_pixel(px, y, Color(0.75, 0.65, 0.5) if px % 64 == 0 or y % 64 == 0 else Color(0.84, 0.75, 0.59))
	for r in row + 1:
		board.blend_rect(hero, Rect2i(Vector2i.ZERO, hero.get_size()), Vector2i(16, r * row_h + row_h - 16 - 116))
	for i in files.size():
		var img := _img(OUT_DIR + str(files[i].file))
		var base: int = places[i].y * row_h + row_h - 16
		board.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(places[i].x, base - img.get_height()))
	board.save_png(ProjectSettings.globalize_path(QA_DIR + "qa_%s_scale.png" % name))
	print("QA 比例 %s %d 件 → %sqa_%s_scale.png" % [name, files.size(), QA_DIR, name])
