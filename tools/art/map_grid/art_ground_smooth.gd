@tool
extends Node2D
## 地面过渡平滑层（ground_smooth.gdshader）：盖满整张图的一块，挂在“地面”节点下面（画在地面图块之后、玩家地砖之前）。
## 草、土、石板纹理每次画都从“地面”节点取，换季时跟着换（map_root.set_season 换的是地面节点的纹理）。

@export var raw_mask: Texture2D
@export var smooth_mask: Texture2D
@export var cells := Vector2(100, 80)
## 整张广场石板（换季时 map_root.set_season 按 /spring/ 换这张）
@export var texture: Texture2D

var _last := []


func _ready() -> void:
	if material == null:
		var m := ShaderMaterial.new()
		m.shader = load("res://tools/art/map_grid/ground_smooth.gdshader")
		material = m
	_sync()


func _process(_dt: float) -> void:
	_sync()


func _sync() -> void:
	var g := get_parent()
	if g == null or not (material is ShaderMaterial): return
	var now := [g.get("grass_tex"), g.get("dirt_tex"), g.get("stone_tex"), raw_mask, smooth_mask, texture]
	if now == _last: return
	_last = now
	var m: ShaderMaterial = material
	m.set_shader_parameter("grass_tex", now[0])
	m.set_shader_parameter("dirt_tex", now[1])
	m.set_shader_parameter("stone_tex", now[2])
	m.set_shader_parameter("raw_mask", raw_mask)
	m.set_shader_parameter("smooth_mask", smooth_mask)
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("plaza_tex", texture)
	m.set_shader_parameter("has_plaza", texture != null)
	if texture != null: m.set_shader_parameter("plaza_world", Vector2(256.0, 256.0 * texture.get_height() / texture.get_width()))
	var tint = g.get("dirt_tint")
	if tint is Color: m.set_shader_parameter("dirt_tint", Vector3(tint.r, tint.g, tint.b))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, cells * 16.0), Color.WHITE)
