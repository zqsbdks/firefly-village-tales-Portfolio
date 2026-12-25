extends "res://tools/art/village_c_tilemap/prepare_season_art.gd"
## 能砍的野树的地图图（2026-11-09，开发定，用户 2026-11-09 授权）：物品批次画好的树（assets/items/tree_seasons/，长成 148 宽）
## 按树干根部对齐，做成四季同名、同尺寸、树干同位置的图（美术标准 §15），存 assets/map_world/<季节>/wildtree_<树种>.png，
## 换季时地图把 /spring/ 换成季节名。常绿的松树春夏秋用平时那张、冬天用盖雪那张。
## 杉树那组第一步切坏了（一排四棵挤成一张），从物品批次原图重切：一排四棵依次春、夏、秋、冬，秋天那棵画成了橙色，
## 常绿树秋天照用夏天那棵；缩到高 230（照 2026-11-05 试验区用户看过的杉树 148×231）。
## 樟树、柳树是镇里的景观树（美术标准 §12.1 景观树和能互动的树种类不重合），不做能砍的；松树原图只有绿、橙两张（没画盖雪版），
## 又是盆景式的弯松（用户不要盆景松），也不用。
## Godot_console --headless --path . --script res://tools/art/map_grid/prepare_wild_trees.gd -- [cedar=<杉树原图的绝对路径>]

const SRC := "res://assets/items/tree_seasons/tree_%s_seasons_%d_map_%s.png"
const DST := "res://assets/map_world/%s/wildtree_%s.png"
const SEASONS4 := ["spring", "summer", "autumn", "winter"]
## 树种 → [物品批次编号, 四季各用第几张和它的用途名]
const SPECIES := {
	"sawtooth_oak": ["03", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"maple": ["04", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"sakura": ["05", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"ginkgo": ["06", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"chestnut": ["07", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"zelkova": ["09", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	# 2026-11-12 杉树、松树补画了四季（art_work/trees_20261112/，tools/art/audit/slice_trees_1112.py 切成物品图），和落叶树一样做；
	# 杉树不再走下面从原图重切的老路（不传 cedar= 就不走），松树新图是正常的黑松、不是盆景松，也做成能砍的
	"cedar": ["01", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
	"pine": ["02", [[1, "spring"], [2, "summer"], [3, "autumn"], [4, "winter"]]],
}
const CEDAR_H := 230


func _initialize() -> void:
	var cedar := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cedar="): cedar = a.substr(6)
	for name in SPECIES:
		var e: Array = SPECIES[name]
		var imgs := []
		for s in e[1]:
			var img := Image.load_from_file(ProjectSettings.globalize_path(SRC % [e[0], s[0], s[1]]))
			img.convert(Image.FORMAT_RGBA8)
			imgs.append(img)
		_save_all(name, _align(imgs))
	if cedar != "":
		var raw := Image.load_from_file(cedar)
		raw.convert(Image.FORMAT_RGBA8)
		_clear_background(raw)
		var parts := _pieces(raw, 4)
		parts.sort_custom(func(a, b): return a.position.x < b.position.x)
		var trees := []
		var k := 0.0
		for i in [0, 1, 1, 3]:
			var piece := raw.get_region(_tight(raw, parts[i]))
			if k == 0.0: k = float(CEDAR_H) / piece.get_height()
			piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
			trees.append(piece)
		_save_all("cedar", _align(trees))
	quit()


func _save_all(name: String, imgs: Array) -> void:
	for i in 4:
		var path: String = DST % [SEASONS4[i], name]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		imgs[i].save_png(ProjectSettings.globalize_path(path))
	print("TREE %s %dx%d" % [name, imgs[0].get_width(), imgs[0].get_height()])


## 树干根部：不透明范围最下面 8 行里不透明像素的左右中点。
func _root(img: Image) -> Vector2:
	var r := img.get_used_rect()
	var lo := r.end.x
	var hi := r.position.x
	for y in range(maxi(r.position.y, r.end.y - 8), r.end.y):
		for x in range(r.position.x, r.end.x):
			if img.get_pixel(x, y).a > 0.6:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	return Vector2((lo + hi + 1) / 2.0, r.end.y)


## 几张图按树干根部对齐，放进同样大的画布（根部在画布底边正中）。
func _align(imgs: Array) -> Array:
	var half := 0.0
	var top := 0.0
	var roots := []
	for img in imgs:
		var r: Rect2i = img.get_used_rect()
		var root := _root(img)
		roots.append(root)
		half = maxf(half, maxf(root.x - r.position.x, r.end.x - root.x))
		top = maxf(top, root.y - r.position.y)
	var w := int(ceil(half)) * 2 + 2
	var h := int(ceil(top)) + 1
	var out := []
	for i in imgs.size():
		var c := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var root: Vector2 = roots[i]
		c.blend_rect(imgs[i], Rect2i(Vector2i.ZERO, imgs[i].get_size()), Vector2i(roundi(w / 2.0 - root.x), roundi(h - root.y)))
		out.append(c)
	return out
