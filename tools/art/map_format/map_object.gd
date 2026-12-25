extends Sprite2D
## 地图上的单件小图（树、灌木、摆设、栅栏、绿篱……），放在“摆设”层，按脚底前后排序；position 是脚底。
## item_id 有值的是能互动的（能摇、能砍、能敲，编号对应正式游戏的物品），空的是纯装饰（用户：装饰树和可互动的树分开）。
## block 是挡路的格（相对脚下那一格），fade_rect 是人走到后面时变半透明的范围（相对脚底，空 = 不变），
## leaves 是会掉的叶子、花瓣种类（空 = 不掉），leaf_every 两片之间隔几秒（最少、最多）。

const Ruler = preload("res://ui/components/outdoor_scale.gd")
@export var item_id := ""
@export var block := Rect2i()
@export var fade_rect := Rect2()
@export var leaves := PackedStringArray()
@export var leaf_every := Vector2(3, 6)


const FIXTURE_MODELS := {"iron_lamp_h258":"streetlight", "iron_lamp":"streetlight", "notice_board_big_h248":"board", "notice_board_big_new_h248":"board",
	"signpost_h171":"sign", "notice_board":"board", "museum_signstand":"sign", "stone_lantern_onsen":"stone_lantern", "prop_石灯笼":"stone_lantern"}

func fit_fixture() -> void:
	if texture == null: return
	var model := str(FIXTURE_MODELS.get(texture.resource_path.get_file().get_basename(),""))
	if model == "": return
	var used := Ruler.bounds(texture)
	scale = Vector2.ONE * Ruler.texture_scale(texture,model)
	centered = false
	offset = -Vector2(used.get_center().x,used.end.y)
	if fade_rect.has_area():
		var visible_size := Vector2(used.size) * scale
		fade_rect = Rect2(-Vector2(visible_size.x * 0.5,visible_size.y),visible_size)

func foot_cell() -> Vector2i:
	return Vector2i(floori(position.x / 16.0), floori((position.y - 1.0) / 16.0))


func block_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o := foot_cell() + block.position
	for y in block.size.y:
		for x in block.size.x:
			out.append(o + Vector2i(x, y))
	return out


## 图里树根在哪（源像素，2026-11-15 打击感返工）：最下面一排不透明像素的下沿；横向取最下面约 6% 高度（至少 8 行）里每行
## 不透明部分中点的中位数（树根两边伸出的根须不对称时不歪到一边）。能砍的树按它摆（offset = -root_of），以后换图不用改场景；
## 砍倒后的树桩、倒下的转轴、打中点、碎屑落地线都从这一点算。每张图（和图里的一块）算一次。
static var _roots := {}
static func root_of(texture: Texture2D, region := Rect2()) -> Vector2:
	if texture == null: return Vector2.ZERO
	var key := "%s|%s" % [texture.resource_path if texture.resource_path != "" else str(texture.get_rid()), region]
	if _roots.has(key): return _roots[key]
	var full: Rect2 = region if region.size != Vector2.ZERO else Rect2(Vector2.ZERO, texture.get_size())
	var out := Vector2(full.size.x * 0.5, full.size.y)
	var img := texture.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed(): img.decompress()
		var x0 := int(full.position.x)
		var y0 := int(full.position.y)
		var w := int(full.size.x)
		var bottom := -1
		var centers: Array[float] = []
		var span := maxi(8, int(full.size.y * 0.06))
		for y in range(int(full.size.y) - 1, -1, -1):
			if bottom >= 0 and y < bottom - span: break
			var first := -1
			var last := -1
			for x in w:
				if img.get_pixel(x0 + x, y0 + y).a > 0.5:
					if first < 0: first = x
					last = x
			if first < 0 or last - first < 1: continue
			if bottom < 0: bottom = y
			centers.append((first + last + 1) * 0.5)
		if bottom >= 0:
			centers.sort()
			out = Vector2(centers[centers.size() / 2], bottom + 1.0)
	_roots[key] = out
	return out


## 能砍的树按图的树根摆：脚底（节点原点）正好是图里的树根；人走到后面变淡的范围跟着现在这张图的大小（同 build_map_art.gd 的 _add）。
static func anchor_tree(s: Sprite2D) -> void:
	if s == null or s.texture == null: return
	if "item_id" in s and str(s.item_id).begins_with("wild_tree_"):
		s.scale = Vector2.ONE * Ruler.tree_scale(s.texture)
	s.centered = false
	s.offset = -root_of(s.texture)
	if s.get_script() != null and "fade_rect" in s and s.fade_rect.size != Vector2.ZERO:
		var w := s.texture.get_width() * absf(s.scale.x)
		var left := s.offset.x * absf(s.scale.x)
		var top := s.offset.y * absf(s.scale.y)
		s.fade_rect = Rect2(left + w * 0.05, top, w * 0.9, -top - 6.0)
		if s.has_meta("wild_fade_entry"):
			var fade: Array = s.get_meta("wild_fade_entry")
			fade[1] = Rect2(s.position + s.fade_rect.position,s.fade_rect.size)
