extends RefCounted
## Replaceable art adapter: gameplay supplies identity/stage; registry supplies pixels.
const ArtVariants = preload("res://runtime/art_variants.gd")
const SHADOW_COLOR = Color(0.13,0.16,0.1,0.28)
static func draw_visual(canvas: CanvasItem, bottom_center: Vector2, visual: Dictionary, pixel_scale: float = 2.0, tint: Color = Color.WHITE) -> void:
	if visual.is_empty() or pixel_scale<=0: return
	var p: Dictionary = visual.get("placeholder",{})
	var dimensions: Array = p.get("canvas_size",[16,16])
	var extent = Vector2(float(dimensions[0]),float(dimensions[1]))*pixel_scale
	var origin = bottom_center-Vector2(extent.x*.5,extent.y)
	var texture = visual.get("texture")
	if texture is Texture2D:
		var native: Vector2 = texture.get_size()
		var scale = minf(extent.x/maxf(1,native.x),extent.y/maxf(1,native.y))
		var size = native*scale
		canvas.draw_texture_rect(texture,Rect2(bottom_center-Vector2(size.x*.5,size.y),size),false,tint)
		return
	for block in p.get("blocks",[]):
		var r: Array = block.rect
		canvas.draw_rect(Rect2(origin+Vector2(r[0],r[1])*pixel_scale,Vector2(r[2],r[3])*pixel_scale),Color(str(block.color))*tint)

## Variant art from runtime/art_variants.gd: registered anchor, size and animation frame; pixel blocks when absent.
## World usages draw in world units (pixels ÷ 4); screen usages draw at display_px. `scale` is the caller's view scale.
static func draw_variant(canvas: CanvasItem, anchor_position: Vector2, visual: Dictionary, time_sec: float = 0.0, scale: float = 1.0, tint: Color = Color.WHITE) -> void:
	if visual.is_empty() or scale<=0: return
	if visual.get("variant",{}).is_empty() or not visual.get("texture") is Texture2D:
		draw_visual(canvas,anchor_position,visual,scale,tint)
		return
	var canvas_px: Vector2 = visual.canvas_px
	var size: Vector2 = visual.display_size*scale
	var ratio = size/canvas_px
	var source = ArtVariants.frame_rect(visual,time_sec)
	canvas.draw_texture_rect_region(visual.texture,Rect2(anchor_position-visual.anchor_px*ratio,size),source,tint)

## Ground shadows are always drawn here, never painted into pictures, so light direction stays uniform.
static func draw_ground_shadow(canvas: CanvasItem, anchor_position: Vector2, visual: Dictionary, scale: float = 1.0) -> void:
	var variant: Dictionary = visual.get("variant",{})
	var size = ArtVariants._vec(variant.get("shadow",{}).get("size",[]))
	if size == Vector2.ZERO:
		if variant.is_empty(): return
		size = Vector2(visual.display_size.x*.6,visual.display_size.x*.18)
	size *= scale
	var points = PackedVector2Array()
	for i in 20:
		var angle = TAU*i/20.0
		points.append(anchor_position+Vector2(cos(angle)*size.x*.5,sin(angle)*size.y*.5))
	canvas.draw_colored_polygon(points,SHADOW_COLOR)

static func icon_texture(visual: Dictionary) -> Texture2D:
	if visual.get("texture") is Texture2D and int(visual.get("frame_count",1))>1:
		var atlas = AtlasTexture.new()
		atlas.atlas = visual.texture
		atlas.region = ArtVariants.frame_rect(visual,0.0)
		return atlas
	if visual.get("texture") is Texture2D: return visual.texture
	var p: Dictionary = visual.get("placeholder",{})
	var dimensions: Array = p.get("canvas_size",[16,16])
	var image = Image.create(int(dimensions[0]),int(dimensions[1]),false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for block in p.get("blocks",[]):
		var r: Array = block.rect
		image.fill_rect(Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3])),Color(str(block.color)))
	return ImageTexture.create_from_image(image)
