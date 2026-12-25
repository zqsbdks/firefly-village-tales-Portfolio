extends SceneTree
## 美术第二批接入录像（2026-11-15，接入表 art_work/placeholder_art_20261115/README.md）：
## ① 云隐温泉的露天池里几位村民泡汤、店里座位上几位村民坐着（正式姿势图 pose.png，不再截走路图下半截）
## ② 冬天、秋天的翻找近景（草丛、落叶堆），抓到虫的闪光
## ③ 斗虫：17 条新招式、事件特效（反击、开打的字走文本表，换打法、收回的图切出来是空的、照旧程序画），场上臭气团、粪球、狐火，虫身强化、中毒、减益，名牌弧带和纸签，
##    开场对决、胜利底纹。段落写进 steps.srt（make_video.py 画字幕条）。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_placeholder_art2.gd -- out=<目录>
const TileMaps := preload("res://runtime/tile_maps.gd")
const World := preload("res://runtime/clear_world.gd")
const NpcSprite := preload("res://ui/clear_farm/npc_sprite.gd")
const Show := preload("res://ui/battle/battle_show.gd")
const RIGS := "res://assets/minigames/battle/rigs/"
var farm
var args := {"out": "res://.test_runs/placeholder_art2/"}
var frames := 0
var cues := []
const MINORS := ["hanai_yu", "hayase_itsuki", "matsubara_yota", "hamano_konagi", "nomura_momo", "kashiwagi_suzu"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		frames += 1
		await process_frame


func _cue(text: String, start: float) -> void:
	cues.append([start, frames / 30.0, text])


func _villagers() -> Array:
	var out := []
	for d in DirAccess.get_directories_at("res://assets/characters/"):
		if d in ["fx", "protagonist", "protagonist_female"] or d in MINORS: continue
		if FileAccess.file_exists("res://assets/characters/%s/pose.png" % d) or ResourceLoader.exists("res://assets/characters/%s/pose.png" % d): out.append(d)
	return out


func _goto(area: String, pos: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm._update_camera()


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_placeholder_art2/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_placeholder_art2/"))
	root.add_child(farm)
	await process_frame
	print("ART2 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	farm.session.advance_time(240.0, false)
	await _wait(0.3)
	await _poses()
	await _investigate()
	farm.queue_free()
	await process_frame
	await _battle()
	_write_srt()
	quit()


## ① 姿势：找温泉池、座位的地图点，摆几位村民
func _poses() -> void:
	var people := _villagers()
	var soak := []
	var seats := []
	var seat_map := ""
	for p in TileMaps.facts("cloud_onsen").get("points", {}):
		if "温泉池" in str(p) or "泡汤" in str(p): soak.append(TileMaps.facts("cloud_onsen").points[p])
	for id in TileMaps.MAPS:
		var pts: Dictionary = TileMaps.facts(id).get("points", {})
		var found := []
		for p in pts:
			for w in ["吧台座", "饭桌", "座位", "牌桌"]:
				if w in str(p): found.append([str(p), pts[p]])
		if found.size() > seats.size(): seats = found; seat_map = id
	# 地图上“露天温泉池”的点落在池边石板上（点位问题已报主管）：录像在那一点附近找真正是水的格摆人
	if not soak.is_empty():
		var center: Vector2 = soak[0]
		var wet := []
		for dy in range(-10, 3):
			for dx in range(-10, 11):
				var p: Vector2 = center + Vector2(dx, dy) * 16.0
				if World.water_kind_at("cloud_onsen", p) != "" and wet.all(func(q): return q.distance_to(p) > 30.0): wet.append(p)
		if not wet.is_empty(): soak = wet
	print("ART2 泡汤点 ", soak.size(), " 座位 ", seat_map, " ", seats.size())
	if not soak.is_empty():
		_goto("cloud_onsen", soak[0] + Vector2(0, 30))
		var made := []
		for k in mini(5, soak.size()):
			var n = NpcSprite.new()
			n.setup(str(people[k * 3 % people.size()]), Color.WHITE, "", null)
			n.position = soak[k]
			n.face = ["down", "left", "right", "down", "up"][k]
			n.stance = "soak"
			farm.area_roots["cloud_onsen"].add_child(n)
			made.append(n)
		farm.player.position = soak[0] + Vector2(0, 40)
		farm._update_camera()
		var s0 := frames / 30.0
		await _wait(4.0)
		_cue("温泉：村民泡汤用正式姿势图（不再截走路图的上半身），水波纹、热气照旧", s0)
		for n in made: n.queue_free()
	if not seats.is_empty():
		_goto(seat_map, seats[0][1] + Vector2(0, 30))
		var made := []
		for k in mini(6, seats.size()):
			var n = NpcSprite.new()
			n.setup(str(people[(k * 5 + 2) % people.size()]), Color.WHITE, "", null)
			n.position = seats[k][1]
			n.face = ["down", "up", "left", "right", "down", "up"][k]
			n.stance = "sit"
			farm.area_roots[seat_map].add_child(n)
			made.append(n)
		farm.player.position = seats[0][1] + Vector2(0, 40)
		farm._update_camera()
		var s1 := frames / 30.0
		await _wait(4.0)
		_cue("店里：村民坐在座位上（坐椅子朝下、朝上、侧坐），用正式姿势图", s1)


## ② 翻找近景：冬天草丛、冬天落叶堆、秋天草丛，各演一下抓到虫的闪光
func _investigate() -> void:
	farm.set_process(false)
	for c in [["winter", "bush", "冬天的翻找近景：冻土、薄雪、枯草（新图），抓到虫的闪光换成画好的图"], ["winter", "leaves", "冬天的落叶堆近景（新图）"], ["autumn", "bush", "秋天的翻找近景：秋叶、更多落叶（新图）"]]:
		farm.state["season"] = c[0]
		farm.investigate(str(c[1]), "showcase")
		var v = farm.investigate_view
		var s0 := frames / 30.0
		await _wait(1.6)
		if is_instance_valid(v):
			v.insect_at = Vector2(10, 6)
			v.caught_at = v.elapsed
		await _wait(1.4)
		_cue(str(c[2]), s0)
		if is_instance_valid(v): v.queue_free()
		await process_frame


## ③ 斗虫
var show
var snap := {}
var ticks := 0


func _fake_frame(events: Array) -> void:
	ticks += 3
	snap.ticks = ticks
	show.present("battle", snap.duplicate(true), false, events)
	await process_frame
	frames += 1


func _actor(id: String, x: float, heading: float, element: String) -> Dictionary:
	return {"id": id, "position": [x, 0.0], "heading": heading, "hp": 100.0, "energy": 40.0, "stats": {"血量": 100.0}, "element": element,
		"size": 1.25, "style": "brawler", "ai": {}, "family": "horned" if id == "mine" else "moth",
		"skills": [{"id": "挑角", "element": "甲"}, {"id": "镰斩", "element": "刃"}]}


func _battle() -> void:
	show = Show.new()
	show.size = Vector2(1280, 720)
	root.add_child(show)
	show.set_venue("hall", "")
	show.set_content_visuals({"names": {"mine": "大锹形虫", "theirs": "巨脉蜻蜓"}, "rigs": {"mine": RIGS + "stag_beetle_rig.json", "theirs": RIGS + "giant_dragonfly_rig.json"},
		"levels": {"mine": 7, "theirs": 6}, "sizes": {"mine": 1.4, "theirs": 1.0}, "badges": {"mine": ["ancient", "pedigree"], "theirs": ["shiny"]}})
	snap = {"ticks": 0, "result": {}, "actors": [_actor("mine", -3.4, 0.0, "甲"), _actor("theirs", 3.4, PI, "翅")]}
	var s0 := frames / 30.0
	for k in 120: await _fake_frame([])
	_cue("斗虫开场：对决底纹换成画好的暖、冷两半（不带字）；名牌弧带、纸签、类别章、名门标记都是图", s0)
	var names := [["gong", "开局锣（“开打”两个字走文本表）"], ["lots", "抽签"], ["toss", "甩"], ["streak", "疾冲"], ["wingslap", "翅拍"], ["hush", "静伏装死"],
		["eyespot", "假眼纹"], ["drain", "吸取"], ["counter", "反击（字走文本表）"], ["spray", "喷液"], ["fly", "飞"], ["tease", "引草"], ["spirit", "斗志"],
		["pose", "亮相"], ["cheer", "欢呼"], ["sigh", "叹气"], ["switch", "换打法"], ["recall", "收回"], ["passive", "被动触发"]]
	var a: Vector2 = show._stage_pos(0)
	var b: Vector2 = show._stage_pos(1)
	var s1 := frames / 30.0
	for n in names:
		var opts := {"to": b, "text": {"lots": "先派：大锹形虫", "switch": "硬拼", "passive": "硬壳"}.get(n[0], ""), "color": Color("e8a04a")}
		show.fx.play(str(n[0]), a if not n[0] in ["cheer", "sigh"] else (a + b) * 0.5 + Vector2(0, -180), opts)
		for k in 36: await _fake_frame([])
	_cue("斗虫招式、事件特效 17 条换成画好的序列帧（换打法、收回的图是空的，照旧程序画）", s1)
	# 场上留着的东西、虫身状态
	snap.actors[0]["cloud"] = {"pos": [0.0, 1.5], "r": 1.6, "t": 3.0}
	snap.actors[0]["shots"] = [{"kind": "ball", "pos": [-1.0, -1.0], "vel": [1.2, 0.0]}, {"kind": "fire", "pos": [1.5, -1.6], "vel": [0.0, 1.0]}]
	snap.actors[0]["effects"] = {"攻击": {"multiplier": 1.3}}
	snap.actors[1]["effects"] = {"poison": {}, "防御": {"multiplier": 0.7}}
	var s2 := frames / 30.0
	for k in 150:
		snap.actors[0].shots[0].pos = [-1.0 + k * 0.02, -1.0]
		snap.actors[0].shots[1].pos = [1.5, -1.6 + k * 0.015]
		await _fake_frame([])
	_cue("场上臭气团、粪球、狐火，虫身强化光点、中毒泡、减益水滴，都换成画好的序列帧", s2)
	snap.actors[0].erase("cloud"); snap.actors[0].erase("shots")
	var s3 := frames / 30.0
	snap.actors[1].hp = 0.0
	await _fake_frame([{"attacker": 0, "target": 1, "skill": "挑角", "kind": "physical", "move": "horn", "damage": 30.0, "critical": true, "back": false}])
	for k in 240:
		await _fake_frame([])
		if show.phase == "report": break
	_cue("最后一击后的胜利底纹：放射光束图按胜方系色着色", s3)


func _write_srt() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
