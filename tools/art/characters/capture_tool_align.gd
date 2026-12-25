extends SceneTree
## 工具和手对位检查图（2026-11-16 主管要求）：每把工具一张，每行一个方向、每格一帧（帧中间那一刻），人放大，
## tool_swing.json 里这一帧的手心位置标一个红点；看工具的握点是不是落在手上、手是不是握住柄。
## 用法：godot --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x640
##        --script res://tools/art/characters/capture_tool_align.gd -- out=<目录> [tools=hoe,axe] [dirs=down,right]
## look=new：男主角新造型（黑发、绿卫衣、工装裤、眼镜）
var LOOK: Dictionary = {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}} if "look=new" in OS.get_cmdline_user_args() else {}
var GENDER := "female" if "gender=female" in OS.get_cmdline_user_args() else "male"  # gender=female：女主角
const Prop = preload("res://ui/clear_farm/prop.gd")
const DIRS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var out := "res://.test_runs/tool_align"
	var tools := ["scythe", "hoe", "axe", "pickaxe"]
	var dirs := ["down", "right"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("tools="): tools = Array(a.substr(6).split(","))
		elif a.begins_with("dirs="): dirs = Array(a.substr(5).split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var size := root.get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = size
	root.add_child(bg)
	for tool_id in tools:
		var stage := Node2D.new()
		root.add_child(stage)
		var probe = Prop.new()
		probe.kind = "farmer"
		probe.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		stage.add_child(probe)
		probe.set_hero_gender(GENDER, LOOK)
		probe.facing = DIRS[dirs[0]]
		var n: int = probe.action_timing(tool_id).time.size()
		probe.queue_free()
		var cw := size.x / n
		var ch := size.y / dirs.size()
		var zoom := ch / 44.0
		for r in dirs.size():
			for f in n:
				var holder := Node2D.new()
				holder.scale = Vector2(zoom, zoom)
				holder.position = Vector2(cw * (f + 0.5), ch * (r + 0.86))
				stage.add_child(holder)
				var p = Prop.new()
				p.kind = "farmer"
				p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
				holder.add_child(p)
				p.set_hero_gender(GENDER, LOOK)
				p.facing = DIRS[dirs[r]]
				p.play_action(tool_id)
				var times: Array = p.action_timing(tool_id).time
				var t := 0.0
				for i in f: t += float(times[i])
				t += float(times[f]) * 0.6
				p.action_time = t
				p.queue_redraw()
				# 手心红点
				var sw = p.hero.get("tool_swing", {}).get(tool_id, {}).get("rows", {}).get(dirs[r], {})
				if sw is Dictionary and sw.has("hand"):
					var h: Array = sw.hand[mini(f, sw.hand.size() - 1)]
					var wcell: Vector2 = Prop.WORK_CELL / 4.0
					var at := Vector2(-wcell.x * 0.5, 0.5 - wcell.y + Prop.WORK_FOOT / 4.0) + Vector2(float(h[0]), float(h[1])) / 4.0
					var dot := ColorRect.new()
					dot.color = Color(1, 0, 0, 0.85)
					dot.size = Vector2(0.8, 0.8)
					dot.position = at - dot.size * 0.5
					holder.add_child(dot)
		for i in 4: await process_frame
		var img := root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(out.path_join("align_%s.png" % tool_id)))
		stage.queue_free()
		await process_frame
	quit()
