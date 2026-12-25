extends "res://tools/art/record_insect_battle.gd"
## 新虫骨架的斗虫录像（2026-11-09 用户：用拼好的虫录个斗虫视频看看）。照 tools/art/record_insect_battle.gd 的展示对局：
## 新开一局、捉一只成虫升到 7 级，再用游戏真实的斗虫核心和斗虫画面打几场；新虫还没进虫种表，打斗数值借表里身材相近的虫种，
## 画面换成 assets/items/insect_parts/ 里拼好的骨架、名字栏写新虫的名字。用 Godot 的录像模式运行（要窗口）：
## Godot_console --path . --resolution 1920x1080 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/items_20261108/record_new_bug_battles.gd
## 再用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 26）。AVI 原片很大，放在 .test_runs/，不进仓库。
## 加 -- old：改用 2026-11-01 用户先做的 7 只旧骨架（assets/minigames/battle/rigs/）打四场，好和新骨架对比。
const NEW_RIG := "res://assets/items/insect_parts/insect_%03d_rig.json"
## 每场 [显示名, 新虫编号, 借来跑打斗数值的虫种]，左边是我方
const MATCHES := [
	[["巨脉蜻蜓", 85, "巨脉蜻蜓"], ["日本独角仙", 1, "独角仙"]],  # 特大对大
	[["板足鲎", 87, "板足鲎"], ["七星瓢虫", 9, "瓢虫"]],  # 特大对小
	[["深山锹形虫", 4, "锹形虫"], ["大刀螳螂", 63, "螳螂"]],  # 大对中
	[["碧伟蜓", 39, "蜻蜓"], ["大胡蜂", 67, "胡蜂"]],  # 中对中
	[["琥珀蚁", 89, "琥珀蚁"], ["蝇虎", 83, "跳蛛"]],  # 特小对小
	[["水晶蝶", 92, "水晶蝶"], ["熔岩甲", 91, "熔岩甲"]],  # 大对大
]
const OLD_RIG := "res://assets/minigames/battle/rigs/%s_rig.json"
## 旧骨架四场：[显示名, 旧骨架, 虫种]
const OLD_MATCHES := [
	[["锹形虫", "stag_beetle", "锹形虫"], ["螳螂", "mantis", "螳螂"]],
	[["跳蛛", "jumping_spider", "跳蛛"], ["蚂蚁", "ant", "蚂蚁"]],
	[["巨脉蜻蜓", "giant_dragonfly", "巨脉蜻蜓"], ["凤蝶", "swallowtail", "凤蝶"]],
	[["蟋蟀", "cricket", "蟋蟀"], ["锹形虫", "stag_beetle", "锹形虫"]],
]
const MAX_SECONDS := 50.0  # 一场最多录这么久，没打完就结束这场


## 录像模式下引擎自己逐帧写进 AVI，这里只等帧。
func record(seconds: float) -> void:
	for f in int(seconds * 30):
		farm.focused = true
		await process_frame
		frame += 1


func run() -> void:
	root.position = Vector2i(-5000, -3000)
	root.size = Vector2i(1920, 1080)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://new_bug_video_" + str(Time.get_ticks_usec()) + "/"
	root.add_child(farm)
	await process_frame
	farm.focused = true
	farm.start_new_game()
	var id := ""
	for attempt in 6:
		for point in farm.state.get("capture_points", []):
			if id != "" or not point.available:
				continue
			goto(Map.capture_area(point.id), Map.capture_spot(point.id))
			farm.context_action()
			for bug in farm.state.get("insects", []):
				if bug.get("adult", true):
					id = str(bug.id)
		if id != "":
			break
		farm.session.command("sleep")
		farm._sync_view()
	if id == "":
		push_error("没有捉到成虫")
		quit(1)
		return
	farm._close_modal()
	level_up(id)
	for m in (OLD_MATCHES if OS.get_cmdline_user_args().has("old") else MATCHES):
		await new_match(id, m[0], m[1])
	print("RECORDED ", frame)
	quit()


func new_match(id: String, a: Array, b: Array) -> void:
	var started = farm.start_battle(id)
	if not started.get("ok", false):
		print("START FAIL ", started.get("error", ""))
		return
	var s = farm.session
	var me := _actor(s, str(a[2]))
	var them := _actor(s, str(b[2]))
	if me.is_empty() or them.is_empty():
		print("SKIP ", a[0], " vs ", b[0])
		farm._abandon_battle()
		return
	me.actor.id = id
	var arena = s.Arena.new()
	print("MATCH ", a[0], " vs ", b[0], " ", arena.configure(me.actor, them.actor, s.Config.arena(), int(frame) + 17),
		" 显示体型 ", arena.snapshot().actors.map(func(x): return snappedf(float(x.get("size", 1.0)), 0.01)))
	s.battle_arena = arena
	farm.battle_canvas.set_content_visuals({"names": {id: str(a[0]), "practice_rival": str(b[0])},
		"rigs": {id: _rig_path(a[1]), "practice_rival": _rig_path(b[1])}})
	var t := 0
	while not farm.battle_id.is_empty() and t < int(MAX_SECONDS * 30):
		await record(1.0 / 30.0)
		t += 1
	if not farm.battle_id.is_empty():
		print("TIMEOUT ", a[0], " vs ", b[0])
		farm._abandon_battle()
	await record(1.5)


## 新虫给编号（insect_parts 里拼好的），旧骨架给模板名。
func _rig_path(v) -> String:
	return NEW_RIG % int(v) if v is int or v is float else OLD_RIG % str(v)


## 借来跑打斗数值的虫种生成不出成虫时（有的虫种只有幼虫或从琥珀里出），先换同一档体型的，再按顺序换相近的。
func _actor(s, species: String) -> Dictionary:
	var names := [species]
	for size in s.Config.INSECT_SIZES:
		if species in s.Config.INSECT_SIZES[size]:
			names.append_array(s.Config.INSECT_SIZES[size])
	names.append_array(["蜻蜓", "蓝闪蝶", "菜粉蝶", "螳螂"])
	for name in names:
		var r: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(name), LEVEL, "showcase", "showcase|" + name)
		if r.has("actor"):
			if name != species:
				print("借 ", name, " 代替 ", species)
			return r
	return {}
