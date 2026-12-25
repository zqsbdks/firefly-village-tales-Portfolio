extends "res://tools/art/insect_motion/record_match_flow.gd"
## 用法见同目录 assemble_body_review.py。沿用真实练习赛，从开打截到败退。
## 录像夹具只安排站位、出招次序和判负；判定、动作、招名、特效和声音均走原有斗虫流程。

const ReviewMoves = preload("res://ui/battle/rig_moves.gd")
const ReviewLife = preload("res://runtime/game_insect_life.gd")
const ReviewMotion = preload("res://ui/components/insect_motion.gd")
const ReviewPlate = ShowScript.Plate
const RIVAL := "螳螂"
const WINDOW_SIZE := Vector2i(1280, 720)
const WINDOW_POSITION := Vector2i(-6000, -6000)
const REVIEW_ROOT := "res://.test_runs/insect_moves_20261119/"

class ReviewSession extends "res://tests/support/deterministic_session.gd":
	func _practice_rival(level: int, day: int) -> Dictionary:
		return _rival_actor(InsectLife.Catalog.species_id(RIVAL), level, "practice", "body_review|%d" % day)

var species := ""
var kind := ""
var report := {"start": 0, "end": 0, "moves": []}


func _initialize() -> void:
	create_timer(300.0, true, false, true).timeout.connect(fail.bind("录像超过 5 分钟"))
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		fail("参数应为体形代码和虫种")
		return
	kind = args[0]
	species = args[1]
	call_deferred("record_review")


func fail(reason: String) -> void:
	push_error(reason)
	quit(1)


func keep_window() -> void:
	if root.size != WINDOW_SIZE: root.size = WINDOW_SIZE
	if root.position != WINDOW_POSITION: root.position = WINDOW_POSITION
	if is_instance_valid(farm): farm.focused = true


func record_review() -> void:
	seed(20261119)
	if ReviewMotion.kind_for(species) != kind:
		fail("%s 的体形不是 %s" % [species, kind])
		return
	if not plate_art_ready():
		fail("状态栏贴图导入未完成，请先运行 assemble_body_review.py 导入资源")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REVIEW_ROOT))
	farm = FlowFarm.new()
	var session := ReviewSession.new()
	farm.session = session
	farm.save_root = REVIEW_ROOT + "profiles/" + kind + "/"
	root.add_child(farm)
	farm.set_process(false)
	farm.start_new_game()
	note("已建练习档")
	if give_bugs(session, [[species, 10]]).is_empty():
		fail("代表虫未入场：" + species)
		return
	home(session)
	farm._apply_area()
	farm._sync_view()
	farm.guide.seen["battle_first"] = true
	farm._close_modal()
	process_frame.connect(keep_window)
	keep_window()
	farm.set_process(true)
	await frames(12)
	farm.start_match("practice")
	if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
		fail("练习赛未启动：" + str(farm.message))
		return
	var show = farm.battle_canvas
	note("练习赛已开，等派虫")
	await wait_for(func(): return not show.lots.active(), 6.0)
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	if not await wait_for(func(): return show.phase in ["prefight", "fight"], 4.0):
		fail("未能派虫")
		return
	var arena = session.battle_arena
	note("已派虫，等开打")
	arena._actors[1].auto_grass = false
	for actor in arena._actors: actor.cooldown = 100.0
	await wait_for(func(): return not show.cutscene.active(), 6.0)
	if show.phase == "prefight": await press(KEY_ENTER)
	if not await wait_for(func(): return show.phase == "fight" and show.sim_scale() > 0.0, 8.0):
		fail("开场后未能开打")
		return
	if not show.rigs.has(0) or not show.rigs.has(1):
		fail("斗虫骨架未加载")
		return
	await record_actions(show, arena)


func plate_art_ready() -> bool:
	var paths := PackedStringArray()
	for name in ["name_tag", "medal_base", "medal_frame", "medal_glow", "stamp_down", ReviewPlate.HP_BAR[0], ReviewPlate.EN_BAR[0]]:
		paths.append(ReviewPlate.PLATE_ART + name + ".png")
	for name in DirAccess.get_files_at(ReviewPlate.PLATE_ART):
		if name.begins_with("fam_") and name.ends_with(".png"):
			paths.append(ReviewPlate.PLATE_ART + name)
	for name in (ReviewPlate.STATUS_ICON.values() + ReviewPlate.TACTIC_ICON.values()
			+ ReviewPlate.Icons.ELEMENT_ICON.values() + ["el_none", "level", "heart", "bolt"]):
		paths.append(ReviewPlate.ICON_ART + name + ".png")
	paths.append(ReviewPlate.FX_ART + "status_poison.png")
	var missing := 0
	for path in paths:
		if ReviewPlate.art(path) == null:
			push_error("状态栏贴图未加载：" + path)
			missing += 1
	print("PLATE_MISSING_COUNT %d (%s, %d checked)" % [missing, kind, paths.size()])
	return missing == 0


func record_actions(show, arena) -> void:
	var sp := ReviewLife.Catalog.species_id(species)
	var moves := ReviewLife.battle_skills(ReviewLife.table_skills(sp))
	if moves.is_empty():
		fail("未找到代表虫招表")
		return
	var rival_moves := ReviewLife.battle_skills(["啃咬"])
	var move_scale: float = arena._options.move_scale
	stage_pair(arena, 3.5)
	arena._options.move_scale = 0.0
	show.probe_seconds = 0.0
	report.start = Engine.get_process_frames()
	note("从第 %d 帧开始保留" % report.start)
	await seconds(0.85)
	var before := Vector2(arena._actors[0].position[0], arena._actors[0].position[1])
	arena._actors[0].ai.merge({"intent": "press", "age": 0.0}, true)
	arena._options.move_scale = move_scale
	await seconds(1.35)
	var after := Vector2(arena._actors[0].position[0], arena._actors[0].position[1])
	report.movement = before.distance_to(after)
	if report.movement < 0.1:
		fail("未录到代表虫移动")
		return
	arena._options.move_scale = 0.0
	for skill in moves:
		stage_pair(arena)
		if str(skill.get("special", "")) == "escape":
			var ai: Dictionary = arena._actors[0].ai
			ai.merge({"held": 0.9, "held_by": 1, "held_move": "clamp", "bind": true}, true)
			await seconds(0.25)
		var event := await play_skill(show, arena, 0, skill)
		if event.is_empty():
			fail("未触发招式：" + str(skill.id))
			return
		if str(skill.get("special", "")) == "escape" and not event.sever:
			fail("没有录到断肢脱身")
			return
		report.moves.append(event)
		note("%s → %s（%d 帧）" % [skill.id, event.action, event.frame])
		await seconds(1.15)
	stage_pair(arena)
	# 飞行虫在结束前降至对手打得到的高度，方便复审受击。
	arena._actors[0].ai["swoop"] = 1.0
	var hit := await play_skill(show, arena, 1, rival_moves[0])
	if float(hit.get("damage", 0.0)) <= 0.0 or show._hurt.get(0, 0.0) <= 0.0:
		fail("未录到代表虫受击：" + str(hit))
		return
	report.hit = hit
	await seconds(0.95)
	if not await wait_for(func(): return not show._flip_age.has(0) and arena._actors[0].hp > 0.0, 2.0):
		fail("败退前代表虫没有站稳")
		return
	# 用核心的认输结果触发没倒下的败退。场外整场的认输按钮会直接收起画面。
	if not arena.concede(0).get("ok", false):
		fail("未能触发败退")
		return
	report.retreat = Engine.get_process_frames()
	if not await wait_for(func(): return show.phase == "ending" and show._winner == 1, 1.0):
		fail("未切换到败退演出")
		return
	await seconds(1.75)
	report.end = Engine.get_process_frames()
	var file := FileAccess.open(REVIEW_ROOT + kind + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	note("%s：%d 招、受击、败退，%.2f 秒" % [species, moves.size(), (report.end - report.start) / float(FPS)])
	farm.queue_free()
	await process_frame
	quit(0)


func stage_pair(arena, separation := 0.83) -> void:
	var actors: Array = arena._actors
	var reach: float = minf(Tactics.reach_of(actors[0], actors[1], arena._options), Tactics.reach_of(actors[1], actors[0], arena._options))
	for i in 2:
		var actor: Dictionary = actors[i]
		actor.position = [(i - 0.5) * reach * separation, 0.0]
		actor.heading = 0.0 if i == 0 else PI
		actor.effects.clear()
		actor.ai.merge({"vel": [0.0, 0.0], "stun": 0.0, "flipped": 0.0, "held": 0.0,
			"held_by": -1, "held_move": "", "strike": {}, "saw": true, "playing_dead": 0.0,
			"intent": "stalk", "phase": "", "think": 100.0}, true)


func play_skill(show, arena, side: int, skill: Dictionary) -> Dictionary:
	var actor: Dictionary = arena._actors[side]
	actor.ai.strike = {"skill": skill, "t": Tactics.strike_time(skill)}
	for frame in 2 * FPS:
		await process_frame
		if show.replay.frames.is_empty(): continue
		for event in show.replay.frames.back().events:
			if event.get("attacker", -1) != side or event.get("skill", "") != skill.id: continue
			var act: Dictionary = show._act.get(side, {})
			if act.is_empty(): return {}
			var action := str(act.action)
			return {"id": skill.id, "action": action, "frame": Engine.get_process_frames(),
				"strike_at": ReviewMoves.STRIKE_AT.get(action, 0.0), "miss": event.get("miss", false),
				"damage": event.get("damage", 0.0), "sever": event.has("sever")}
	return {}
