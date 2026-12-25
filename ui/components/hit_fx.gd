extends Node2D
## 工具打中时的小特效（2026-11-12，主角动作加帧：打中那一帧出土块、木屑、火星、水花、草屑）。
## 美术图（美术会话说明 art_work/hero_motion_20261112/README.md）：assets/characters/fx/hit_<工具>.png，1 行 6 帧、每格 96×96 源像素、
## 打中点在格子里 (48,64)、每帧 0.05 秒。2026-11-15 起每种都有图了（咬一口 hit_eat.png 到了），没图时程序撒小碎屑的兜底已删：没图不出。
## 用法：HitFx.spawn(父节点, 世界位置, 种类, 工具)；播完自己删掉。
const UiMotion = preload("res://ui/components/ui_motion.gd")
const ImpactFx = preload("res://ui/components/impact_fx.gd")
const DIR := "res://assets/characters/fx/"
const CELL := 96.0
const ORIGIN := Vector2(48, 64)
const FRAME_TIME := 0.05
## 种类没给工具时用哪张图（hit_<工具>.png）：土块、木屑、火星、水花、草屑、咬一口的碎屑、只有冲击闪光
## （flash：2026-11-15 打击感返工，砍树、敲石头时碎片由 impact_fx.gd 的碎屑出，这里只放从镐子图取的火星闪光，按材料上色）。
const KINDS := {"dirt": "hoe", "wood": "axe", "spark": "pickaxe", "splash": "watering_can", "grass": "scythe", "crumb": "eat", "flash": "flash"}
## 闪光按材料上的颜色（打中的东西的类，hit_feel.json 的 targets）
const FLASH_TINT := {"tree": Color("fff1d2"), "stump": Color("fff1d2"), "young": Color("fff1d2"), "twig": Color("fff1d2"), "rock": Color("ffe27a"), "boulder": Color("ffe27a")}

var kind := ""
var tool_id := ""
var time := 0.0
var sheet: Texture2D
var frames := 1


## hero：挥工具的人（可省）。打中点在人的脚底线上方（朝上挥、打中的格子在人前方即画面上方）时，特效不再强行压在最上层，
## 交给父节点的按 y 排序画在人后面，不盖住人（2026-11-16 用户：背对镜头时特效把人盖住了）。
static func spawn(parent: Node, at: Vector2, kind_id: String, tool := "", hero: Node2D = null) -> Node2D:
	if parent == null or not KINDS.has(kind_id): return null
	var fx = load("res://ui/components/hit_fx.gd").new()
	fx.kind = kind_id
	fx.tool_id = str(KINDS[kind_id]) if kind_id == "flash" or tool == "" else tool
	fx.position = at
	fx.z_index = 5
	if hero != null and at.y < hero.position.y - 1.0:
		fx.z_index = hero.z_index
		fx.z_as_relative = hero.z_as_relative
	parent.add_child(fx)
	if hero != null and fx.z_index == hero.z_index and hero.get_parent() == parent and not (parent is Node2D and (parent as Node2D).y_sort_enabled):
		parent.move_child(fx, hero.get_index())  # 父节点不按 y 排序时：排到人前面一位（先画）
	return fx


func _ready() -> void:
	name = "HitFx_" + kind
	var path := DIR + "hit_%s.png" % tool_id
	if ResourceLoader.exists(path):
		sheet = load(path)
		frames = maxi(1, int(round(float(sheet.get_width()) / CELL)))


func _process(delta: float) -> void:
	if ImpactFx.held(): return  # 顿帧时停住（2026-11-15 打击手感）
	time += delta
	if sheet == null or time >= frames * FRAME_TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if sheet == null: return
	var f := mini(int(time / FRAME_TIME), frames - 1)
	# 和世界素材一样：源像素除以 4；打中点 ORIGIN 对准 position
	draw_texture_rect_region(sheet, Rect2(-ORIGIN / 4.0, Vector2(CELL, CELL) / 4.0), Rect2(f * CELL, 0, CELL, CELL))
