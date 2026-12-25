extends "res://tools/art/village_c_tilemap/prepare_season_art.gd"
## 能互动物品的试验（规则见美术标准 §24）：把 ChatGPT 画的母版处理成地图、背包、图鉴三种用途的图，存进 assets/item_test/。
## 去底、切件沿用季节图的处理（品红底、按不透明块切）。不用窗口也能跑：
## Godot_console --headless --path . --script res://tools/art/item_test/prepare_items.gd -- <命令> <原图>
## 命令：
##   items <原图>：五件一张（上排胡萝卜、香菇、木头，下排种子袋、储物箱）→ 每件一张背包图标 128×128（主体占 112 见方、居中）；
##     香菇、木头、储物箱从同一块母版另缩一张地图版；种子袋的空白标签上印胡萝卜图标，存成胡萝卜种子。
##   fish <原图>：一条鱼的标准外观 → 图鉴 512×512（居中）、背包图标 128×128（斜放，头朝左上）。地图上不画鱼，也不画鱼影。
##   stages <原图>：胡萝卜地里五个阶段（种下、发芽、半熟、可收获、枯萎，从左到右）→ 同一比例缩，可收获那株约一格宽。
##   tree <原图>：能砍的树和它的树桩（左树右桩）→ 同一比例缩，树约 2.3 格宽。
## 地图版一律按底边中点定位（锚点 = 宽的一半、高），运行时按 像素 ÷ 4 画；背包图标、图鉴图按界面像素画。

const ITEM_OUT := "res://assets/item_test/"
const ICON := 128
const ICON_BOX := 112
const CODEX := 512
const CODEX_BOX := 480


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var raw := Image.load_from_file(ProjectSettings.globalize_path(args[1]))
	raw.convert(Image.FORMAT_RGBA8)
	_clear_background(raw)
	match args[0]:
		"items":
			# 季节图的切件按行平分（5 件 2 行时上排只取 2 件），这里按画面上下半分行，每行从左到右
			var parts := _pieces(raw, 5)
			var key := func(r: Rect2i) -> int: return (100000 if r.get_center().y > raw.get_height() / 2 else 0) + r.position.x
			parts.sort_custom(func(a, b): return key.call(a) < key.call(b))
			var names := ["carrot", "mushroom", "wood", "seed_bag", "chest"]
			var icons := {}
			for k in 5:
				var piece := raw.get_region(_tight(raw, parts[k]))
				icons[names[k]] = _box(piece, ICON_BOX, ICON)
				if names[k] != "seed_bag":
					_out(icons[names[k]], names[k] + "_icon")
				match names[k]:
					"mushroom", "wood":
						_out(_width(piece, 44), names[k] + "_map")
					"chest":
						_out(_width(piece, 60), names[k] + "_map")
			_out(_seed_pack(icons["seed_bag"], icons["carrot"]), "carrot_seed_icon")
		"fish":
			var piece := raw.get_region(_tight(raw, _pieces(raw, 1)[0]))
			_out(_box(piece, CODEX_BOX, CODEX), "crucian_codex")
			var small := _width(piece, 150)
			_out(_box(_rotated(small, 35.0), ICON_BOX, ICON), "crucian_icon")
		"stages":
			var parts := _pieces(raw, 5)
			var k := 60.0 / float(_tight(raw, parts[3]).size.x)
			for i in 5:
				var piece := raw.get_region(_tight(raw, parts[i]))
				_out(_width(piece, maxi(4, roundi(piece.get_width() * k))), "carrot_stage_%d" % i)
		"tree":
			var parts := _pieces(raw, 2)
			var tree := raw.get_region(_tight(raw, parts[0]))
			var k := 148.0 / float(tree.get_width())
			_out(_width(tree, 148), "tree_cedar_map")
			var stump := raw.get_region(_tight(raw, parts[1]))
			_out(_width(stump, roundi(stump.get_width() * k)), "stump_cedar_map")
	quit()


func _out(img: Image, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ITEM_OUT))
	img.save_png(ProjectSettings.globalize_path(ITEM_OUT + name + ".png"))
	print("ITEM %s %dx%d" % [name, img.get_width(), img.get_height()])


## 缩到能放进 box 见方（保持比例），放在 canvas 见方的正中。
func _box(piece: Image, box: int, canvas: int) -> Image:
	var k := minf(float(box) / piece.get_width(), float(box) / piece.get_height())
	var img := piece.duplicate() as Image
	img.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create(canvas, canvas, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(canvas, canvas) - img.get_size()) / 2)
	return out


## 地图版：缩到给定宽度（保持比例），画布就是有画的范围。
func _width(piece: Image, w: int) -> Image:
	var img := piece.duplicate() as Image
	img.resize(w, maxi(1, roundi(piece.get_height() * float(w) / piece.get_width())), Image.INTERPOLATE_LANCZOS)
	return img


## 转一个角度（顺时针、度），双线性取样，按预乘透明混合（边上不发黑）；画布放大到装得下。
func _rotated(img: Image, deg: float) -> Image:
	var a := deg_to_rad(deg)
	var w := img.get_width()
	var h := img.get_height()
	var cw := ceili(absf(w * cos(a)) + absf(h * sin(a))) + 2
	var ch := ceili(absf(w * sin(a)) + absf(h * cos(a))) + 2
	var out := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	var c0 := Vector2(w, h) / 2.0
	var c1 := Vector2(cw, ch) / 2.0
	for y in ch:
		for x in cw:
			var p := (Vector2(x + 0.5, y + 0.5) - c1).rotated(-a) + c0 - Vector2(0.5, 0.5)
			var x0 := floori(p.x)
			var y0 := floori(p.y)
			var fx := p.x - x0
			var fy := p.y - y0
			var acc := Vector4.ZERO
			for d in [[0, 0, (1 - fx) * (1 - fy)], [1, 0, fx * (1 - fy)], [0, 1, (1 - fx) * fy], [1, 1, fx * fy]]:
				var sx: int = x0 + d[0]
				var sy: int = y0 + d[1]
				if sx < 0 or sy < 0 or sx >= w or sy >= h:
					continue
				var c := img.get_pixel(sx, sy)
				acc += Vector4(c.r * c.a, c.g * c.a, c.b * c.a, c.a) * float(d[2])
			if acc.w > 0.003:
				out.set_pixel(x, y, Color(acc.x / acc.w, acc.y / acc.w, acc.z / acc.w, acc.w))
	return out.get_region(out.get_used_rect())


## 种子袋：在袋子正面那块浅色空白标签上印作物图标（标签 = 袋子里最亮的一片，取它的范围，图标缩到范围的八成放正中）。
func _seed_pack(bag: Image, crop: Image) -> Image:
	var out := bag.duplicate() as Image
	var lo := Vector2i(ICON, ICON)
	var hi := Vector2i(-1, -1)
	for y in ICON:
		for x in ICON:
			var c := bag.get_pixel(x, y)
			if c.a > 0.9 and c.b > 0.72 and c.r > 0.95 and y > ICON / 3:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	var label := Rect2i(lo, hi - lo + Vector2i.ONE)
	var size := roundi(minf(label.size.x, label.size.y) * 0.95)
	var mark := crop.get_region(crop.get_used_rect())
	var k := minf(float(size) / mark.get_width(), float(size) / mark.get_height())
	mark.resize(maxi(1, roundi(mark.get_width() * k)), maxi(1, roundi(mark.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	out.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), label.get_center() - mark.get_size() / 2)
	print("ITEM label %s" % label)
	return out

