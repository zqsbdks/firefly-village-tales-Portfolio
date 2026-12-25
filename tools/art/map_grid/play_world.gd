extends "res://tools/art/map_format/map_play.gd"
## 灰盒世界试玩（2026-11-06）：从正式农场灰盒出发，走到地图边的出口格就换到相邻那张灰盒，落在对面的“从××来”到达点。
## 只是试玩，不存盘、不碰游戏里的测试地图。没做灰盒的图、屋里都还没有，走上去左上角提示一下。
## 按键同 map_play.gd（F3 看每格属性）。命令行加 -- map=<编号> 可以直接从某张图开始。

const FARM := "res://tools/art/farm_formal/farm_formal_graybox.tscn"
const GRID := "res://tools/art/map_grid/scenes/%s.tscn"
const SELF := "res://tools/art/map_grid/play_world.tscn"

static var next_map := ""
static var next_point := ""

var _hint := ""
var _hint_left := 0.0
var _on_trigger: Node = null


static func scene_of(id: String) -> String:
	if id == "farm_formal":
		return FARM
	var p := GRID % id
	return p if ResourceLoader.exists(p) else ""


func _ready() -> void:
	if next_map == "":
		next_map = "farm_formal"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("map="):
				next_map = a.substr(4)
	map_scene = scene_of(next_map)
	start_cell = Vector2(46.5, 18.6)
	super._ready()
	title = "灰盒世界 · " + String(map.map_name).replace("（灰盒）", "").replace("（正式版灰盒）", "")
	get_window().title = title
	var at := Vector2(-1, -1)
	for p in map.get_node("点位").get_children():
		if p.kind == "到达点" and (p.point_name == next_point or (next_point == "" and at.x < 0)):
			at = p.position
	if next_point != "" or next_map != "farm_formal":
		player.position = at if at.x >= 0 else Vector2(W, H) * TILE * 0.5
	_walk_last = player.position
	_on_trigger = _trigger_at(player.position)
	_update_hud()


func _update_hud() -> void:
	super._update_hud()
	if _hint != "":
		hud.text = _hint + "\n" + hud.text


func _trigger_at(pos: Vector2) -> Node:
	var c := Vector2i((pos / TILE).floor())
	for t in map.get_node("触发点").get_children():
		if (t.kind == "出口" or t.kind == "门") and t.cells().has(c):
			return t
	return null


func _process(delta: float) -> void:
	super._process(delta)
	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint = ""
			_update_hud()
	var t := _trigger_at(player.position)
	if t == _on_trigger:
		return
	_on_trigger = t
	if t == null:
		return
	if t.kind == "门":
		_say("%s：屋里还没做" % t.text)
		return
	var path := scene_of(t.target_map)
	if path == "":
		_say("往%s：这张图的灰盒还没做" % t.text)
		return
	next_map = t.target_map
	next_point = t.target_point
	get_tree().change_scene_to_file.call_deferred(SELF)


func _say(s: String) -> void:
	_hint = s
	_hint_left = 2.5
	_update_hud()
