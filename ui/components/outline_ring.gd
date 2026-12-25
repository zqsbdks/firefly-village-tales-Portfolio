extends Node2D
## 沿 Sprite2D 自己的轮廓描一圈细亮边（2026-11-12 用户定：键盘、手柄时标出面前能互动的东西；鼠标时只换光标；不能是长方形框）。
## 挂在要描的 Sprite2D 下面、画在它后面：把同一张图错开一点、只填一种颜色画几份，物件盖在上面，露出来的一圈就是描边。
## 不靠贴图四周留透明边，切得很紧的单张图（地图摆设）也描得全。
## 用法：OutlineRing.attach(精灵或村民节点, 一屏幕像素合几个本地单位)；OutlineRing.detach(同一个节点)。

const ContentSprite = preload("res://ui/components/content_sprite.gd")
const SILHOUETTE = preload("res://ui/components/silhouette.gdshader")
const NODE_NAME := "OutlineRing"

var step := 4.0  ## 错开多少（精灵的本地单位，约一个屏幕像素）
var fill := Color(1.0, 0.97, 0.82, 0.95)  ## 描边颜色
var _inner: ShaderMaterial
var _outer: ShaderMaterial


static func attach(sprite: CanvasItem, one_pixel: float) -> void:
	if not is_instance_valid(sprite): return
	if sprite is Sprite2D and sprite.texture == null: return
	var ring = sprite.get_node_or_null(NODE_NAME)
	if ring == null:
		ring = load("res://ui/components/outline_ring.gd").new()
		ring.name = NODE_NAME
		ring.show_behind_parent = true
		sprite.add_child(ring, false, Node.INTERNAL_MODE_FRONT)
	ring.step = one_pixel
	ring.set_process(not sprite is Sprite2D)  # 村民走路图一直在换格，跟着重画
	ring.queue_redraw()


## 换描边的颜色（默认米白；举着礼物对着村民时换成粉色）。
static func tint(sprite: Node, color: Color) -> void:
	if not is_instance_valid(sprite): return
	var ring = sprite.get_node_or_null(NODE_NAME)
	if ring == null: return
	ring.fill = color
	if ring._inner != null: ring._inner.set_shader_parameter("fill", color)


static func detach(sprite: Node) -> void:
	if not is_instance_valid(sprite): return
	var ring = sprite.get_node_or_null(NODE_NAME)
	if ring != null: ring.queue_free()


func _ready() -> void:
	_inner = ShaderMaterial.new()
	_inner.shader = SILHOUETTE
	_inner.set_shader_parameter("fill", fill)
	material = _inner


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if get_parent() is Sprite2D: _draw_sprite(get_parent())
	elif get_parent().has_method("drawn_offset"): _draw_npc(get_parent())
	elif get_parent().has_meta("outline_draw"): _draw_marker(get_parent().get_meta("outline_draw"))


## 自己画的标记（2026-11-12：捕虫点上游走的虫、采集点的野菜）：画的地方把 [图, 位置, 缩放] 记在 meta "outline_draw"，这里错开画剪影。
func _draw_marker(shown: Array) -> void:
	if shown.size() < 3 or (shown[0] as Dictionary).is_empty(): return
	for ring in [[step, 0.9]]:  # 虫腿、草叶细，只描一圈，免得缝里填成一团
		for i in 8:
			var off := Vector2.from_angle(TAU * i / 8.0) * float(ring[0])
			ContentSprite.draw_variant(self, shown[1] + off, shown[0], 0.0, float(shown[2]), Color(1, 1, 1, float(ring[1])))


## 村民（npc_sprite.gd）：照它 _draw 的取格规则算出这一刻画的是哪一格（只读它的状态，不改它），在后面画错开的剪影；名字不描。
func _draw_npc(npc: Node2D) -> void:
	# 坐着、泡汤时人画在座位上、池里，用姿势图：照村民自己报的那几件画（npc_sprite.gd 的 outline_parts），
	# 不然描边还按站姿留在他原来站的那一格，人旁边多出一块浅色人形（2026-11-16）
	if npc.has_method("outline_parts"):
		var parts: Array = npc.outline_parts()
		if not parts.is_empty():
			for part in parts:
				for ring in [[step, 1.0], [step * 1.8, 0.35]]:
					for i in 8:
						var shift := Vector2.from_angle(TAU * i / 8.0) * float(ring[0])
						draw_set_transform_matrix(Transform2D(0.0, shift) * (part[1] as Transform2D))
						draw_texture_rect_region(part[0], part[2], part[3], Color(1, 1, 1, float(ring[1])))
			draw_set_transform(Vector2.ZERO)
			return
	var tex: Texture2D = null
	var src := Rect2()
	var size := Vector2.ZERO
	var walk: Texture2D = npc.get("_walk")
	var run: Texture2D = npc.get("_run")
	var lag: Vector2 = npc.get("_lag")
	var pixel: float = npc.PIXEL
	if int(npc.prop) >= 0 and npc.get("_props") != null and int(npc.prop) < int(npc.get("_props").get_width() / npc.PROP_CELL.x):
		tex = npc.get("_props")
		src = Rect2(Vector2(int(npc.prop) * npc.PROP_CELL.x, 0), npc.PROP_CELL)
		size = npc.PROP_CELL * pixel
	elif int(npc.pose) >= 0 and npc.get("_poses") != null:
		tex = npc.get("_poses")
		src = Rect2(Vector2(int(npc.pose) % 4, int(npc.pose) / 4) * npc.POSE_CELL, npc.POSE_CELL)
		size = npc.POSE_CELL * pixel
	else:
		tex = run if run != null and bool(npc.running) and lag != Vector2.ZERO else walk
		if tex == null: return
		src = Rect2(Vector2(floorf(float(npc.get("_frame"))), int(npc.get("_row"))) * npc.CELL, npc.CELL)
		size = npc.CELL * pixel
	var flip: bool = tex != walk and tex != run and bool(npc.flip)
	if flip: draw_set_transform(Vector2(lag.x, 0), 0, Vector2(-1, 1))
	var origin := Vector2(0.0 if flip else lag.x, lag.y)
	var rect := Rect2(origin + Vector2(-size.x * 0.5, npc.FOOT * pixel - size.y), size)
	for ring in [[step, 1.0], [step * 1.8, 0.35]]:
		for i in 8:
			var off := Vector2.from_angle(TAU * i / 8.0) * float(ring[0])
			draw_texture_rect_region(tex, Rect2(rect.position + off, rect.size), src, Color(1, 1, 1, float(ring[1])))
	if flip: draw_set_transform(Vector2.ZERO)


func _draw_sprite(sprite: Sprite2D) -> void:
	if sprite.texture == null: return
	var rect := sprite.get_rect()
	var src := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, sprite.texture.get_size())
	if sprite.hframes > 1 or sprite.vframes > 1:
		var cell := src.size / Vector2(sprite.hframes, sprite.vframes)
		src = Rect2(src.position + cell * Vector2(sprite.frame % sprite.hframes, sprite.frame / sprite.hframes), cell)
	if sprite.flip_h: src = Rect2(src.position + Vector2(src.size.x, 0), Vector2(-src.size.x, src.size.y))
	if sprite.flip_v: src = Rect2(src.position + Vector2(0, src.size.y), Vector2(src.size.x, -src.size.y))
	# 一圈 8 个方向，各错开 step；再外面一圈 1.8 倍、很淡，边就软一点
	for ring in [[step, 1.0], [step * 1.8, 0.35]]:
		for i in 8:
			var off := Vector2.from_angle(TAU * i / 8.0) * float(ring[0])
			draw_texture_rect_region(sprite.texture, Rect2(rect.position + off, rect.size), src, Color(1, 1, 1, float(ring[1])))
