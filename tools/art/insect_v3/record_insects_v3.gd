extends SceneTree
## 第三版虫子换进游戏后的录像（2026-11-11，虫子会话）：开新档，在农场网捉、去林子翻石块和拨草丛捉几种新虫，看虫箱和图鉴，
## 再用第三版手工骨架打两场真实对局（斗虫核心和战术 AI 是游戏里的；为了视频短一些，伤害调高、两倍速，同 record_battle_show.gd）。
## 录像（带声音）：Godot_console --path . --write-movie <输出.avi> --fixed-fps 30 --resolution 1280x720 --position -6000,-6000 --script res://tools/art/insect_v3/record_insects_v3.gd
## 再用 tools/art/battle_show_video.py mp4 <输入.avi> <输出.mp4> 转 MP4。只录不改玩法。

const Show = preload("res://ui/battle/battle_show.gd")
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const FPS := 30.0
const BATTLES := [["hall", "", "长戟大兜虫", "鹿角锹甲"], ["spar", "river", "兰花螳螂", "骆驼蜘蛛"]]
var farm
var show: Show
var caption: Label
var layer: CanvasLayer


func _initialize() -> void:
	call_deferred("run")


func wait(seconds: float) -> void:
	for k in int(seconds * FPS):
		if farm != null and is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false
		await process_frame


func say(text: String) -> void:
	caption.text = text
	print("RECORD ", text)


func _go(area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = farm.session.player_position
	farm._sync_view()
	farm._update_camera()


func _give(items: Array) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for pair in items: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var ledger = farm.session._ledger()
	ledger.load_json(JSON.stringify(doc))
	farm.session.ledger = ledger
	farm._sync_view()


func run() -> void:
	root.size = Vector2i(1280, 720)
	if root.get_node_or_null("Audio") == null:
		var audio = load("res://ui/audio/audio_manager.gd").new(); audio.name = "Audio"; root.add_child(audio)
	layer = CanvasLayer.new(); layer.layer = 128; root.add_child(layer) # 压在游戏界面上面
	caption = Label.new()
	caption.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color("fff6dc"))
	caption.add_theme_color_override("font_outline_color", Color("2a1a10")); caption.add_theme_constant_override("outline_size", 8)
	caption.position = Vector2(24, 96); layer.add_child(caption)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_insects_v3/"
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	_give([["net", 1]])
	farm.view_zoom = farm.MAX_ZOOM # 农场那段拉近镜头，地图上的虫看得清
	await catch_on_farm()
	farm.view_zoom = farm.DEFAULT_ZOOM
	await search("stone", "stones", "翻石块")
	await search("bush", "bushes", "拨草丛")
	say("虫箱：新捉的虫")
	farm.show_insects()
	await wait(3.0)
	farm._close_modal()
	farm.show_menu("codex")
	farm._book_codex_kind("insect")
	var got: Array = farm.state.get("progression", {}).get("catalog", []).filter(func(e): return str(e.get("category", "")) != "fish")
	if not got.is_empty(): farm._book_pick("codex", str(got[0].id))
	say("图鉴：第三版 100 种虫（捉到的才亮）")
	await wait(3.5)
	farm._close_modal()
	farm.queue_free(); farm = null
	await process_frame
	for b in BATTLES: await real_battle(b[0], b[1], b[2], b[3])
	print("RECORD 完")
	quit(0)


## 农场捕虫点：今天有虫的点，走到旁边挥网（虫的地图小图是第三版整只图缩的）。
func catch_on_farm() -> void:
	var n := 0
	for p in farm.state.get("capture_points", []):
		if n >= 2 or p.area != "farm" or str(p.species) == "" or not p.available: continue
		_go("farm", Vector2(p.position[0], p.position[1]) + Vector2(26, 4))
		say("农场捕虫点：%s（镜头拉近）" % p.species_name)
		await wait(1.8)
		farm._capture_bug(str(p.id))
		await wait(1.5)
		n += 1


## 林子里翻石块、拨草丛：找今天藏着虫的那处，进近景慢慢挪开，露出来再点它。
func search(kind: String, field: String, label: String) -> void:
	var d = farm.session._domains(farm.session._snapshot())
	var day := int(farm.session.view().day)
	var area_of := func(id: String) -> String: return Map.stone_area(id) if kind == "stone" else Map.bush_area(id)
	for spot in farm.state.get(field, []):
		if not spot.get("available", true): continue
		var species: String = farm.session._found_species(kind, area_of.call(str(spot.id)), day, str(spot.id), d)
		if species == "": continue
		_go(str(spot.area), Vector2(float(spot.x), float(spot.y)) + Vector2(0, 10))
		say("%s：%s" % [label, load("res://runtime/clear_world.gd").area_name(str(spot.area))])
		await wait(1.5)
		farm.investigate(kind, str(spot.id))
		var view = farm.investigate_view
		await wait(0.6)
		for step in 600:
			if not is_instance_valid(view) or view.state != "covering": break
			var c: Vector2 = view._center()
			if kind == "stone": view._drag(c + view.stone_offset, Vector2(3, -1))
			else:
				for clump in view.clumps:
					if clump.offset.length() < 60.0:
						view._drag(c + clump.base + clump.offset, Vector2(3, 0))
						break
			await process_frame
		if is_instance_valid(view) and view.state == "revealed":
			say("%s：露出一只%s" % [label, view.insect_name])
			await wait(1.2)
			view._catch()
			await wait(2.0)
		if is_instance_valid(view): view._close()
		await wait(0.5)
		return


func real_battle(venue: String, ground: String, mine: String, theirs: String) -> void:
	var s = Session.new()
	var me: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(mine), 7, "showcase", "showcase|" + mine)
	var them: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(theirs), 7, "showcase", "showcase|" + theirs)
	if me.is_empty() or them.is_empty():
		push_error("生成对手失败 " + mine + " " + theirs); return
	me.actor.id = "mine"; them.actor.id = "theirs"
	var opts: Dictionary = s.Config.arena().duplicate(true)
	opts["hp_scale"] = 2.0 ## 演示用：伤害翻倍，打得快一些（不是游戏数值）
	var arena = s.Arena.new()
	var ok: Dictionary = arena.configure(me.actor, them.actor, opts, hash(venue) % 1000 + 7)
	if not ok.get("ok", false):
		push_error("对局配置失败 " + str(ok)); return
	if show != null: show.queue_free()
	show = Show.new()
	show.size = Vector2(1280, 720)
	root.add_child(show)
	root.move_child(show, 0)
	show.set_venue(venue, ground)
	var rig := func(name: String) -> String:
		return "res://" + str(s.Config.Catalog.doc().items.get(s.InsectLife.Catalog.species_id(name), {}).get("rig", ""))
	show.set_content_visuals({"names": {"mine": mine, "theirs": theirs}, "rigs": {"mine": rig.call(mine), "theirs": rig.call(theirs)}})
	show.arena_radius = float(opts.get("radius", 10.0)); show.melee_range = float(opts.get("melee_range", 1.0))
	show.time_scale = 2.0
	show.set_roster([{"name": mine, "hp": 1.0}], 0)
	caption.position = Vector2(24, 664) # 对局时放底下，别压住双方血条
	say("斗虫：%s 对 %s（演示：伤害调高、两倍速）" % [mine, theirs])
	for k in int(20 * FPS):
		var res: Dictionary = arena.advance(1.0 / FPS * show.time_scale * show.sim_scale())
		show.present("battle", arena.snapshot(), false, res.get("events", []))
		await process_frame
		if show.phase == "report": break
	await wait(2.5)
