extends "res://tools/art/insect_motion/record_match_flow.gd"
## 录“招式按体形分套”的试做录像（2026-11-17 主管派活）：走真实界面开一场练习赛（派虫、打法签、引草、换打法按钮都在），
## 我方和对手按参数指定虫种；开打后整局改成四分之一速（Engine.time_scale），看清每一招前摇、发力、收招。
## 程序只做两件事：备存档时放进指定的虫，把练习赛的野虫换成指定虫种（会话子类改 _practice_rival）；其余全走真实键盘事件。
## 用法同 record_match_flow.gd，把脚本换成本文件，参数：-- pair=蜜蜂,晶石蝎 [fight=16]（fight 是按游戏时间打多少秒）。

class ForcedRival extends "res://tests/support/deterministic_session.gd":
	var rival_name := ""
	func _practice_rival(level: int, day: int) -> Dictionary:
		var sp := str(InsectLife.Catalog.species_id(rival_name))
		return _rival_actor(sp, level, "practice", "practice|%d|forced" % day)

var mine := "蜜蜂"
var theirs := "晶石蝎"
var fight_time := 16.0
var speed := 0.25 ## speed=1 按正常速度录（2026-11-17 用户要正常速度的斗虫录像）


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("pair="):
			var two := arg.substr(5).split(",")
			mine = two[0]; theirs = two[1]
		elif arg.begins_with("fight="): fight_time = float(arg.substr(6))
		elif arg.begins_with("speed="): speed = float(arg.substr(6))
	call_deferred("body_flow")


func body_flow() -> void:
	farm = FlowFarm.new()
	var s := ForcedRival.new()
	s.rival_name = theirs
	farm.session = s
	farm.save_root = "user://body_moves_record/"
	root.add_child(farm)
	process_frame.connect(func():
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	farm.set_process(false)
	farm.start_new_game()
	var bugs: Array = give_bugs(s, [[mine, 12]])
	if bugs.is_empty():
		note("放不进 " + mine); quit(1); return
	give_styles(s, bugs)
	farm.guide.seen["battle_first"] = true
	home(s)
	farm._apply_area()
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	var top := CanvasLayer.new(); top.layer = 120; root.add_child(top)
	pointer = Sprite2D.new(); pointer.centered = false
	pointer.texture = UiSkinLib.tex("ur_cursor"); pointer.scale = Vector2(0.085, 0.085)
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer.position = Vector2(450, 260)
	top.add_child(pointer)
	farm.set_process(true)
	process_frame.connect(func(): if is_instance_valid(farm): farm.focused = true)
	await seconds(0.6)
	farm.start_match("practice")
	if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
		note("练习赛没开起来：" + str(farm.message)); quit(1); return
	var show = farm.battle_canvas
	await wait_for(func(): return not show.lots.active(), 6.0)
	await seconds(0.6)
	await press(KEY_RIGHT)
	await seconds(0.4)
	await press(KEY_ENTER)
	await wait_for(func(): return farm.battle_canvas is ShowScript and farm.battle_canvas.phase in ["prefight", "fight"], 4.0)
	show = farm.battle_canvas
	await wait_for(func(): return not show.cutscene.active(), 5.0)
	if show.phase == "prefight": await press(KEY_ENTER)
	await wait_for(func(): return show.phase == "fight", 3.0)
	note("开打：%s 对 %s，速度 %s" % [mine, theirs, speed])
	Engine.time_scale = speed
	var seen := {}
	for k in int(fight_time / speed * FPS):
		if not is_instance_valid(show) or show.phase != "fight": break
		for i in show._act:
			var act: Dictionary = show._act[i]
			if not (seen.has(i) and is_same(seen[i], act)):
				seen[i] = act
				note("第 %d 帧 %s 出招动作 %s" % [k, mine if i == 0 else theirs, str(act.get("action", ""))])
		for e in show.fx.effects:
			if not e.has("logged"):
				e["logged"] = true
				note("第 %d 帧 特效 %s" % [k, str(e.name)])
		await process_frame
	Engine.time_scale = 1.0
	note("录完")
	farm.queue_free()
	await process_frame
	quit(0)
