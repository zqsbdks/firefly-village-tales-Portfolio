extends "res://tools/art/item_test/prepare_items.gd"
## 物品重新设计出图的第一步处理（2026-11-09）：art_work/items_20261108/raw/ 的原图按 sheets.json 每张的种类去品红底、切件，
## 按美术标准 §24 缩出背包图标、图鉴、地图版，存进 assets/items/<种类>/，每件记一条进 .test_runs/items_index/part_<n>.json
## （merge_index.py 合成 assets/items/index.json：文件 → 物品名、类别、原图、用途）。
## Godot_console --headless --path . --script res://tools/art/items_20261108/process_items.gd -- [part=i/N] [种类或原图名 …]
##   不写种类就处理第一步的全部种类；part=i/N 只处理第 i 份（几个进程并行）。
##   qa <种类>：按 index 把这类的成品拼成一张棋盘底验收图 → .test_runs/items_qa/<种类>.png；qa sheets=原图1,原图2 只拼这几张 → pick.png。
## 第二步（虫子部件、衣服和帽子、动物、工具动作）另做，这里不处理。

const RAW_DIR := "res://art_work/items_20261108/raw/"
const OUT_DIR := "res://assets/items/"
const SHEETS := "res://art_work/items_20261108/sheets.json"
const STEP1 := ["icon", "cloth_icon", "tool", "fish", "machine", "placed", "crop_stages", "tree_seasons", "tree_stages",
	"ftree_seasons", "ftree_stages", "survey", "grass", "stone", "rock", "node", "other", "furniture", "decor", "tile", "building"]
const MAP_SMALL := 44  # 能捡的小东西地图版宽（约 0.7 格，每格 64 源像素）
const MAP_ONE := 60  # 机器、农用设备地图版宽（约一格）
const MAP_CROP := 60  # 作物可收获那一株宽（约一格）
const MAP_TREE := 148  # 长成的树宽（约 2.3 格）
const FRUIT_ON_TREE := 22  # 挂在果树上的果子宽（约三分之一格）
const MASTER_MAX := 512  # 地图大小要按每件定的（家具、装饰、石头、建筑……）先存成最长边不超过这个的母版

var index := []
var _last_split := false  # 上一次 _pieces2 是不是按竖向投影切的（切口边上会带进隔壁的一小截）
var _split_sheets := false  # 这张原图有没有用到投影切


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if not args.is_empty() and args[0] == "qa":
		_qa(str(args[1]))
		quit()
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
		if not kind in STEP1:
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
		_clear_background(raw)
		_split_sheets = false
		_sheet(raw, name.trim_suffix(".png"), s)
		if _split_sheets:
			print("SPLIT ", name)  # 几件挨在一起、只能按投影硬切的原图：要逐张看，切不干净的重画
	# 筛选重做只产出候选分片，不能用子集覆盖全量正式分片。
	var index_dir := "res://.test_runs/items_index/" if want.is_empty() else "res://.test_runs/items_index_test/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(index_dir))
	var f := FileAccess.open(ProjectSettings.globalize_path(index_dir + "part_%d.json" % part), FileAccess.WRITE)
	f.store_string(JSON.stringify(index, " "))
	f.close()
	print("DONE part %d/%d：%d 件" % [part, parts, index.size()])
	quit()


func _sheet(raw: Image, sheet: String, s: Dictionary) -> void:
	var kind := str(s.kind)
	var items: Array = s.get("items", [])
	var dir := kind
	match kind:
		"icon", "cloth_icon":
			var rects := _pieces2(raw, items.size())
			for i in rects.size():
				var piece := _clean_piece(raw.get_region(_tight(raw, rects[i])), _last_split)
				_put(_box(piece, ICON_BOX, ICON), dir, sheet, i, "icon", s, items)
				if kind == "icon":
					_put(_width(piece, MAP_SMALL), dir, sheet, i, "map", s, items)
				if str(s.get("category", "")) == "水果":  # 挂在果树上的单个果子（2026-11-09 用户定：结果时程序贴上去，摘时掉下来）
					_put(_width(piece, FRUIT_ON_TREE), dir, sheet, i, "on_tree", s, items)
		"tool":
			var rects := _pieces2(raw, items.size())
			for i in rects.size():
				_put(_box(_clean_piece(raw.get_region(_tight(raw, rects[i])), _last_split), ICON_BOX, ICON), dir, sheet, i, "icon", s, items)
		"fish":
			var piece := _clean_piece(raw.get_region(_tight(raw, _pieces2(raw, 1)[0])))
			_put(_box(piece, CODEX_BOX, CODEX), dir, sheet, 0, "codex", s, items)
			_put(_box(_rotated(_width(piece, 150), 35.0), ICON_BOX, ICON), dir, sheet, 0, "icon", s, items)
		"machine":
			# 同一台机器的三个状态（空着、工作中、做好了）同一比例；图标用空着那件
			var rects := _pieces2(raw, 3)
			var k := float(MAP_ONE) / _tight(raw, rects[0]).size.x
			for i in rects.size():
				var piece := _clean_piece(raw.get_region(_tight(raw, rects[i])))
				_put(_scaled(piece, k), dir, sheet, i, ["map_empty", "map_working", "map_done"][mini(i, 2)], s, items, 0)
				if i == 0:
					_put(_box(piece, ICON_BOX, ICON), dir, sheet, 0, "icon", s, items)
		"placed":
			var rects := _pieces2(raw, items.size())
			for i in rects.size():
				var piece := _clean_piece(raw.get_region(_tight(raw, rects[i])))
				_put(_box(piece, ICON_BOX, ICON), dir, sheet, i, "icon", s, items)
				_put(_width(piece, MAP_ONE), dir, sheet, i, "map", s, items)
		"crop_stages":
			# 种下、发芽、半熟、可收获、枯萎，同一比例，可收获那株约一格宽
			var rects := _pieces2(raw, 5)
			var k := float(MAP_CROP) / _tight(raw, rects[mini(3, rects.size() - 1)]).size.x
			for i in rects.size():
				_put(_scaled(raw.get_region(_tight(raw, rects[i])), k), dir, sheet, i, "stage_%d" % i, s, items, 0)
		"tree_seasons", "ftree_seasons":
			# 树：平时、盖雪两件；果树：春、夏、秋、冬、结果五件。同一比例，第一件约 2.3 格宽
			var uses := _tree_uses(sheet, kind)
			var rects := _pieces2(raw, uses.size())
			var k := float(MAP_TREE) / _tight(raw, rects[0]).size.x
			for i in rects.size():
				if uses[mini(i, uses.size() - 1)] == "fruit":
					continue  # 结满果子的那张不进游戏：结果时把单个果子（水果图标另缩的 on_tree）贴在树冠上
				_put(_scaled(raw.get_region(_tight(raw, rects[i])), k), dir, sheet, i, "map_" + uses[mini(i, uses.size() - 1)], s, items, 0)
		"tree_stages", "ftree_stages":
			# 树：冒芽、小苗、小树、树桩；果树多一件小树冬天。成长阶段和长成的树不在一张图上，暂定按树桩约一格宽定比例
			var uses := _tree_uses(sheet, kind)
			var rects := _pieces2(raw, uses.size())
			var k := float(MAP_ONE) / _tight(raw, rects[rects.size() - 1]).size.x
			for i in rects.size():
				_put(_scaled(raw.get_region(_tight(raw, rects[i])), k), dir, sheet, i, "map_" + uses[mini(i, uses.size() - 1)], s, items, 0)
		"furniture", "decor":
			var rects := _pieces2(raw, items.size())
			for i in rects.size():
				var piece := _clean_piece(raw.get_region(_tight(raw, rects[i])), _last_split)
				_put(_box(piece, ICON_BOX, ICON), dir, sheet, i, "icon", s, items)
				_put(_fit_max(piece, MASTER_MAX), dir, sheet, i, "master", s, items)
		"tile":
			var rects := _pieces2(raw, items.size())
			for i in rects.size():
				var piece := raw.get_region(_tight(raw, rects[i]))
				_put(_center_square(piece), dir, sheet, i, "texture", s, items)
		"building":
			var piece := raw.get_region(_tight(raw, _pieces2(raw, 1)[0]))
			_put(_fit_max(piece, 1024), dir, sheet, 0, "master", s, items)
		_:
			# 地图上的东西（调查物、草、石头、大岩石、矿点、别的可破坏的）：件数不固定，按块切，一排或两排按行编号
			var rects := _all_pieces(raw)
			for i in rects.size():
				_put(_fit_max(raw.get_region(_tight(raw, rects[i])), MASTER_MAX), dir, sheet, i, "master", s, items)


## 切出来的一件再清一遍（2026-11-09）：只留最大的一块、离它有画的地方 2 像素以内的小块、以及够大的块（最大块的两成以上），
## 别的零星小点抹成透明，再裁到有画的范围。用在单件的东西上（图标类、工具、鱼、农用设备、机器、家具、室外装饰）。
func _clean_piece(img: Image, cut := false) -> Image:
	var s := 1  # 原尺寸逐像素判断（缩小一半会把一两个像素的缝抹掉，挨得很近的隔壁喷头就会连成一块）
	var w := img.get_width() / s
	var h := img.get_height() / s
	if w < 2 or h < 2:
		return img
	var solid := PackedByteArray()  # 一格里有一个像素不透明就算有画（一两个像素的小点也要认出来）
	solid.resize(w * h)
	for cy in h:
		for cx in w:
			for dy in s:
				for dx in s:
					if solid[cy * w + cx] == 0 and img.get_pixel(cx * s + dx, cy * s + dy).a > 0.1:
						solid[cy * w + cx] = 1
	var label := PackedInt32Array()
	label.resize(w * h)
	var counts := [0]
	var rects := [Rect2i()]
	for i in w * h:
		if label[i] != 0 or solid[i] == 0:
			continue
		var id := counts.size()
		var lo := Vector2i(i % w, i / w)
		var hi := lo
		var n := 0
		var stack := [i]
		label[i] = id
		while not stack.is_empty():
			var c: int = stack.pop_back()
			n += 1
			var p := Vector2i(c % w, c / w)
			lo = lo.min(p)
			hi = hi.max(p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and label[q.y * w + q.x] == 0 and solid[q.y * w + q.x] == 1:
					label[q.y * w + q.x] = id
					stack.append(q.y * w + q.x)
		counts.append(n)
		rects.append(Rect2i(lo * s, (hi - lo + Vector2i.ONE) * s))
	if counts.size() <= 2:
		return img
	var main := 1
	for id in range(1, counts.size()):
		if counts[id] > counts[main]:
			main = id
	# 从主体有画的地方往外扩 2 像素，碰得到的小块才留（按外框算的话，紧挨外框的隔壁碎块也会被当成贴着；8 像素会留下水壶边上的动感线）
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(99)
	var queue := []
	for i in w * h:
		if label[i] == main:
			dist[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var c: int = queue[head]
		head += 1
		if dist[c] >= 2:
			continue
		var p := Vector2i(c % w, c / w)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and dist[q.y * w + q.x] > dist[c] + 1:
				dist[q.y * w + q.x] = dist[c] + 1
				queue.append(q.y * w + q.x)
	var keep := {main: true}
	for id in range(1, counts.size()):
		if counts[id] >= counts[main] * 0.2:
			keep[id] = true
	for i in w * h:
		if label[i] != 0 and dist[i] <= 2:
			keep[label[i]] = true
	if cut:  # 投影切的：碰到左右切口的小块是隔壁伸过来的（壶嘴、叶尖），不要
		for id in range(1, counts.size()):
			if id != main and counts[id] < counts[main] * 0.2 and (rects[id].position.x <= 0 or rects[id].end.x >= w * s - 1):
				keep.erase(id)
	var out := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			var cx := mini(x / s, w - 1)
			var cy := mini(y / s, h - 1)
			var id := label[cy * w + cx]
			if id != 0 and not keep.has(id):
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	var used := out.get_used_rect()
	return out.get_region(used) if used.size != Vector2i.ZERO else out


## 一排 n 件挨在一起时按竖向投影切：在平分位置左右各三成半件宽的范围里找有画像素最少的那一列下刀，每段取有画的范围。
func _split_row(img: Image, n: int) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var col := PackedInt32Array()
	col.resize(w)
	for x in w:
		var c := 0
		for y in range(0, h, 2):
			if img.get_pixel(x, y).a > 0.5:
				c += 1
		col[x] = c
	var left := 0
	while left < w - 1 and col[left] == 0:
		left += 1
	var right := w - 1
	while right > left and col[right] == 0:
		right -= 1
	var span := float(right - left + 1) / n
	var cuts := [left]
	for k in range(1, n):
		var mid := roundi(left + span * k)
		var r := roundi(span * 0.35)
		var best := mid
		var bv := 1 << 30
		for x in range(maxi(left, mid - r), mini(right, mid + r) + 1):
			if col[x] < bv:
				bv = col[x]
				best = x
		cuts.append(best)
	cuts.append(right + 1)
	var out := []
	for k in n:
		out.append(_tight(img, Rect2i(cuts[k], 0, maxi(1, cuts[k + 1] - cuts[k]), h)))
	return out


## 树、果树这张画了几件、各是什么，从它的提示词里读（常绿树四季 3 件：平时、盖雪、结果；成长 4 件，没有“小树冬天”）。
var _prompt_text := {}
func _tree_uses(sheet: String, kind: String) -> Array:
	if _prompt_text.is_empty():
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art_work/items_20261108/prompts.json"))
		for lane in all:
			if all[lane] is Array:
				for it in all[lane]:
					var t := str(it.get("tag", ""))
					_prompt_text[t.substr(t.rfind("|") + 1)] = str(it.get("prompt", ""))
	var text := str(_prompt_text.get(sheet + ".png", ""))
	if kind.ends_with("seasons"):
		var m := RegEx.create_from_string("(\\d) 件").search(text)
		var n := int(m.get_string(1)) if m != null else (2 if kind == "tree_seasons" else 5)
		return {2: ["normal", "snow"], 3: ["normal", "snow", "fruit"], 4: ["spring", "summer", "autumn", "winter"]}.get(n, ["spring", "summer", "autumn", "winter", "fruit"])
	var names := {"冒芽": "sprout", "小苗": "sapling", "小树": "young", "树桩": "stump"}
	var uses := []
	var m2 := RegEx.create_from_string("从小到大的样子：([^；。]*)").search(text)
	for part in (m2.get_string(1) if m2 != null else "冒芽、小苗、小树、树桩").split("、"):
		var p := str(part)
		uses.append("young_winter" if p.begins_with("小树") and "冬" in p else names.get(p.get_slice("（", 0), "stage"))
	return uses


## 存一件；item_at 给出时这一件对应 items[item_at]（同一件东西的几种状态、阶段），否则按顺序对应。
func _put(img: Image, dir: String, sheet: String, i: int, use: String, s: Dictionary, items: Array, item_at := -1) -> void:
	var rel := "%s/%s_%d_%s.png" % [dir, sheet, i + 1, use]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + dir))
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + rel))
	var j := item_at if item_at >= 0 else i
	index.append({"file": rel, "sheet": sheet + ".png", "kind": str(s.kind), "category": str(s.get("category", "")),
		"item": str(items[j]) if j < items.size() else "", "n": i + 1, "use": use, "size": [img.get_width(), img.get_height()]})


func _scaled(piece: Image, k: float) -> Image:
	var img := piece.duplicate() as Image
	img.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return img


## 最长边不超过 m（小的不放大）。
func _fit_max(piece: Image, m: int) -> Image:
	var k := minf(1.0, float(m) / maxi(piece.get_width(), piece.get_height()))
	return _scaled(piece, k) if k < 1.0 else piece.duplicate() as Image


## 墙纸、地板、路面：去掉四边 6% 取中间最大的正方形，缩到 512（以后要接成无缝贴图再处理）。
func _center_square(piece: Image) -> Image:
	var m := int(minf(piece.get_width(), piece.get_height()) * 0.06)
	var n := mini(piece.get_width(), piece.get_height()) - 2 * m
	var sq := piece.get_region(Rect2i((piece.get_width() - n) / 2, (piece.get_height() - n) / 2, n, n))
	sq.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	return sq


## 件数不固定的图：像素够多的块（至少最大块的 3%）各算一件，碎块照 _pieces2 的规矩并进去；按行（上下分得开的算两行）再按左右排。
func _all_pieces(img: Image) -> Array:
	var boxes := _blob_boxes(img)
	var top: int = boxes[0].count if not boxes.is_empty() else 0
	var big := boxes.filter(func(b): return b.count >= top * 0.03)
	_merge_bits(big, boxes.filter(func(b): return b.count < top * 0.03))
	var keep := big.map(func(g): return g.rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	keep.sort_custom(func(a, b): return a.get_center().y < b.get_center().y)
	var rows := []
	for r in keep:
		if rows.is_empty() or r.get_center().y - rows[-1][0].get_center().y > rows[-1][0].size.y * 0.6:
			rows.append([r])
		else:
			rows[-1].append(r)
	var out := []
	for row in rows:
		row.sort_custom(func(a, b): return a.position.x < b.position.x)
		out.append_array(row)
	return out


## 按块切 n 件、从左到右（2026-11-09）：和季节图的 _pieces 一样先缩小 4 倍找块，取最大的 n 块；
## 碎块只并进外框离它 24 像素以内的那件，远的丢掉（季节图那版按中心距离 200 像素并，会把隔壁那件掉下的碎叶、豆须并进来）。
func _pieces2(img: Image, n: int) -> Array:
	var boxes := _blob_boxes(img)
	# 几件挨在一起没留空隙时，够大的块比要的件数少：改按竖向投影在每两件之间有画最少的那一列下刀
	_last_split = false
	if n > 1 and boxes.filter(func(b): return b.count >= boxes[0].count * 0.015).size() < n:  # 1.5%：冒芽这种很小的一件也要算上
		_last_split = true
		_split_sheets = true
		return _split_row(img, n)
	var big := boxes.slice(0, n)
	_merge_bits(big, boxes.slice(n))
	big.sort_custom(func(a, b): return a.rect.position.x < b.rect.position.x)
	return big.map(func(g): return g.rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))


func _merge_bits(big: Array, bits: Array) -> void:
	for b in bits:
		var best = null
		var bd := INF
		for g in big:
			var d := _rect_gap(g.rect, b.rect)
			if d < bd:
				bd = d
				best = g
		if best != null and bd <= 24.0:
			best.rect = best.rect.merge(b.rect)


func _rect_gap(a: Rect2i, b: Rect2i) -> float:
	var dx := maxi(0, maxi(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy := maxi(0, maxi(b.position.y - a.end.y, a.position.y - b.end.y))
	return sqrt(float(dx * dx + dy * dy))


## 不透明像素连成的块（缩小 4 倍找），按像素多少从大到小：[{count, rect（原图坐标）}]。
## alpha：算“有画”的不透明度门槛（第二步虫子部件用 0.08，半透明的蝉翼、蜻蜓翅膀不会碎成几块）。
func _blob_boxes(img: Image, alpha := 0.5) -> Array:
	var s := 4
	var w := img.get_width() / s
	var h := img.get_height() / s
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			solid[y * w + x] = 1 if img.get_pixel(x * s + s / 2, y * s + s / 2).a > alpha else 0
	var seen := PackedByteArray()
	seen.resize(w * h)
	var boxes := []
	for i in w * h:
		if solid[i] == 0 or seen[i] == 1:
			continue
		var lo := Vector2i(i % w, i / w)
		var hi := lo
		var count := 0
		var stack := [i]
		seen[i] = 1
		while not stack.is_empty():
			var c: int = stack.pop_back()
			count += 1
			var p := Vector2i(c % w, c / w)
			lo = lo.min(p)
			hi = hi.max(p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and solid[q.y * w + q.x] == 1 and seen[q.y * w + q.x] == 0:
					seen[q.y * w + q.x] = 1
					stack.append(q.y * w + q.x)
		boxes.append({"count": count, "rect": Rect2i(lo * s, (hi - lo + Vector2i.ONE) * s)})
	boxes.sort_custom(func(a, b): return a.count > b.count)
	return boxes


## 验收图：这一类的成品按 index 顺序排进格子（每格 136 见方、棋盘底），一行 16 格。
func _qa(kind: String) -> void:
	var entries := []
	var dir := DirAccess.open(ProjectSettings.globalize_path("res://.test_runs/items_index/"))
	for f in dir.get_files():
		if f.ends_with(".json"):
			for e in JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://.test_runs/items_index/" + f))):
				if str(e.kind) == kind or (kind.begins_with("sheets=") and str(e.sheet).trim_suffix(".png") in kind.trim_prefix("sheets=").split(",")):
					entries.append(e)
	entries.sort_custom(func(a, b): return str(a.file) < str(b.file))
	var cell := 136
	var cols := 16
	var rows := ceili(entries.size() / float(cols))
	var out := Image.create(cell * cols, maxi(1, rows) * cell, false, Image.FORMAT_RGBA8)
	for y in out.get_height():
		for x in out.get_width():
			out.set_pixel(x, y, Color(0.86, 0.86, 0.86) if (x / 8 + y / 8) % 2 == 0 else Color(0.97, 0.97, 0.97))
	for i in entries.size():
		var img := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + str(entries[i].file)))
		img.convert(Image.FORMAT_RGBA8)
		var k := minf(1.0, minf(float(cell - 8) / img.get_width(), float(cell - 8) / img.get_height()))
		if k < 1.0:
			img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var at := Vector2i((i % cols) * cell, (i / cols) * cell) + (Vector2i(cell, cell) - img.get_size()) / 2
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/items_qa/"))
	out.save_png(ProjectSettings.globalize_path("res://.test_runs/items_qa/%s.png" % ("pick" if kind.begins_with("sheets=") else kind)))
	print("QA %s：%d 件" % [kind, entries.size()])
