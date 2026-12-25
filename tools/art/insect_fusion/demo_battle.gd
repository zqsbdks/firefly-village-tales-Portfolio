extends SceneTree
## Godot --path . --script res://tools/art/insect_fusion/demo_battle.gd -- 076 028 42 017
const Demo = preload("res://runtime/insect_fusion_demo.gd")
const Show = preload("res://ui/battle/battle_show.gd")
const Rig = preload("res://ui/components/insect_rig.gd")
const Loc = preload("res://runtime/localization.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")
const FPS := 30
const CLIP_SECONDS := 44
var show: Show
var caption := Label.new()
var moves := {}
var captions: Array[String] = []
var rig_id := ""
var frames := 0

func _initialize() -> void:
	create_timer(300.0, true, false, true).timeout.connect(func(): quit(124))
	run.call_deferred()

func fail(message: String) -> void:
	printerr(message)
	quit(1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4 or not args[2].is_valid_int():
		fail("Expected parent A, parent B, seed, opponent [--v2] [--clip]")
		return
	var seed_value := int(args[2])
	var data := Demo.replay_v2(args[0],args[1],seed_value) if args.has("--v2") else Demo.assemble(args[0],args[1],seed_value)
	if data.has("error"):
		fail(str(data.error))
		return
	var opponent: String = args[3]
	if opponent.length() == 3: opponent = "insect_v3_" + opponent
	var fight_seed := seed_value
	for arg in args:
		if arg.begins_with("--fight-seed="): fight_seed = int(arg.get_slice("=", 1))
	var match_data := Demo.matchup(data, opponent, fight_seed)
	if not match_data.has("arena"):
		fail(str(match_data))
		return
	var plan: Dictionary = data.plan
	var arena: Demo.Arena = match_data.arena
	var clip := args.has("--clip")
	if clip: root.position = Vector2i(-5000, -3000)
	root.size = Vector2i(1280, 720)
	show = Show.new()
	root.add_child(show)
	show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show.set_venue("hall", "")
	var parents := []
	for p in plan.parents: parents.append(BattleText.insect(Demo.Life.metadata(p.id).name))
	var name_text := Loc.t("battle.demo.pair", {"a": parents[0], "b": parents[1]})
	rig_id = "fusion://%s/%s/%s" % [args[0], args[1], seed_value]
	Rig.memory_layouts[rig_id] = data.layout
	var other_name: String = Demo.Life.metadata(opponent).name
	show.set_content_visuals({"names": {"fusion": name_text, "ordinary": other_name},
		"rigs": {"fusion": rig_id, "ordinary": "res://assets/items/insect_parts_v3/%s_rig.json" % opponent},
		"levels": {"fusion": 1, "ordinary": 1}})
	show.arena_radius = match_data.options.radius
	show.melee_range = match_data.options.melee_range
	# 录像按完整对局的真实时长选播放速度；同种子的竞技场重新从第零步开打。
	if clip:
		var timing := Demo.matchup(data, opponent, fight_seed)
		var timed: Demo.Arena = timing.arena
		while timed.snapshot().result.is_empty():
			timed.advance(0.5)
		show.time_scale = clampf(float(timed.snapshot().ticks) * Demo.Arena.STEP / 29.0, 0.5, 8.0)
	captions.append(Loc.t("battle.demo.info", {"name": name_text, "elements": "＋".join(plan.elements),
		"flight": Loc.t("battle.demo.fly" if plan.can_fly else "battle.demo.ground"), "passive": plan.passive}))
	if data.plan.version == 3 and plan.can_fly and not Demo.engine.atlas[plan.parents[plan.body].id].insect:
		captions.append(Loc.t("battle.demo.borrowed_wings", {"pairs": data.layout.legs.size()}))
	elif not plan.excluded.is_empty():
		var rejected: String = "举重" if plan.excluded.has("举重") else plan.excluded.keys()[0]
		captions.append(Loc.t("battle.demo.no_move", {"move": BattleText.skill(rejected), "organ": "／".join(plan.excluded[rejected][0])}))
	var overlay := CanvasLayer.new()
	overlay.layer = 50
	root.add_child(overlay)
	overlay.add_child(caption)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size", 17)
	caption.add_theme_color_override("font_color", Color("fff5da"))
	caption.add_theme_color_override("font_outline_color", Color("201912"))
	caption.add_theme_constant_override("outline_size", 6)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.size.x = 480
	caption.position = Vector2(400, 8)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.12, 0.085, 0.055, 0.78)
	panel.set_corner_radius_all(7)
	panel.content_margin_top = 4
	panel.content_margin_bottom = 4
	caption.add_theme_stylebox_override("normal", panel)
	update_caption()
	print("FUSION_PLAN ", JSON.stringify(plan))
	show.present("battle", arena.snapshot(), false)
	while true:
		await process_frame
		frames += 1
		caption.position = Vector2(16, 18) if show.cutscene.active() else Vector2((root.size.x - caption.size.x) / 2.0, 8)
		var delta := 1.0 / FPS if clip else minf(root.get_process_delta_time(), 0.1)
		var res := arena.advance(delta * show.time_scale * show.sim_scale())
		for event in res.get("events", []):
			var id := str(event.get("skill", ""))
			if int(event.get("attacker", -1)) == 0 and id in plan.allowed and id in plan.skills and not moves.has(id):
				moves[id] = frames
				update_caption()
				print("FUSION_CAST ", id, " frame=", frames)
		show.present("battle", arena.snapshot(), false, res.get("events", []))
		if clip and frames >= FPS * CLIP_SECONDS: break
		if not clip and show.phase == "report": break
	print("FUSION_END ", JSON.stringify({"frames": frames, "moves": moves, "ticks": arena.snapshot().ticks,
		"phase": show.phase, "result": arena.snapshot().result, "seed": fight_seed, "speed": show.time_scale}))
	# Let the audio mixer release its playback objects before Movie Maker closes the WAV stream.
	show.set_process(false)
	var sound := root.get_node_or_null("Audio")
	if sound:
		sound.stop_all()
		for drain_frame in 4: await process_frame
	Rig.memory_layouts.erase(rig_id)
	quit(1 if clip and moves.size() < 2 else 0)

func update_caption() -> void:
	var names := []
	for id in moves: names.append(BattleText.skill(id))
	var line := Loc.t("battle.demo.moves", {"moves": "　·　".join(names) if names else Loc.t("battle.demo.wait")})
	caption.text = "\n".join(captions) + "\n" + line
