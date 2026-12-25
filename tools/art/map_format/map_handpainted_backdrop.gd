@tool
extends Node2D
## 1:1 高清分块手绘底图节点（2026-11-30）：挂在“地面”节点下（排在最前），加载
## res://assets/map_format/handpainted/<map_id>/<season>/chunk_<c>_<r>.png（每块 1024×1024 源像素，
## scale = 0.25，即每格 16 世界单位 = 64 源像素原生 1:1）。
## - 当季目录存在手绘底图时：显示手绘底图，自动隐藏底层的“混合地面”“混合水岸”以及“高台”显示层（保留“高台数据”与挡路判定）。
## - 当季目录尚未出图时（例如夏秋冬暂未画手绘底图）：自动隐身并恢复“混合地面”“混合水岸”“高台”，四季切换无缝兜底。
## - 玩法格子、挡路表、可耕表、玩家地砖、耕地、存档指纹、摆设与桥码头 100% 不动。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const CHUNK_PX := 1024
const BASE_DIR := "res://assets/map_format/handpainted/"

@export var backdrop_id := "":
	set(v):
		backdrop_id = v
		if is_inside_tree():
			rebuild()
@export var hide_cliff_visual := true:
	set(v):
		hide_cliff_visual = v
		if is_inside_tree():
			_sync_fallback_visibility()
@export var hide_sea_overlay := true:
	set(v):
		hide_sea_overlay = v
		if is_inside_tree():
			_sync_fallback_visibility()

var _season := "spring"
var _active := false
var _syncing_fallback := false
var _last_legacy_state := -1
var _container: Node2D


func is_active() -> bool:
	return _active and visible


func _ready() -> void:
	rebuild()


func _map_id() -> String:
	if backdrop_id != "":
		return backdrop_id
	var g := get_parent()
	var mr := g.get_parent() if g != null else null
	return String(mr.map_id) if (mr != null and "map_id" in mr) else ""


func _map_size() -> Vector2i:
	var g := get_parent()
	if g != null and "size" in g:
		return g.size
	return Vector2i(96, 76)


func _ensure_container() -> void:
	if _container == null or not is_instance_valid(_container):
		_container = Node2D.new()
		_container.name = "手绘底图块"
		add_child(_container, false, Node.INTERNAL_MODE_FRONT)


func _season_dir(s: String) -> String:
	var id := _map_id()
	if id == "":
		return ""
	return "%s%s/%s/" % [BASE_DIR, id, s]


func set_season(s: String) -> Vector2i:
	_season = s
	rebuild()
	if _active and s != "spring":
		return Vector2i(1, 0)
	return Vector2i.ZERO


func rebuild() -> void:
	_ensure_container()
	for c in _container.get_children():
		c.queue_free()
	_active = false

	var dir_path := _season_dir(_season)
	if dir_path == "":
		_sync_fallback_visibility()
		return
	var first_path := dir_path + "chunk_0_0.png"
	if not ResourceLoader.exists(first_path):
		_sync_fallback_visibility()
		return

	var sz := _map_size()
	var total_w := sz.x * Defs.PX
	var total_h := sz.y * Defs.PX
	var cols := (total_w + CHUNK_PX - 1) / CHUNK_PX
	var rows := (total_h + CHUNK_PX - 1) / CHUNK_PX
	var placed := 0
	for r in rows:
		for c in cols:
			var p := "%schunk_%d_%d.png" % [dir_path, c, r]
			if not ResourceLoader.exists(p):
				continue
			var tex := load(p) as Texture2D
			if tex == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.centered = false
			sp.scale = Vector2(0.25, 0.25)
			sp.position = Vector2(c * CHUNK_PX * 0.25, r * CHUNK_PX * 0.25)
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_container.add_child(sp)
			placed += 1

	_active = placed > 0
	_sync_fallback_visibility()
	call_deferred("_sync_fallback_visibility")


func _sync_fallback_visibility() -> void:
	if _syncing_fallback:
		return
	var g := get_parent()
	if g == null:
		return
	_syncing_fallback = true
	var active_now := is_active()
	if g.get_node_or_null("混合地面") == null and g.has_method("rebuild"):
		var want_state := 1 if active_now else 0
		if (not active_now and _last_legacy_state != 0) or (active_now and _last_legacy_state == 0):
			_last_legacy_state = want_state
			g.call("rebuild")
		elif _last_legacy_state == -1:
			_last_legacy_state = want_state
	for n in ["混合地面", "混合水岸"]:
		var ch := g.get_node_or_null(n)
		if ch != null and ch is CanvasItem:
			ch.visible = not active_now
	if hide_sea_overlay:
		for ch in g.get_children(true):
			if (ch.name == "海面" or ch.name == "海面·浪花") and ch is CanvasItem:
				ch.visible = not active_now
	var mr := g.get_parent()
	if hide_cliff_visual and mr != null:
		var cliff := mr.get_node_or_null("高台")
		if cliff != null and cliff is CanvasItem:
			# 隐藏高台下除数据层以外的全部视觉子节点（同时覆盖 map_cliff 的 TileMapLayer 与 map_hybrid_cliff）
			var c_data = cliff.data_layer() if cliff.has_method("data_layer") else null
			for ch in cliff.get_children(true):
				if ch != c_data and ch is CanvasItem:
					ch.visible = not active_now
	if mr != null:
		for layer_name in ["桥码头", "贴地", "摆设"]:
			var layer := mr.get_node_or_null(layer_name)
			if layer != null:
				_sync_baked_children(layer, active_now)
	_syncing_fallback = false


func _sync_baked_children(parent: Node, active_now: bool) -> void:
	for ch in parent.get_children():
		if ch is CanvasItem and bool(ch.get_meta("baked_in_backdrop", false)):
			ch.visible = not active_now
		if ch.get_child_count() > 0:
			_sync_baked_children(ch, active_now)
