extends "res://tools/art/items_20261108/process_items.gd"
## 物品出图第二步处理（2026-11-09）：虫子（六个方向、背面腹面部件、侧面正面背后部件）、猫狗牲畜（走路图、动作表）、帽子、
## 主角拿工具干活的动作表、衣服走路跑步图（和主角原图对比，切出这一件衣服那一层）。成品照第一步存进 assets/items/<种类>/，
## 每件记一条进 .test_runs/items_index/part_s2_<n>.json（merge_index.py 和第一步一起合成 index.json）。
## Godot_console --headless --path . --script res://tools/art/items_20261108/process_step2.gd -- [part=i/N] [种类或原图名 …]
##   写了种类或原图名时是试跑：索引写进 .test_runs/items_index_test/，不进 index.json。
##   qa2 <种类> [原图名 …]：验收图 → .test_runs/items_qa/s2_<种类>.png（衣服是主角原图、这一层、换上后三列对比）。

const STEP2 := ["insect_six", "insect_parts", "insect_side", "animal_walk", "animal_act", "hat", "tool_action", "cloth_walk", "cloth_run"]
const SLICER := "res://tools/art/characters/slice_characters.gd"
const PROMPTS := "res://art_work/items_20261108/prompts.json"
const CHAR_CELL := Vector2i(96, 128)  # 和 slice_characters.gd 的 CELL、BODY_H 一样：主角走路跑步图每格、身高
const CHAR_BODY_H := 116
const TOOL_CELL := Vector2i(224, 224)  # 干活动作每格（工具举过头、往前挥，比走路格大；世界里 56×56）
const TOOL_FOOT := 28  # 干活动作脚底线离格子底边（朝下挥时工具落在脚前面，比脚低）
const VIEWS := ["back", "belly", "left", "right", "front", "rear"]
const VIEW_MAX := 256  # 虫子六个方向的母版最长边（图鉴另从原图缩 512；地图上的虫只有半格大）
const HAT_DIRS := ["down", "up", "left", "right"]
## 帽子正面宽 = 主角朝下站立帧的头宽 × 倍数（暂定，接进游戏时看画面再调）；四个方向同一比例
const HAT_WIDTH := {"草帽": 1.6, "斗笠": 1.75, "毛线帽": 1.05, "手拭头巾": 1.05, "鸭舌帽": 1.15, "渔夫帽": 1.3,
	"礼帽": 1.25, "头带": 1.02, "矿工安全帽": 1.15, "狐狸面具": 0.85, "贝雷帽": 1.2, "雪帽": 1.1}
## 动物在地图上的高（源像素，每格 64；走路图 16 帧的中位高，动作表 8 帧的中位高；暂定）
const ANIMAL_H := {"猫": 52, "犬": 58, "狗": 58, "秋田犬": 66, "日本狆": 46, "日本尖嘴犬": 52, "鸡": 46, "乌骨鸡": 42,
	"黑柴": 56, "鹌鹑": 30, "鸭": 44, "鹅": 58, "奶牛": 112, "山羊": 84, "绵羊": 84, "安哥拉兔": 40}
const SLOT_NAME := {2: "top", 3: "bottom", 4: "shoes"}

var ch  # slice_characters.gd 的实例：借它切 4×4 格子、去品红底、按标记色分类拆层
var bases := {}  # "<male|female>_<walk|run>" → {"img": 主角原图切好的整张（标记色）, "cls": 描边归层后的分类}
var notes := []  # 要人工看的：件数和提示词对不上、衣服残留标记色……
var prompts := {}  # 原图名 → 提示词


func _initialize() -> void:
	ch = load(SLICER).new()
	for lane in JSON.parse_string(FileAccess.get_file_as_string(PROMPTS)).values():
		for it in lane:
			var t := str(it.tag)
			prompts[t.substr(t.rfind("|") + 1)] = str(it.get("full", "")) + str(it.get("prompt", ""))
	var args := Array(OS.get_cmdline_user_args())
	if not args.is_empty() and args[0] == "qa2":
		_qa2(str(args[1]), args.slice(2))
		_done()
		return
	var part := 0
	var parts := 1
	var want := []
	for a in args:
		if str(a).begins_with("part="):
			var p := str(a).trim_prefix("part=").split("/")
			part = int(p[0])
			parts = int(p[1])
		else:
			want.append(str(a))
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEETS))
	var names := sheets.keys()
	names.sort()
	var k := 0
	for name in names:
		var s: Dictionary = sheets[name]
		var kind := str(s.kind)
		if not kind in STEP2:
			continue
		if not want.is_empty() and not kind in want and not name in want and not name.trim_suffix(".png") in want:
			continue
		k += 1
		if k % parts != part:
			continue
		var path := ProjectSettings.globalize_path(RAW_DIR + name)
		if not FileAccess.file_exists(path):
			print("MISS ", name)
			continue
		var raw := Image.load_from_file(path)
		raw.convert(Image.FORMAT_RGBA8)
		if kind.begins_with("insect") or kind == "hat":
			_clear_background(raw)  # 物品照第一步去底
		else:
			ch._key(raw)  # 人物、动物照 slice_characters 去底（和主角原图同一算法，颜色才对得上）
		_sheet2(raw, name.trim_suffix(".png"), s)
	var dir := "res://.test_runs/items_index/" if want.is_empty() else "res://.test_runs/items_index_test/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open(ProjectSettings.globalize_path(dir + "part_s2_%d.json" % part), FileAccess.WRITE)
	f.store_string(JSON.stringify(index, " "))
	f.close()
	for n in notes:
		print("NOTE ", n)
	print("DONE s2 part %d/%d：%d 件" % [part, parts, index.size()])
	_done()


func _done() -> void:
	ch.free()
	quit()


func _sheet2(raw: Image, sheet: String, s: Dictionary) -> void:
	var kind := str(s.kind)
	var items: Array = s.get("items", [])
	match kind:
		"insect_six":
			# 2 行 3 列：背面、腹面、左侧面 / 右侧面、正前方、正后方；图鉴和背包图标用背面（美术标准 §24）
			var cells: Array = ch._cells(raw, 2, 3)
			if cells.size() != 6:
				notes.append("%s 只切出 %d 个方向" % [sheet, cells.size()])
			var pieces := []
			for r in cells:
				pieces.append(_trim(_clean_piece(raw.get_region(_tight(raw, r)))))
			var k := _common_k(pieces, VIEW_MAX)
			for i in pieces.size():
				_put(_scaled(pieces[i], k) if k < 1.0 else pieces[i], "insect", sheet, i, "view_" + VIEWS[mini(i, 5)], s, items, 0)
			if not pieces.is_empty():
				_put(_box(pieces[0], CODEX_BOX, CODEX), "insect", sheet, 0, "codex", s, items, 0)
				_put(_box(pieces[0], ICON_BOX, ICON), "insect", sheet, 0, "icon", s, items, 0)
		"insect_parts", "insect_side":
			# 三行部件，同一张的部件同一比例（拼骨架要用相对大小）；名字按提示词的排法，件数对不上的按行编号
			var rows := _row_pieces(raw, 3)
			var counts := rows.map(func(r): return r.size())
			var pieces := []
			for r in rows.size():
				for j in rows[r].size():
					pieces.append([r, j, _trim(_clean_piece(raw.get_region(_tight(raw, rows[r][j]))))])
			var k := _common_k(pieces.map(func(e): return e[2]), MASTER_MAX)
			for n in pieces.size():
				var e: Array = pieces[n]
				_put(_scaled(e[2], k) if k < 1.0 else e[2], "insect_parts", sheet, n, _part_name(kind, e[0], e[1], counts), s, items, 0)
			if kind == "insect_parts" and (counts[0] < 4 or counts[1] < 5 or counts[2] < 3):
				notes.append("%s 部件每行 %s（提示词是 4、5、3 件起）" % [sheet, counts])
		"animal_act" when sheet.ends_with("_silkworm"):
			# 蚕不画走路和动作，画的是一排 5 个样子（小黑蚕、吃桑叶的白蚕、吐丝结茧、蚕茧、蚕蛾）：各存一张同比例母版
			var rects := _pieces2(raw, 5)
			var pieces := []
			for r in rects:
				pieces.append(_trim(_clean_piece(raw.get_region(_tight(raw, r)), _last_split)))
			var k := _common_k(pieces, MASTER_MAX)
			for i in pieces.size():
				_put(_scaled(pieces[i], k) if k < 1.0 else pieces[i], "animal", sheet, i, "stage_%d" % (i + 1), s, items, 0)
		"animal_walk", "animal_act":
			# 走路 4×4（朝下、朝上、朝左、朝右各 4 帧）、动作 2×4（都朝右下）；按身高缩、脚底对齐排进统一格子
			var grid := Vector2i(4, 4) if kind == "animal_walk" else Vector2i(4, 2)
			var cells: Array = ch._cells(raw, grid.y, grid.x)
			if cells.size() != grid.x * grid.y:
				notes.append("%s 只切出 %d 格" % [sheet, cells.size()])
				return
			var hs := cells.map(func(c): return c.size.y)
			hs.sort()
			var k := float(_animal_h(str(items[0]) if not items.is_empty() else "")) / float(hs[hs.size() / 2])
			var big := Vector2i.ZERO
			for c in cells:
				big = big.max(Vector2i(roundi(c.size.x * k), roundi(c.size.y * k)))
			var cell := Vector2i(_up8(big.x + 4), _up8(big.y + 4))
			var out := Image.create(cell.x * 4, cell.y * grid.y, false, Image.FORMAT_RGBA8)
			for i in cells.size():
				ch._paste(out, raw.get_region(cells[i]), k, i, cell)
			_put(out, "animal", sheet, 0, kind.trim_prefix("animal_"), s, items, 0)
			index[-1]["cell"] = [cell.x, cell.y]
		"hat":
			# 3 行（3 顶）× 4 列（朝下、朝上、朝左、朝右）；男女主角共用，按头顶位置贴
			var cells: Array = ch._cells(raw, 3, 4)
			if cells.size() != 12:
				notes.append("%s 只切出 %d 格" % [sheet, cells.size()])
				return
			var head := _head_width("male")
			for r in 3:
				var front := _trim(_clean_piece(raw.get_region(_tight(raw, cells[r * 4]))))
				var k := float(HAT_WIDTH.get(str(items[r]), 1.2)) * head / float(front.get_width())
				for d in 4:
					var piece := _trim(_clean_piece(raw.get_region(_tight(raw, cells[r * 4 + d]))))
					_put(_scaled(piece, k), "hat", sheet, r, "map_" + HAT_DIRS[d], s, items, r)
		"tool_action":
			_tool_action(raw, sheet, s, items)
		"cloth_walk", "cloth_run":
			var hero := str(s.get("hero", "male"))
			var slot := _slot(sheet)
			if slot.is_empty():
				notes.append("%s 提示词里找不到换的是哪件" % sheet)
				return
			var cells: Array = ch._cells(raw, 4, 4)
			if cells.size() != 16:
				notes.append("%s 只切出 %d 格" % [sheet, cells.size()])
				return
			var hs := cells.map(func(c): return c.size.y)
			hs.sort()
			var k := float(CHAR_BODY_H) / float(hs[8])  # 和主角原图同一个缩法（slice_characters.gd 的 _one）
			var o := Image.create(CHAR_CELL.x * 4, CHAR_CELL.y * 4, false, Image.FORMAT_RGBA8)
			for i in 16:
				ch._paste(o, raw.get_region(cells[i]), k, i, CHAR_CELL)
			var layer := _garment(o, _base(hero, kind.trim_prefix("cloth_")), slot, sheet)
			_put(layer, "cloth", sheet, 0, "layer_" + "_".join(slot.map(func(n): return SLOT_NAME[n])), s, items, 0)
			index[-1]["hero"] = hero
			index[-1]["cell"] = [CHAR_CELL.x, CHAR_CELL.y]


## 干活动作表 4×4（朝下、朝上、朝左、朝右各 4 帧）：下半身每帧都一样，按裤子和鞋子（标记色）的高度对齐主角走路图的站立帧定比例，
## 腿的中线放格子中线、鞋底放格子底往上 TOOL_FOOT 像素；再照主角原图拆成身体、上衣、裤子、鞋子四层（工具暂时在身体层，按等级换色以后再拆）。
func _tool_action(raw: Image, sheet: String, s: Dictionary, items: Array) -> void:
	var hero := str(s.get("hero", "male"))
	var cells: Array = ch._cells(raw, 4, 4)
	if cells.size() != 16:
		notes.append("%s 只切出 %d 格" % [sheet, cells.size()])
		return
	var b: Dictionary = _base(hero, "walk")
	var ks := []
	for row in 4:
		var bl := _legs_box(b.img, Rect2i(0, row * CHAR_CELL.y, CHAR_CELL.x, CHAR_CELL.y))
		for c in 4:
			var tl := _legs_box(raw, cells[row * 4 + c])
			if bl.size.y > 4 and tl.size.y > 4:
				ks.append(float(bl.size.y) / float(tl.size.y))
	if ks.is_empty():
		notes.append("%s 找不到裤子和鞋子的标记色" % sheet)
		return
	ks.sort()
	var k: float = ks[ks.size() / 2]
	var out := Image.create(TOOL_CELL.x * 4, TOOL_CELL.y * 4, false, Image.FORMAT_RGBA8)
	var clipped := 0
	for i in 16:
		var legs := _legs_box(raw, cells[i])
		if legs.size.y <= 4:
			legs = cells[i]
		var piece := raw.get_region(cells[i])
		ch._shadow(piece)
		piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var cx := roundi((legs.get_center().x - cells[i].position.x) * k)
		var foot := roundi((legs.end.y - cells[i].position.y) * k)
		var cellr := Rect2i((i % 4) * TOOL_CELL.x, (i / 4) * TOOL_CELL.y, TOOL_CELL.x, TOOL_CELL.y)
		var at := cellr.position + Vector2i(TOOL_CELL.x / 2 - cx, TOOL_CELL.y - TOOL_FOOT - foot)
		var dst := Rect2i(at, piece.get_size()).intersection(cellr)
		var inside := Rect2i(dst.position - at, dst.size)
		var lost := 0  # 裁掉的不透明像素（格子框边上带进来的隔壁碎块不算：超过 2% 才报）
		var total := 0
		for y in piece.get_height():
			for x in piece.get_width():
				if piece.get_pixel(x, y).a > 0.5:
					total += 1
					if not inside.has_point(Vector2i(x, y)):
						lost += 1
		if lost > total * 0.02:
			clipped += 1
		out.blend_rect(piece, Rect2i(dst.position - at, dst.size), dst.position)
	if clipped > 0:
		notes.append("%s 有 %d 帧超出 %s 格子被裁掉" % [sheet, clipped, TOOL_CELL])
	var rel := "tool_action/%s/" % sheet
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + rel))
	ch.cell_size = TOOL_CELL
	ch.out_dir = OUT_DIR + rel
	ch._layers(out, "work", "")
	ch.cell_size = CHAR_CELL
	ch.out_dir = ""
	for layer in ["body", "top", "bottom", "shoes"]:
		index.append({"file": rel + "work_%s.png" % layer, "sheet": sheet + ".png", "kind": "tool_action", "category": str(s.get("category", "")),
			"item": str(items[0]) if not items.is_empty() else "", "n": 1, "use": "layer_" + layer, "size": [out.get_width(), out.get_height()],
			"cell": [TOOL_CELL.x, TOOL_CELL.y], "foot": TOOL_FOOT, "hero": hero})


## 衣服那一层：衣服图是在主角原图上只改画这一件（别的衣服保持标记色），逐帧和主角原图对齐后——
## 主角原图里这件衣服的范围（外扩 1 像素）内，不是别的衣服标记色的都算这一件（露出来的皮肤也在这层，比如背心、短裤）；
## 范围外和原图不一样、又和这件连着的也算（长袖、长外套、长靴、背带）；脖子往上 4 像素以外的头部不要，鞋子只到鞋面往上 28 像素。
func _garment(o: Image, b: Dictionary, slot: Array, sheet: String) -> Image:
	var w := o.get_width()
	ch.cell_size = CHAR_CELL
	var both: Array = ch._classes(o, true)
	var oc: PackedByteArray = both[1]
	var bimg: Image = b.img
	var bc: PackedByteArray = b.cls
	var out := Image.create(o.get_width(), o.get_height(), false, Image.FORMAT_RGBA8)
	var cw := CHAR_CELL.x
	var chh := CHAR_CELL.y
	for f in 16:
		var origin := Vector2i((f % 4) * cw, (f / 4) * chh)
		var region := PackedByteArray()
		region.resize(cw * chh)
		var neck := chh
		var shoe_top := chh
		for y in chh:
			for x in cw:
				var n := bc[(origin.y + y) * w + origin.x + x]
				if n == 2:
					neck = mini(neck, y)
				if n == 4:
					shoe_top = mini(shoe_top, y)
				if slot.has(n):
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							if x + dx >= 0 and y + dy >= 0 and x + dx < cw and y + dy < chh:
								region[(y + dy) * cw + x + dx] = 1
		var shift := _align(bimg, o, origin, neck)
		var state := PackedByteArray()  # 1 这件衣服 2 候选
		state.resize(cw * chh)
		for y in chh:
			for x in cw:
				var q := origin + Vector2i(x, y) + shift
				if q.x < origin.x or q.y < origin.y or q.x >= origin.x + cw or q.y >= origin.y + chh:
					continue
				var oq := o.get_pixelv(q)
				if oq.a < 0.05:
					continue
				var on := oc[q.y * w + q.x]
				if on >= 2 and on <= 4 and not slot.has(on):
					continue  # 别的衣服（还是标记色）
				if region[y * cw + x] == 1:
					state[y * cw + x] = 1
				elif y < neck - 4 or (slot == [4] and y < shoe_top - 28):
					continue  # 头部不要；鞋子顶多到膝盖（长靴）
				elif not _same_as_base(bimg, bc, origin + Vector2i(x, y), oq):
					state[y * cw + x] = 2
		var stack := []
		for i in state.size():
			if state[i] == 1:
				stack.append(i)
		while not stack.is_empty():
			var i: int = stack.pop_back()
			var px := i % cw
			var py := i / cw
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := px + dx
					var ny := py + dy
					if nx >= 0 and ny >= 0 and nx < cw and ny < chh and state[ny * cw + nx] == 2:
						state[ny * cw + nx] = 1
						stack.append(ny * cw + nx)
		_drop_specks(state, cw, chh)
		for i in state.size():
			if state[i] == 1:
				var p := origin + Vector2i(i % cw, i / cw)
				out.set_pixelv(p, o.get_pixelv(p + shift))
	return out


## 一帧里这件衣服的像素按 8 邻接连成块，太小的块（不到 20 像素，也不到最大块的 15%）去掉：对不齐留下的描边碎点。
func _drop_specks(state: PackedByteArray, cw: int, chh: int) -> void:
	var label := PackedInt32Array()
	label.resize(state.size())
	var sizes := [0]
	for i in state.size():
		if state[i] != 1 or label[i] != 0:
			continue
		var id := sizes.size()
		var count := 0
		var stack := [i]
		label[i] = id
		while not stack.is_empty():
			var c: int = stack.pop_back()
			count += 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := c % cw + dx
					var ny := c / cw + dy
					if nx >= 0 and ny >= 0 and nx < cw and ny < chh and state[ny * cw + nx] == 1 and label[ny * cw + nx] == 0:
						label[ny * cw + nx] = id
						stack.append(ny * cw + nx)
		sizes.append(count)
	var most := 0
	for v in sizes:
		most = maxi(most, v)
	for i in state.size():
		if state[i] == 1:
			var n: int = sizes[label[i]]
			if n < 20 and n < most * 0.15:
				state[i] = 0


## 头部（脖子以上）不透明的样子最吻合的平移（±4 像素，隔一个像素取样）。
func _align(bimg: Image, o: Image, origin: Vector2i, neck: int) -> Vector2i:
	var best := Vector2i.ZERO
	var best_score := -(1 << 30)
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var score := 0
			for y in range(0, mini(neck, CHAR_CELL.y), 2):
				for x in range(0, CHAR_CELL.x, 2):
					var a := bimg.get_pixel(origin.x + x, origin.y + y).a > 0.5
					var qx := x + dx
					var qy := y + dy
					var c := false
					if qx >= 0 and qy >= 0 and qx < CHAR_CELL.x and qy < CHAR_CELL.y:
						c = o.get_pixel(origin.x + qx, origin.y + qy).a > 0.5
					if a and c:
						score += 1
					elif a != c:
						score -= 1
			if score > best_score or (score == best_score and absi(dx) + absi(dy) < absi(best.x) + absi(best.y)):
				best_score = score
				best = Vector2i(dx, dy)
	return best


## 原图这里（3×3 以内）是身体、颜色也差不多：没变的皮肤、头发、手。
func _same_as_base(bimg: Image, bc: PackedByteArray, p: Vector2i, c: Color) -> bool:
	var w := bimg.get_width()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := p + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= bimg.get_height() or bc[q.y * w + q.x] != 1:
				continue
			var b := bimg.get_pixelv(q)
			if absf(b.r - c.r) + absf(b.g - c.g) + absf(b.b - c.b) < 0.3:
				return true
	return false


## 主角原图（标记色）按 slice_characters.gd 同样切好缩好的整张和分类。
func _base(hero: String, motion: String) -> Dictionary:
	var key := hero + "_" + motion
	if bases.has(key):
		return bases[key]
	var raw = ch._load("protagonist_female" if hero == "female" else "protagonist", motion)
	var cells: Array = ch._cells(raw, 4, 4)
	var hs := cells.map(func(c): return c.size.y)
	hs.sort()
	var k := float(CHAR_BODY_H) / float(hs[8])
	var img := Image.create(CHAR_CELL.x * 4, CHAR_CELL.y * 4, false, Image.FORMAT_RGBA8)
	for i in 16:
		ch._paste(img, raw.get_region(cells[i]), k, i, CHAR_CELL)
	ch.cell_size = CHAR_CELL
	bases[key] = {"img": img, "cls": ch._classes(img)[1]}
	return bases[key]


## 主角朝下站立帧的头宽（含头发）：脖子（上衣最上面一行）以上最宽的一行。
func _head_width(hero: String) -> float:
	var b: Dictionary = _base(hero, "walk")
	var w: int = b.img.get_width()
	var neck := CHAR_CELL.y
	for y in CHAR_CELL.y:
		for x in CHAR_CELL.x:
			if b.cls[y * w + x] == 2:
				neck = mini(neck, y)
	var widest := 1
	for y in neck:
		var lo := -1
		var hi := -1
		for x in CHAR_CELL.x:
			if b.img.get_pixel(x, y).a > 0.5:
				if lo < 0:
					lo = x
				hi = x
		if lo >= 0:
			widest = maxi(widest, hi - lo + 1)
	return float(widest)


## 这一格里裤子（蓝）和鞋子（红，只认下半截）标记色的外框：只算每行够多的（去品红底后衣服边上会有零星发蓝的半透明边）。
func _legs_box(img: Image, r: Rect2i) -> Rect2i:
	var blue := PackedInt32Array()
	var red := PackedInt32Array()
	blue.resize(r.size.y)
	red.resize(r.size.y)
	var xs := 0.0
	var nx := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.s > 0.45 and c.h > 0.55 and c.h < 0.72:
				blue[y - r.position.y] += 1
			elif c.s > 0.55 and c.v > 0.3 and (c.h < 0.04 or c.h > 0.94) and y > r.position.y + r.size.y / 2:
				red[y - r.position.y] += 1
	var most := 0
	for v in blue:
		most = maxi(most, v)
	var need := maxi(3, int(most * 0.15))
	# 裤子：够多的行里最长的一段
	var top := -1
	var best := 0
	var run_start := -1
	for y in r.size.y + 1:
		var ok := y < r.size.y and blue[y] >= need
		if ok and run_start < 0:
			run_start = y
		elif not ok and run_start >= 0:
			if y - run_start > best:
				best = y - run_start
				top = run_start
			run_start = -1
	if top < 0:
		return Rect2i()
	var bottom := top + best - 1
	for y in range(top, r.size.y):
		if red[y] >= 3:
			bottom = maxi(bottom, y)
	for y in range(top, bottom + 1):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, r.position.y + y)
			if c.a >= 0.5 and ((c.s > 0.45 and c.h > 0.55 and c.h < 0.72) or (c.s > 0.55 and c.v > 0.3 and (c.h < 0.04 or c.h > 0.94))):
				xs += x
				nx += 1
	var cx := roundi(xs / maxi(1, nx))
	return Rect2i(cx - 10, r.position.y + top, 21, bottom - top + 1)


## 衣服图换的是哪件：提示词“只把……换成”。
func _slot(sheet: String) -> Array:
	var m := RegEx.create_from_string("只把(.+?)换成").search(str(prompts.get(sheet + ".png", "")))
	if m == null:
		return []
	var what := m.get_string(1)
	if what.begins_with("上衣和裤子"):
		return [2, 3]
	if what.begins_with("上衣"):
		return [2]
	if what.begins_with("裤子"):
		return [3]
	if what.begins_with("鞋"):
		return [4]
	return []


## 分三行的部件表：先按横向投影在行与行之间最空处下刀，再在每行里按块切（小块阈值放低，触角、细腿也要算一件），从左到右。
func _row_pieces(img: Image, nrows: int) -> Array:
	var w := img.get_width()
	var d := img.get_data()
	var m := PackedByteArray()
	m.resize(w * img.get_height())
	for i in m.size():
		if d[i * 4 + 3] > 127:
			m[i] = 1
	var cuts: PackedInt32Array = ch._cuts(ch._profile(m, w, Rect2i(Vector2i.ZERO, img.get_size()), true), nrows, 0)
	var boxes := _blob_boxes(img, 0.08)
	var rows := []
	for r in nrows:
		rows.append([])
	if boxes.is_empty():
		return rows
	var small := maxi(6, int(boxes[0].count * 0.004))
	var big := boxes.filter(func(b): return b.count >= small)
	_merge_bits(big, boxes.filter(func(b): return b.count < small))
	var grouped := []
	for r in nrows:
		grouped.append([])
	for g in big:
		var cy: int = g.rect.get_center().y
		var r := 0
		while r < nrows - 1 and cy >= cuts[r + 1]:
			r += 1
		grouped[r].append(g)
	# 同一行里比这行一般的件小很多（不到中位数的 20%）、又离别的件不到 30 像素的，是断开的碎块（触角尖、爪尖），并进最近那件
	for r in nrows:
		var row: Array = grouped[r]
		if row.size() < 3:
			continue
		var counts := row.map(func(g): return g.count)
		counts.sort()
		var median: int = counts[counts.size() / 2]
		var keep := row.filter(func(g): return g.count >= median * 0.2)
		var bits := row.filter(func(g): return g.count < median * 0.2)
		for b in bits:
			var best = null
			var bd := INF
			for g in keep:
				var gap := _rect_gap(g.rect, b.rect)
				if gap < bd:
					bd = gap
					best = g
			if best != null and bd <= 30.0:
				best.rect = best.rect.merge(b.rect)
			else:
				keep.append(b)
		grouped[r] = keep
	for r in nrows:
		for g in grouped[r]:
			rows[r].append(g.rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
		rows[r].sort_custom(func(a, b): return a.position.x < b.position.x)
	return rows


## 部件名：背面腹面部件表 第一行 整只、头、胸、腹，后面是翅膀；第二行 触角、口器、前腿、中腿、后腿（口器、触角常画成两件：
## 最后三件当前中后腿、第一件当触角、中间的当口器）；第三行 腹面的头、胸、腹，多出来的按编号。
## 侧面正面背后部件表 第一行 侧面的头、胸、腹，后面是翅膀和腿；第二行 正面的头、胸，后面是前腿；第三行 背后的腹部末端，后面是翅膀和后腿。
## 件数太少对不上的（没有某个部位、蜘蛛这种）按行编号：body/limb/belly + 第几个。
func _part_name(kind: String, row: int, j: int, counts: Array) -> String:
	var n: int = counts[row]
	if kind == "insect_parts":
		if row == 0:
			if n < 4:
				return "body%d" % (j + 1)
			return ["whole", "head", "thorax", "abdomen"][j] if j < 4 else "wing%d" % (j - 3)
		if row == 1:
			if n < 4:
				return "limb%d" % (j + 1)
			if j >= n - 3:
				return ["leg_front", "leg_mid", "leg_hind"][j - (n - 3)]
			if n == 4:
				return "limb1"  # 触角和口器只画了一样
			if j == 0:
				return "antenna"
			return "mouth" if n == 5 else "mouth%d" % j
		if n < 3:
			return "belly%d" % (j + 1)
		return ["head_belly", "thorax_belly", "abdomen_belly"][j] if j < 3 else "belly%d" % (j + 1)
	var prefix: String = ["side", "front", "rear"][row]
	var named: Array = [["side_head", "side_thorax", "side_abdomen"], ["front_head", "front_thorax"], ["rear_abdomen"]][row]
	return named[j] if j < named.size() else "%s%d" % [prefix, j + 1]


func _animal_h(name: String) -> int:
	if ANIMAL_H.has(name):
		return ANIMAL_H[name]
	for key in ["猫", "犬", "狗"]:
		if name.ends_with(key):
			return ANIMAL_H[key]
	notes.append("%s 没定身高，先按 64" % name)
	return 64


func _up8(v: int) -> int:
	return (v + 7) / 8 * 8


func _trim(img: Image) -> Image:
	var u := img.get_used_rect()
	return img.get_region(u) if u.size.x > 0 and u.size.y > 0 else img


## 一组同比例存的图：最大的那张最长边不超过 m。
func _common_k(pieces: Array, m: int) -> float:
	var big := 1
	for p in pieces:
		big = maxi(big, maxi(p.get_width(), p.get_height()))
	return minf(1.0, float(m) / big)


## 第二步验收图。衣服：每张原图一行，四个方向的站立帧各三格（主角原图、这一层、换上后：原图去掉这件再按身体、裤子、鞋子、上衣的顺序叠上这层）；
## 别的种类：按索引把成品原尺寸排在棋盘底上（太宽的缩到 1800 以内）。
func _qa2(kind: String, only: Array) -> void:
	var entries := []
	for dirname in ["res://.test_runs/items_index/", "res://.test_runs/items_index_test/"]:
		var dir := DirAccess.open(ProjectSettings.globalize_path(dirname))
		if dir == null:
			continue
		for f in dir.get_files():
			if f.begins_with("part_s2_") and f.ends_with(".json"):
				for e in JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(dirname + f))):
					if str(e.kind) == kind and (only.is_empty() or str(e.sheet).trim_suffix(".png") in only):
						entries.append(e)
	entries.sort_custom(func(a, b): return str(a.file) < str(b.file))
	var seen := {}
	entries = entries.filter(func(e):
		if seen.has(e.file):
			return false
		seen[e.file] = true
		return true)
	var tiles := []  # 每行一组图
	if kind.begins_with("cloth"):
		for e in entries:
			var layer := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + str(e.file)))
			layer.convert(Image.FORMAT_RGBA8)
			var b: Dictionary = _base(str(e.get("hero", "male")), str(e.kind).trim_prefix("cloth_"))
			var slot := _slot(str(e.sheet).trim_suffix(".png"))
			var at_n: int = 2 if slot.has(2) else slot[0]  # 整套和上衣一样最后叠
			var row := []
			for f in [0, 4, 8, 12]:
				var r := Rect2i((f % 4) * CHAR_CELL.x, (f / 4) * CHAR_CELL.y, CHAR_CELL.x, CHAR_CELL.y)
				var worn := Image.create(CHAR_CELL.x, CHAR_CELL.y, false, Image.FORMAT_RGBA8)
				for n in [1, 3, 4, 2]:
					if slot.has(n):
						if n == at_n:
							worn.blend_rect(layer.get_region(r), Rect2i(Vector2i.ZERO, r.size), Vector2i.ZERO)
						continue
					var part := Image.create(CHAR_CELL.x, CHAR_CELL.y, false, Image.FORMAT_RGBA8)
					for y in r.size.y:
						for x in r.size.x:
							if b.cls[(r.position.y + y) * b.img.get_width() + r.position.x + x] == n:
								part.set_pixel(x, y, b.img.get_pixel(r.position.x + x, r.position.y + y))
					worn.blend_rect(part, Rect2i(Vector2i.ZERO, r.size), Vector2i.ZERO)
				row.append_array([b.img.get_region(r), layer.get_region(r), worn])
			tiles.append(row)
	else:
		for e in entries:
			var img := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + str(e.file)))
			img.convert(Image.FORMAT_RGBA8)
			if tiles.is_empty() or tiles[-1].size() >= (16 if img.get_width() <= 160 else maxi(1, 1800 / (img.get_width() + 6))):
				tiles.append([])
			tiles[-1].append(img)
	var gap := 6
	var width := 0
	var height := gap
	for row in tiles:
		var rw := gap
		var rh := 0
		for img in row:
			rw += img.get_width() + gap
			rh = maxi(rh, img.get_height())
		width = maxi(width, rw)
		height += rh + gap
	var out := Image.create(maxi(1, width), maxi(1, height), false, Image.FORMAT_RGBA8)
	for y in out.get_height():
		for x in out.get_width():
			out.set_pixel(x, y, Color(0.86, 0.86, 0.86) if (x / 8 + y / 8) % 2 == 0 else Color(0.97, 0.97, 0.97))
	var at := Vector2i(gap, gap)
	for row in tiles:
		var rh := 0
		for img in row:
			out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
			at.x += img.get_width() + gap
			rh = maxi(rh, img.get_height())
		at = Vector2i(gap, at.y + rh + gap)
	if out.get_width() > 1800:
		out.resize(1800, maxi(1, roundi(out.get_height() * 1800.0 / out.get_width())), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/items_qa/"))
	out.save_png(ProjectSettings.globalize_path("res://.test_runs/items_qa/s2_%s.png" % kind))
	print("QA2 %s：%d 件" % [kind, entries.size()])
