extends SceneTree
## 主角干活动作（2026-11-10 主管派工）：把工具的金属部分从身体层拆成单独一层 work_<工具>_metal.png，
## 游戏里按工具等级乘颜色（ui/clear_farm/prop.gd 的 TIER_TINTS），木柄和人不变。只拆锄头、镐子、斧头、水壶、镰刀（有各级图标）；
## 钓竿、捕虫网各级是不同材料的竿和网，不按等级换色，不拆。
## 认法：不透明、颜色发灰（饱和度 < MAX_SAT）、不太黑不太白的像素连成一片，片够大、又不是整片在脸里（眼白、高光）才算金属。
## 再从三级以后的工具图标量出各级金属颜色（同一位置的普通图标和各级图标逐点比），打印出来给 TIER_TINTS 参考。
## 用法：godot --headless --path . --script res://tools/art/characters/split_tool_metal.gd
const HEROES := ["res://assets/characters/protagonist/", "res://assets/characters/protagonist_female/"]
const TOOLS := ["hoe", "pickaxe", "axe", "watering_can", "scythe"]
const CELL := 224
const MAX_SAT := 0.22
const MIN_V := 0.1
const MAX_V := 0.93
const MIN_PIECE := 12
const HEAD := Vector2i(30, 52)  # 头顶锚点往左右各 30、往下 52 像素当脸，整片在里面的不算


func _initialize() -> void:
	for dir: String in HEROES:
		var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "anchors.json"))
		# 只拆指定的工具（2026-11-14：重画了镰刀，用法 … split_tool_metal.gd -- scythe）。已经拆过的再拆一遍，身体层里没有金属了，会得到空的金属层。
		var only := OS.get_cmdline_user_args()
		for tool_id: String in TOOLS:
			if not only.is_empty() and not tool_id in only: continue
			var path := dir + "work_%s_body.png" % tool_id
			var body := Image.load_from_file(ProjectSettings.globalize_path(path))
			body.convert(Image.FORMAT_RGBA8)
			var heads: Array = anchors.get("work_" + tool_id, [])
			var metal := _split(body, heads)
			body.save_png(ProjectSettings.globalize_path(path))
			metal.save_png(ProjectSettings.globalize_path(dir + "work_%s_metal.png" % tool_id))
			print("%s%s：金属 %d 像素" % [dir.get_file() if dir.get_file() != "" else dir.trim_suffix("/").get_file(), tool_id, _count(metal)])
	_tier_colors()
	quit()


func _grayish(c: Color) -> bool:
	return c.a > 0.05 and c.s < MAX_SAT and c.v >= MIN_V and c.v <= MAX_V


func _split(body: Image, heads: Array) -> Image:
	var w := body.get_width()
	var h := body.get_height()
	var metal := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var seen := {}
	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			if seen.has(p) or not _grayish(body.get_pixelv(p)): continue
			# 连成一片（八邻接）
			var piece: Array[Vector2i] = [p]
			seen[p] = true
			var i := 0
			while i < piece.size():
				var q := piece[i]
				i += 1
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var n := q + Vector2i(dx, dy)
						if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n): continue
						if _grayish(body.get_pixelv(n)):
							seen[n] = true
							piece.append(n)
			if piece.size() < MIN_PIECE or _in_face(piece, heads): continue
			for q in piece:
				metal.set_pixelv(q, body.get_pixelv(q))
				body.set_pixelv(q, Color(0, 0, 0, 0))
	return metal


func _in_face(piece: Array[Vector2i], heads: Array) -> bool:
	var cell := piece[0] / CELL
	var k := cell.y * (heads.size() / 4) + cell.x  # 每行帧数 = 锚点数 ÷ 4 行（2026-11-12 起 8 帧）
	if k >= heads.size(): return false
	var top := cell * CELL + Vector2i(int(heads[k][0]), int(heads[k][1]))
	var face := Rect2i(top - Vector2i(HEAD.x, 0), Vector2i(HEAD.x * 2, HEAD.y))
	for q in piece:
		if not face.has_point(q): return false
	return true


func _count(img: Image) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.05: n += 1
	return n


## 各级颜色：普通图标里发灰的点，在各级图标同一位置的平均颜色 ÷ 普通图标的平均颜色。
func _tier_colors() -> void:
	var names := ["普通", "铜", "铁", "银", "金", "钨", "钛"]
	var sums := []
	for lv in 7: sums.append(Vector3.ZERO)
	var counts := []
	for lv in 7: counts.append(0)
	for t in ["01", "02", "03", "04"]:
		var base := Image.load_from_file(ProjectSettings.globalize_path("res://assets/items/tool/tool_%s_1_icon.png" % t))
		for lv in range(1, 7):
			var other := Image.load_from_file(ProjectSettings.globalize_path("res://assets/items/tool/tool_%s_%d_icon.png" % [t, lv + 1]))
			if other == null or other.get_size() != base.get_size(): continue
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			for y in base.get_height():
				for x in base.get_width():
					var c := base.get_pixel(x, y)
					var d := other.get_pixel(x, y)
					if c.a > 0.9 and d.a > 0.9 and _grayish(c) and c.v > 0.3:
						a += Vector3(c.r, c.g, c.b)
						b += Vector3(d.r, d.g, d.b)
			if a.x > 0:
				sums[lv] += Vector3(b.x / a.x, b.y / a.y, b.z / a.z)
				counts[lv] += 1
	for lv in range(1, 7):
		if counts[lv] > 0:
			var m: Vector3 = sums[lv] / float(counts[lv])
			print("%s：Color(%.2f, %.2f, %.2f)（%d 件平均）" % [names[lv], m.x, m.y, m.z, counts[lv]])
