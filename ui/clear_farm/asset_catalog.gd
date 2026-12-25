extends RefCounted
const PIXELS_PER_UNIT = 4.0
const PATH = "res://assets/clear_farm/standard_v1/catalog.json"
var assets: Dictionary
var textures = {}

func _init() -> void:
	assets = JSON.parse_string(FileAccess.get_file_as_string(PATH)).assets

## 素材表里没有的图（例如 2026-11-03 删掉的障碍物图）返回空，调用方跳过不画。
func texture(id: String) -> Texture2D:
	if not assets.has(id): return null
	if not textures.has(id): textures[id]=load(assets[id].path)
	return textures[id]

func world_size(id: String) -> Vector2:
	var tex=texture(id)
	return Vector2.ZERO if tex==null else tex.get_size()/PIXELS_PER_UNIT

func anchor(id: String) -> Vector2:
	if not assets.has(id): return Vector2.ZERO
	var a=assets[id].anchor_px
	return Vector2(a[0],a[1])/PIXELS_PER_UNIT

func draw_native(canvas: CanvasItem, id: String, feet: Vector2) -> void:
	canvas.draw_texture_rect(texture(id),Rect2(feet-anchor(id),world_size(id)),false)

func crop_id(crop: String, stage: String) -> String:
	if stage in ["seed","seedling","withered"]: return "stage_"+stage
	if stage=="harvest": return "crop_"+crop if assets.has("crop_"+crop) else "stage_leaf"
	if crop in ["corn","wheat","rice","thunderbeast_millet"]: return "stage_grain"
	if crop in ["melon","pumpkin","cucumber","kappa_cucumber","watermelon","luminous_gourd","bitter_melon"]: return "stage_vine"
	if crop in ["green_bean","edamame","phoenix_bean"]: return "stage_bean"
	if crop=="sunflower": return "stage_flower"
	if crop in ["turnip","daikon","carrot","potato","ginger","sweet_potato","taro"]: return "stage_root"
	return "stage_leaf"
