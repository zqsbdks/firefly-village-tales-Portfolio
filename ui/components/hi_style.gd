extends StyleBox
## 高清九宫格样式（2026-11-11 界面重设计，共用组件）：贴图按原图大小存（比界面大几倍），画的时候按 texels 缩回去，
## 720p、1080p 下边框、纸纹、铜钉都不糊。普通的 StyleBoxTexture 只能一个贴图像素画一个界面像素，做不到。
## 用法：UiSkin.hi("ur_panel") 取现成的；自己建就设 texture、margins（贴图上的像素 [左,上,右,下]）、texels（几个贴图像素算一个界面像素）。
## 内容边距用 StyleBox 自带的 content_margin_*（界面像素）。

var texture: Texture2D
var margins := [0, 0, 0, 0]
var texels := 3.0
var tint := Color.WHITE
var flip_h := false   # 横着翻过来画（左右对调）
var center_fill := Color(0, 0, 0, 0)  # 不透明时中间不取贴图、改填这个颜色（贴图中间印着花纹、拉长会乱时用，比如收据的虚线）
var hollow := false  # 中间空着不画（当外框用：小游戏外框，2026-11-12）


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0: return
	var k := maxf(texels, 0.01)
	var size := texture.get_size()
	# 目标比两边边距加起来还小时，边距按比例收，免得两头叠在一起
	var mx := minf(1.0, rect.size.x * k / maxf(1.0, float(margins[0] + margins[2])))
	var my := minf(1.0, rect.size.y * k / maxf(1.0, float(margins[1] + margins[3])))
	var squeeze := minf(mx, my)
	if squeeze < 1.0: k /= squeeze
	var into := Transform2D(0.0, Vector2(1.0 / k, 1.0 / k), 0.0, Vector2.ZERO)
	if flip_h: into = Transform2D(Vector2(-1.0 / k, 0.0), Vector2(0.0, 1.0 / k), Vector2(rect.position.x * 2.0 + rect.size.x, 0.0))
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, into)
	if center_fill.a > 0.0:
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(rect.position * k + Vector2(margins[0], margins[1]), rect.size * k - Vector2(margins[0] + margins[2], margins[1] + margins[3])), center_fill * tint)
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item, Rect2(rect.position * k, rect.size * k), Rect2(Vector2.ZERO, size), texture.get_rid(),
		Vector2(margins[0], margins[1]), Vector2(margins[2], margins[3]), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, center_fill.a <= 0.0 and not hollow, tint)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D())
