extends SceneTree
## 海岸近景（2026-11-16 海面层验收）：只载地图场景、不带界面，镜头放大对着一处海岸，按帧存图或录像。
## 截图：Godot_console --path . --resolution 1280x720 --script res://tools/art/map_format/record_sea.gd -- map=shionone_beach at=30,43 out=<目录> [frames=0,30,60] [zoom=4]
## 录像：再加 --write-movie <输出.avi> --fixed-fps 30（frames 不给时录 330 帧就退出），用 ffmpeg 转 MP4。

var frame := 0
var shots := PackedInt32Array()
var last := 330
var out := ""


func _initialize() -> void:
	var map := "shionone_beach"
	var at := Vector2(30, 43)
	var zoom := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="): map = a.substr(4)
		elif a.begins_with("at="):
			var p := a.substr(3).split(",")
			at = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("zoom="): zoom = float(a.substr(5))
		elif a.begins_with("frames="):
			for f in a.substr(7).split(","): shots.append(int(f))
	if not shots.is_empty():
		last = shots[shots.size() - 1]
		DirAccess.make_dir_recursive_absolute(out)
	var scene: PackedScene = load("res://tools/art/map_grid/scenes/%s.tscn" % map)
	var m: Node = scene.instantiate()
	root.add_child(m)
	var cam := Camera2D.new()
	cam.position = at * 16.0
	cam.zoom = Vector2(zoom, zoom)
	m.add_child(cam)
	cam.enabled = true


func _process(_delta: float) -> bool:
	if shots.has(frame):
		root.get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [out, frame])
	frame += 1
	return frame > last
