extends SceneTree
## 村民人物美术切图（2026-11-08）：art_work/characters_20261108/raw/<编号>_<种类>.png → assets/characters/<编号>/。
## 立绘表情（2×3）存 portrait_<表情>.png，四季节日服装（1×6）存 outfit_<套>.png，走路、跑步（4×4）按同一比例缩、
## 脚底对齐排进统一格子，存 walk.png / run.png（每格 CELL，4 行依次朝下、朝上、朝左、朝右）。
## Godot_console --headless --path . --script res://tools/art/characters/slice_characters.gd [-- <编号> …]（不写就切全部）
## 只切专属道具动作：-- --props <原图目录> <编号> …（2026-11-11 起村民是新形象，别再不带开关切村民，会盖回旧图）
## 验收拼图：-- --qa <walk|run|portrait|outfit> <编号> … → .test_runs/char_qa.png（棋盘底）。
## 切法：先按横向投影在行与行之间最空处下刀，每行再按纵向投影切列，人物袖子碰袖子也能分开；每格取格内不透明外框。

const RAW := "res://art_work/characters_20261108/raw/"
const OUT := "res://assets/characters/"
const EXPR := ["normal", "smile", "happy", "angry", "shy", "surprised"]
const OUTFIT := ["spring", "summer", "autumn", "winter", "yukata", "newyear"]
const PORTRAIT_H := 256
const OUTFIT_H := 384
const CELL := Vector2i(96, 128)  ## 地图精灵每格（源像素，世界里缩 0.25：24×32）
const BODY_H := 116  ## 角色在格子里的高度（源像素，≈ 29 世界单位，和主角一样）
## 剧情动作表 poses.png（4×4，每格 128×160，世界里 32×40，脚底贴格子底往上 2 像素），按第 9 格“背着手站”定比例，顺序：
## 蹲下、坐、侧躺睡着、鞠躬 / 挥手、举起给人看、合抱、手扶肩（扛东西）/ 背着手站、写字、跳起欢呼、往前推 / 背竹篮、朝右伸手（牵手）、
## 朝右举手（击掌）、可婚者朝右前倾闭眼（亲吻前）或其他人托腮想事情。道具不画进去，剧情里另叠。
const POSE_CELL := Vector2i(128, 160)
## 专属剧情动作（docs/art/人物特殊动作清单.md 第二节）：<编号>_props.png 一排几个动作 → props.png（每格 PROP_CELL，
## 左到右和下面的名字同序）。按最矮那格当站姿身高缩放（道具伸出去的格子更高）；坐、躺为主的人用 PROP_SCALE 再乘一个系数。
const PROP_CELL := Vector2i(192, 192)
const PROPS := {
	"fujino_sohei": ["拿相机拍照", "高举手写木牌", "往告示板贴通知"],
	"matsubara_haruto": ["站在长椅上举木牌", "托着试吃盘往前递"],
	"nanjo_ritsu": ["举着提灯弯腰找虫"],
	"hanai_yui": ["拿勺子在空中比划"],
	"katagiri_gaku": ["扛镰刀"],
	"kurokawa_genzo": ["扛炉子踩雪上山"],
	"takahashi_osamu": ["扛竹竿"],
	"sakaki_reiji": ["举纸偶表演"],
	"tadokoro_hiyori": ["举冰棍", "举着筷子不动"],
	"tadokoro_sumie": ["举着鸡蛋凑近收音机"],
	"tachibana_yuma": ["攥一叠自画卡牌", "举包裹", "摆姿势"],
	"hayase_itsuki": ["吹哨子"],
	"kuze_kozumi": ["缝补门帘", "蹲下翻本子记东西"],
	"kuze_moriichi": ["扛木箱", "捧两块裂开的值日板"],
	"hamano_minato": ["划小船", "躺在木箱上草帽盖脸"],
	"morita_maho": ["扛小树苗", "坐晃凳"],
}
const PROP_SCALE := {"kuze_kozumi": 0.72, "nanjo_ritsu": 0.85, "hamano_minato": 0.7}
## 主角（protagonist、protagonist_female）的走路、跑步图衣服用标记色画（上衣绿、裤子蓝、鞋子红），切完再拆成 body/top/bottom/shoes 四层：
## 身体层原色，衣服层存灰度明暗（最亮处为白），游戏里乘上衣服颜色；每帧头顶位置存 anchors.json，以后叠帽子、饰品用。
const GARMENTS := ["top", "bottom", "shoes"]


func _initialize() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	if not args.is_empty() and args[0] == "--qa":
		_qa(str(args[1]), args.slice(2))
		quit()
		return
	# 只切专属道具动作（2026-11-11 村民换新形象后重画）：-- --props <原图目录> <编号> …，只写 props.png，表情、走路、动作表都不碰
	# （不加这个开关切一个人会从 RAW 旧原图把整套重切一遍，盖掉新形象）。
	if not args.is_empty() and args[0] == "--props":
		for id in args.slice(2):
			print("CHAR %s：%s" % [id, _props(str(id), str(args[1]))])
		quit()
		return
	if args.is_empty():
		for f in DirAccess.get_files_at(RAW):
			if f.ends_with("_run.png"):
				args.append(f.trim_suffix("_run.png"))
	for id in args:
		_one(str(id))
	quit()


func _one(id: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + id))
	var made := []
	var expr = _load(id, "expr")
	if expr != null:
		var cells := _cells(expr, 2, 3)
		for i in mini(cells.size(), 6):
			_save_scaled(expr.get_region(cells[i]), PORTRAIT_H, OUT + "%s/portrait_%s.png" % [id, EXPR[i]])
		made.append("表情%d" % cells.size())
	var outfit = _load(id, "outfit")
	if outfit != null:
		var cells := _cells(outfit, 1, 6)
		for i in mini(cells.size(), 6):
			_save_scaled(outfit.get_region(cells[i]), OUTFIT_H, OUT + "%s/outfit_%s.png" % [id, OUTFIT[i]])
		made.append("服装%d" % cells.size())
	else:
		# 久世小澄：样稿的服装表只有 5 套（outfit5），年末祈福另画了一张（newyear）
		var five = _load(id, "outfit5")
		if five != null:
			var cells := _cells(five, 1, 5)
			for i in mini(cells.size(), 5):
				_save_scaled(five.get_region(cells[i]), OUTFIT_H, OUT + "%s/outfit_%s.png" % [id, OUTFIT[i]])
			made.append("服装%d" % cells.size())
		var ny = _load(id, "newyear")
		if ny != null:
			var cells := _cells(ny, 1, 1)
			if cells.size() == 1:
				_save_scaled(ny.get_region(cells[0]), OUTFIT_H, OUT + "%s/outfit_newyear.png" % id)
				made.append("年末祈福")
	# 春装是 walk、run；夏秋冬（2026-11-08 补画，art_work/characters_20261108/compose_seasons.py）是 walk_<季>、run_<季>。
	for kind in ["walk", "run", "walk_summer", "run_summer", "walk_autumn", "run_autumn", "walk_winter", "run_winter"]:
		var sheet = _load(id, kind)
		if sheet == null:
			continue
		var cells := _cells(sheet, 4, 4)
		if cells.size() != 16:
			made.append("%s 只切出 %d 格" % [kind, cells.size()])
			continue
		var heights := []
		for c in cells:
			heights.append(c.size.y)
		heights.sort()
		var k: float = float(BODY_H) / float(heights[8])  # 按中位身高统一缩放，跑跳帧不会被拉回原高
		var out := Image.create(CELL.x * 4, CELL.y * 4, false, Image.FORMAT_RGBA8)
		for i in 16:
			_paste(out, sheet.get_region(cells[i]), k, i, CELL)
		if id.begins_with("protagonist"):  # 男主角 protagonist、女主角 protagonist_female（2026-11-09）都按标记色拆层
			_layers(out, kind, id)
		else:
			out.save_png(ProjectSettings.globalize_path(OUT + "%s/%s.png" % [id, kind]))
		made.append(kind)
	var poses = _load(id, "poses")
	if poses != null:
		var cells := _cells(poses, 4, 4)
		if cells.size() != 16:
			made.append("动作只切出 %d 格" % cells.size())
		else:
			var k: float = float(BODY_H) / float(cells[8].size.y)
			var out := Image.create(POSE_CELL.x * 4, POSE_CELL.y * 4, false, Image.FORMAT_RGBA8)
			for i in 16:
				_paste(out, poses.get_region(cells[i]), k, i, POSE_CELL)
			out.save_png(ProjectSettings.globalize_path(OUT + "%s/poses.png" % id))
			made.append("动作16")
	var prop_note := _props(id)
	if prop_note != "":
		made.append(prop_note)
	print("CHAR %s：%s" % [id, "、".join(made)])


## 专属道具动作：<原图目录>/<编号>_props.png 一排几个动作 → props.png；返回给日志的一句话（没有原图返回空字符串）。
func _props(id: String, raw: String = RAW) -> String:
	var props = _load(id, "props", raw)
	if props == null or not PROPS.has(id):
		return ""
	var n: int = PROPS[id].size()
	var cells := _cells(props, 1, n)
	if cells.size() != n:
		return "专属动作只切出 %d 格（应 %d 格），没写" % [cells.size(), n]
	var lowest := 1 << 20
	for c in cells:
		lowest = mini(lowest, c.size.y)
	var k: float = float(BODY_H) / float(lowest) * float(PROP_SCALE.get(id, 1.0))
	var out := Image.create(PROP_CELL.x * n, PROP_CELL.y, false, Image.FORMAT_RGBA8)
	for i in n:
		_paste(out, props.get_region(cells[i]), k, i, PROP_CELL)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + id))
	out.save_png(ProjectSettings.globalize_path(OUT + "%s/props.png" % id))
	return "专属动作%d" % n


## 缩 k 倍贴进第 i 格（4 列），水平居中、脚底贴格子底往上 2 像素；超出格子的部分裁掉。
func _paste(out: Image, piece: Image, k: float, i: int, cell: Vector2i) -> void:
	_shadow(piece)
	piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var w := mini(piece.get_width(), cell.x)
	var h := mini(piece.get_height(), cell.y - 2)
	var at := Vector2i((i % 4) * cell.x + (cell.x - w) / 2, (i / 4) * cell.y + cell.y - h - 2)
	out.blend_rect(piece, Rect2i((piece.get_width() - w) / 2, piece.get_height() - h, w, h), at)


## 跳起来的格子底下 AI 常画一块椭圆影子，去品红底后发紫：最下面一段和人物隔开至少 2 行、又扁又发紫的，改成半透明黑影。
func _shadow(piece: Image) -> void:
	var w := piece.get_width()
	var h := piece.get_height()
	var rows := PackedInt32Array()
	rows.resize(h)
	for y in h:
		for x in w:
			if piece.get_pixel(x, y).a > 0.1:
				rows[y] += 1
	var bottom := h - 1
	while bottom > 0 and rows[bottom] == 0:
		bottom -= 1
	var top := bottom
	while top > 0 and rows[top - 1] > 0:
		top -= 1
	if top < 3 or bottom - top + 1 > h * 0.15 or rows[top - 2] != 0:
		return
	var hue := 0.0
	var n := 0
	for y in range(top, bottom + 1):
		for x in w:
			var c := piece.get_pixel(x, y)
			if c.a > 0.1 and c.s > 0.15:
				hue += c.h
				n += 1
	if n == 0 or hue / n < 0.72 or hue / n > 0.97:
		return
	for y in range(top, bottom + 1):
		for x in w:
			var c := piece.get_pixel(x, y)
			if c.a > 0.02:
				piece.set_pixel(x, y, Color(0.12, 0.1, 0.1, c.a * 0.35))


## 物品出图第二步（tools/art/items_20261108/process_step2.gd）借这个脚本拆层：格子大小和存放目录可以改（out_dir 为空时存 OUT/<编号>/）。
var cell_size := CELL
var out_dir := ""


## 主角：按标记色把切好的图拆成四层，存 <kind>_<层>.png，头顶位置并进 anchors.json。
func _layers(sheet: Image, kind: String, id: String) -> void:
	var size := sheet.get_size()
	var both := _classes(sheet)
	var cls: PackedByteArray = both[0]
	var fixed: PackedByteArray = both[1]
	var layers := {}
	for name in ["body"] + GARMENTS:
		layers[name] = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var bright := [1.0, 1.0, 1.0, 1.0, 1.0]
	for n in [2, 3, 4]:  # 每件衣服最亮的 5% 算白
		var vs := []
		for i in fixed.size():
			if fixed[i] == n and cls[i] == n:
				vs.append(sheet.get_pixel(i % size.x, i / size.x).v)
		vs.sort()
		if not vs.is_empty():
			bright[n] = maxf(0.05, vs[int(vs.size() * 0.95)])
	for i in fixed.size():
		var n := fixed[i]
		if n == 0:
			continue
		var p := Vector2i(i % size.x, i / size.x)
		var c := sheet.get_pixelv(p)
		if n == 1:
			layers.body.set_pixelv(p, c)
		else:
			var l := clampf(c.v / bright[n], 0.0, 1.0)
			layers[GARMENTS[n - 2]].set_pixelv(p, Color(l, l, l, c.a))
	var dir := out_dir if out_dir != "" else OUT + id + "/"
	for name in layers:
		layers[name].save_png(ProjectSettings.globalize_path(dir + "%s_%s.png" % [kind, name]))
	# 每帧头顶：身体层最上面一行的位置，横向取最上面 12 行的平均
	var anchors := []
	for f in 16:
		var origin := Vector2i((f % 4) * cell_size.x, (f / 4) * cell_size.y)
		var top := -1
		var xs := 0.0
		var nxs := 0
		for y in cell_size.y:
			for x in cell_size.x:
				if layers.body.get_pixel(origin.x + x, origin.y + y).a > 0.5:
					if top < 0:
						top = y
					if y < top + 12:
						xs += x
						nxs += 1
		anchors.append([roundi(xs / maxi(1, nxs)), top])
	var path := ProjectSettings.globalize_path(dir + "anchors.json")
	var doc := {}
	if FileAccess.file_exists(path):
		doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	doc[kind] = anchors
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(doc, " "))


## 按标记色给每个像素分类：返回 [原始分类, 描边归层后的分类]（0 透明 1 身体 2 上衣 3 裤子 4 鞋子 9 待定）。
## strict：只认很纯的标记色（衣服图里真衣服可能是蓝的、绿的，像牛仔外套、蓝格子衬衫，不能当成标记色）。
func _classes(sheet: Image, strict := false) -> Array:
	var sat := 0.75 if strict else 0.45
	var sat_red := 0.8 if strict else 0.55
	var size := sheet.get_size()
	var cls := PackedByteArray()  # 0 透明 1 身体 2 上衣 3 裤子 4 鞋子 9 待定（描边、半透明边）
	cls.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var c := sheet.get_pixel(x, y)
			var i := y * size.x + x
			if c.a < 0.05:
				continue
			if c.a < 0.5 or c.v < 0.3:
				cls[i] = 9
			elif c.s > sat and c.h > 0.22 and c.h < 0.47:
				cls[i] = 2
			elif c.s > sat and c.h > 0.55 and c.h < 0.72:
				cls[i] = 3
			elif c.s > sat_red and c.v > 0.3 and (c.h < 0.04 or c.h > 0.94) and y % cell_size.y > cell_size.y * 0.6:
				cls[i] = 4
			else:
				cls[i] = 1
	# 描边和半透明边归给周围最多的那一层（衣服的描边跟着衣服走）
	var fixed := cls.duplicate()
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			if cls[i] != 9:
				continue
			var count := [0, 0, 0, 0, 0]
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and ny >= 0 and nx < size.x and ny < size.y:
						var n := cls[ny * size.x + nx]
						if n >= 1 and n <= 4:
							count[n] += 1
			var best := 1
			for n in [2, 3, 4]:
				if count[n] > count[best]:
					best = n
			fixed[i] = best
	return [cls, fixed]


func _load(id: String, kind: String, raw: String = RAW):
	var path := ProjectSettings.globalize_path(raw.path_join("%s_%s.png" % [id, kind]))
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	_key(img)
	return img


func _save_scaled(piece: Image, height: int, path: String) -> void:
	if piece.get_height() > height:
		piece.resize(maxi(1, roundi(piece.get_width() * float(height) / piece.get_height())), height, Image.INTERPOLATE_LANCZOS)
	piece.save_png(ProjectSettings.globalize_path(path))


## 去品红底（算法同 prepare_ui_art.gd，直接改字节快得多）。
func _key(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		var r := d[i] / 255.0
		var g := d[i + 1] / 255.0
		var b := d[i + 2] / 255.0
		var dist := sqrt((r - 1.0) * (r - 1.0) + g * g + (b - 1.0) * (b - 1.0))
		if dist < 0.18:
			d[i] = 0
			d[i + 1] = 0
			d[i + 2] = 0
			d[i + 3] = 0
		elif dist < 0.58:
			var a := (dist - 0.18) / 0.4
			d[i] = clampi(roundi((r - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 1] = clampi(roundi(g / a * 255.0), 0, 255)
			d[i + 2] = clampi(roundi((b - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 3] = roundi(a * 255.0)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)


## 每格的外框（按行从上到下、每行从左到右）；空格子不返回。
func _cells(img: Image, rows: int, cols: int) -> Array[Rect2i]:
	var w := img.get_width()
	var d := img.get_data()
	var m := PackedByteArray()
	m.resize(w * img.get_height())
	for i in m.size():
		if d[i * 4 + 3] > 127:
			m[i] = 1
	var out: Array[Rect2i] = []
	var full := Rect2i(Vector2i.ZERO, img.get_size())
	var ycuts := _cuts(_profile(m, w, full, true), rows, 0)
	for r in rows:
		var band := Rect2i(0, ycuts[r], w, ycuts[r + 1] - ycuts[r])
		var xcuts := _cuts(_profile(m, w, band, false), cols, 0)
		for c in cols:
			var cell := Rect2i(xcuts[c], band.position.y, xcuts[c + 1] - xcuts[c], band.size.y)
			var py := _profile(m, w, cell, true)
			var px := _profile(m, w, cell, false)
			var y0 := _first(py, 1)
			var x0 := _first(px, 1)
			if y0 < 0 or x0 < 0:
				continue
			var box := Rect2i(cell.position.x + x0, cell.position.y + y0, _first(px, -1) - x0 + 1, _first(py, -1) - y0 + 1)
			out.append(box.grow(2).intersection(cell))
	return out


## 不透明像素计数：by_row 时每个 y 一项，否则每个 x 一项；只数 rect 范围内。
func _profile(m: PackedByteArray, w: int, rect: Rect2i, by_row: bool) -> PackedInt32Array:
	var p := PackedInt32Array()
	p.resize(rect.size.y if by_row else rect.size.x)
	for y in range(rect.position.y, rect.end.y):
		var row := y * w
		for x in range(rect.position.x, rect.end.x):
			if m[row + x] == 1:
				p[(y - rect.position.y) if by_row else (x - rect.position.x)] += 1
	return p


## 第一个（dir=-1 时最后一个）超过 2 个像素的位置，零星噪点不算；全空返回 -1。
func _first(p: PackedInt32Array, dir: int) -> int:
	var i := 0 if dir > 0 else p.size() - 1
	while i >= 0 and i < p.size():
		if p[i] > 2:
			return i
		i += dir
	return -1


## 把投影切成 n 段：在有内容范围的等分点附近（±0.4 段宽）找最空处下刀，返回 n+1 个刀口（含两端）。
func _cuts(p: PackedInt32Array, n: int, offset: int) -> PackedInt32Array:
	var lo := maxi(0, _first(p, 1))
	var hi := maxi(lo, _first(p, -1))
	var cuts := PackedInt32Array([offset])
	var seg := float(hi - lo + 1) / n
	for i in range(1, n):
		var want := lo + seg * i
		var best := int(want)
		for x in range(maxi(lo, int(want - seg * 0.4)), mini(hi, int(want + seg * 0.4)) + 1):
			if p[x] < p[best] or (p[x] == p[best] and absf(x - want) < absf(best - want)):
				best = x
		cuts.append(offset + best)
	cuts.append(offset + p.size())
	return cuts


## 验收拼图：走路、跑步图并排，立绘、服装一人一行；最长边不超过 1800。
func _qa(kind: String, ids: Array) -> void:
	var names: Array = [kind]
	if kind == "portrait":
		names = EXPR.map(func(e): return "portrait_" + e)
	elif kind == "outfit":
		names = OUTFIT.map(func(e): return "outfit_" + e)
	elif kind == "seasons":  # 四季走路图一人一行：春、夏、秋、冬
		names = ["walk", "walk_summer", "walk_autumn", "walk_winter"]
	var side := kind in ["walk", "run", "poses"]
	var rows: Array[Image] = []
	for id in ids:
		var ims: Array[Image] = []
		var w := 0
		var h := 0
		for n in names:
			var p := ProjectSettings.globalize_path(OUT + "%s/%s.png" % [id, n])
			if FileAccess.file_exists(p):
				var im := Image.load_from_file(p)
				im.convert(Image.FORMAT_RGBA8)
				ims.append(im)
				w += im.get_width() + 4
				h = maxi(h, im.get_height())
		if ims.is_empty():
			continue
		var row := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var x := 0
		for im in ims:
			row.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, h - im.get_height()))
			x += im.get_width() + 4
		rows.append(row)
	var W := 0
	var H := 0
	for r in rows:
		W = W + r.get_width() + 8 if side else maxi(W, r.get_width())
		H = maxi(H, r.get_height()) if side else H + r.get_height() + 8
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for by in ceili(H / 16.0):
		for bx in ceili(W / 16.0):
			out.fill_rect(Rect2i(bx * 16, by * 16, 16, 16), Color(0.8, 0.8, 0.8) if (bx + by) % 2 else Color(0.94, 0.94, 0.94))
	var pos := 0
	for r in rows:
		out.blend_rect(r, Rect2i(Vector2i.ZERO, r.get_size()), Vector2i(pos, 0) if side else Vector2i(0, pos))
		pos += (r.get_width() if side else r.get_height()) + 8
	var s := minf(1.0, minf(1800.0 / W, 1800.0 / H))
	if s < 1.0:
		out.resize(roundi(W * s), roundi(H * s), Image.INTERPOLATE_LANCZOS)
	out.save_png(ProjectSettings.globalize_path("res://.test_runs/char_qa.png"))
	print("QA ", out.get_size())
