extends SceneTree
## 新农场（2026-11-05）的房子和摆设原图处理：art_work/farm_20261105/raw/ 里 ChatGPT 画的品红底原图 →
## 去底（品红变透明、边上混了品红的像素按含量估透明度）→ 只留最大的一块 → 裁到着色范围 → 按门高缩到正式尺寸
## （门约 2 格 = 128 源像素，§4.2）→ 透明度二值化 → 存进 art_work/farm_20261105/buildings/<名字>.png。
## 用法：Godot_console --headless --path . --script res://tools/art/farm_tilemap/prepare_farm_art.gd -- <原图名> <成品名> <缩放>
## 缩放按原图里门的实际高度算（成品门高 128 源像素）；不带参数时按下面 JOBS 全部重做。

const RAW := "res://art_work/farm_20261105/raw/"
const OUT := "res://art_work/farm_20261105/buildings/"
## 原图名 -> [成品名, 缩放]（缩放 = 128 ÷ 原图里门的高度）
const JOBS := {
	"farmhouse_01": ["farmhouse", 0.45],
	"greenhouse_01": ["greenhouse", 0.45],
	"animal_shed_01": ["animal_shed", 0.44],
	# 出货箱按宽算：约 2.25 格（144 源像素），原图着色宽约 975。
	"shipping_bin_01": ["shipping_bin", 0.148],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if args.size() >= 3:
		_job(args[0], args[1], float(args[2]))
	else:
		for raw in JOBS:
			_job(raw, JOBS[raw][0], JOBS[raw][1])
	quit()


func _job(raw: String, out_name: String, scale: float) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(RAW + raw + ".png"))
	if img == null or img.is_empty():
		push_error("读不了 " + raw)
		return
	img.convert(Image.FORMAT_RGBA8)
	_clear_background(img)
	img = _largest_piece(img)
	img = _scaled(img, scale)
	var path := OUT + out_name + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	print("FARM_ART %s -> %s %dx%d" % [raw, path, img.get_width(), img.get_height()])


## 去品红底（同 tools/art/village_c_tilemap/prepare_season_art.gd 的 _clear_background）。
func _clear_background(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var cleared := PackedByteArray()
	cleared.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a == 0.0 or (c.r > 0.75 and c.b > 0.75 and c.g < 0.35):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				cleared[y * w + x] = 1
	for y in h:
		for x in w:
			if cleared[y * w + x] == 1:
				continue
			var c := img.get_pixel(x, y)
			var s := minf(c.r, c.b) - c.g
			if s < 0.15 or not _near(cleared, w, h, x, y, 2):
				continue
			var a := clampf(1.0 - s, 0.05, 1.0)
			img.set_pixel(x, y, Color((c.r - s) / a, c.g / a, (c.b - s) / a, c.a * a))


func _near(mask: PackedByteArray, w: int, h: int, x: int, y: int, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1:
				return true
	return false


## 不透明像素连成的最大一块（先缩小 4 倍找块），裁到它的着色范围；别的零星色点丢掉。
func _largest_piece(img: Image) -> Image:
	var s := 4
	var w := img.get_width() / s
	var h := img.get_height() / s
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			for dy in s:
				for dx in s:
					if img.get_pixel(x * s + dx, y * s + dy).a > 0.5:
						solid[y * w + x] = 1
	var label := PackedInt32Array()
	label.resize(w * h)
	var best := -1
	var best_n := 0
	var boxes := {}
	var next := 1
	for i in w * h:
		if solid[i] == 0 or label[i] != 0:
			continue
		var stack := [i]
		label[i] = next
		var n := 0
		var box := Rect2i(i % w, i / w, 1, 1)
		while not stack.is_empty():
			var j: int = stack.pop_back()
			n += 1
			box = box.expand(Vector2i(j % w, j / w)).expand(Vector2i(j % w + 1, j / w + 1))
			for d in [-1, 1, -w, w]:
				var k: int = j + d
				if k < 0 or k >= w * h or (d == -1 and j % w == 0) or (d == 1 and j % w == w - 1):
					continue
				if solid[k] == 1 and label[k] == 0:
					label[k] = next
					stack.append(k)
		boxes[next] = box
		if n > best_n:
			best_n = n
			best = next
		next += 1
	if best < 0:
		return img
	var r: Rect2i = boxes[best]
	var full := Rect2i(r.position * s, r.size * s).grow(s).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	# 别的块的像素清掉，再裁到实际着色范围
	var out := img.get_region(full)
	for y in out.get_height():
		for x in out.get_width():
			var lx := (full.position.x + x) / s
			var ly := (full.position.y + y) / s
			if lx < w and ly < h and label[ly * w + lx] != best and label[ly * w + lx] != 0:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return out.get_region(out.get_used_rect())


## 预乘透明后缩放（不让透明处的颜色渗进边上），再把透明度二值化（≥0.5 不透明）。
func _scaled(img: Image, scale: float) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a))
	img.resize(maxi(1, roundi(w * scale)), maxi(1, roundi(h * scale)), Image.INTERPOLATE_LANCZOS)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				img.set_pixel(x, y, Color(clampf(c.r / c.a, 0, 1), clampf(c.g / c.a, 0, 1), clampf(c.b / c.a, 0, 1), 1.0))
	return img.get_region(img.get_used_rect())
