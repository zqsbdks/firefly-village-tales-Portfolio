extends SceneTree
## 男女主角“双手举起走路”图（2026-11-10 画好）：4×4 格、四个方向（下、上、左、右），标记色和走路图一样。
## 照走路图切：去品红底、切 16 格，按站立帧头发顶到鞋底的高度对齐走路图的身高 116 定比例（举着的手不算身高），
## 贴进 96×128 的格子、按标记色拆四层存 assets/characters/<主角>/carry_<层>.png，每帧最高点（手或头顶）并进 anchors.json 的 "carry"。
## 原图不进 git（art_work/items_20261110/raw/ii_hold_m.png、ii_hold_f.png），路径用参数给。
## 用法：godot --headless --path . --script res://tools/art/characters/slice_hero_carry.gd -- <男主角原图> <女主角原图>
const SLICER := "res://tools/art/characters/slice_characters.gd"
const CELL := Vector2i(96, 128)
const BODY_H := 116  # 和 slice_characters.gd 一样：主角在格子里的身高
const HEROES := ["protagonist", "protagonist_female"]
var ch


func _initialize() -> void:
	ch = load(SLICER).new()
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("要给两张原图的路径：男主角、女主角")
		quit(1)
		return
	for i in 2:
		_one(HEROES[i], str(args[i]))
	quit()


func _one(id: String, path: String) -> void:
	var raw := Image.load_from_file(path)
	if raw == null:
		print("读不到 " + path)
		return
	raw.convert(Image.FORMAT_RGBA8)
	ch._key(raw)
	var cells: Array = ch._cells(raw, 4, 4)
	if cells.size() != 16:
		print("%s 只切出 %d 格" % [id, cells.size()])
		return
	var dir := "res://assets/characters/%s/" % id
	# 比例：站立帧从头发顶到鞋底的高度对齐走路图的身高（slice_characters.gd 的 BODY_H）。举着的手不算进身高；
	# 这两张图腿画得比走路图短一点，按腿高对齐会把头放大、顶上被裁，所以按身高。
	var hs := []
	for row in 4:
		for f in [0, 2]:
			var h := _body_raw(raw, cells[row * 4 + f])
			if h > 16: hs.append(h)
	if hs.is_empty():
		print("%s 量不出身高" % id)
		return
	hs.sort()
	var k := float(BODY_H) / float(hs[hs.size() / 2])
	var out := Image.create(CELL.x * 4, CELL.y * 4, false, Image.FORMAT_RGBA8)
	var tall := 0
	var tallest := 0
	for i in 16:
		var h := roundi(cells[i].size.y * k)
		tallest = maxi(tallest, h)
		if h > CELL.y - 2: tall += 1
		ch._paste(out, raw.get_region(cells[i]), k, i, CELL)
	ch.cell_size = CELL
	ch.out_dir = dir
	ch._layers(out, "carry", id)
	print("%s：比例 %.3f，最高的一帧 %d 像素（格子 %d）%s" % [id, k, tallest, CELL.y, "，有 %d 帧顶上被裁" % tall if tall > 0 else ""])


## 原图这一格里从头发顶（最上面一行有够多棕色头发像素的）到鞋底的高度。
func _body_raw(img: Image, r: Rect2i) -> int:
	var top := -1
	var bottom := -1
	for y in range(r.position.y, r.end.y):
		var hair := 0
		var solid := 0
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a < 0.5: continue
			solid += 1
			if c.h > 0.02 and c.h < 0.13 and c.s > 0.25 and c.v > 0.2 and c.v < 0.62: hair += 1
		if top < 0 and hair >= 8: top = y
		if solid >= 3: bottom = y
	return bottom - top + 1 if top >= 0 else 0