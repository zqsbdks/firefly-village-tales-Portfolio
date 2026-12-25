extends "res://tools/qa/fusion5/balance.gd"
## 使用与平衡模拟相同的融合虫和正式斗盆。Movie Maker 以固定 20 帧录制。
const Show = preload("res://ui/battle/battle_show.gd")
const Rig = preload("res://ui/components/insect_rig.gd")
const Loc = preload("res://runtime/localization.gd")

func _initialize() -> void:
	record.call_deferred()

func record() -> void:
	root.size = Vector2i(1280,720)
	var show := Show.new()
	root.add_child(show)
	show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show.set_venue("hall","")
	var engine := Life.fusion_engine()
	var samples := [specimen("insect_v3_036","insect_v3_017",8),specimen("insect_v3_088","insect_v3_001",4)]
	var names := {}
	var rigs := {}
	var subtitles := []
	for i in samples.size():
		var data: Dictionary = samples[i]
		var plan: Dictionary = data.plan
		var key := "fusion_%d"%i
		data.actor.id=key
		var parts := PackedStringArray()
		for p in plan.parents: parts.append(engine.atlas[p.id].name)
		names[key]=" × ".join(parts)
		rigs[key]="fusion://flight5/"+key
		Rig.memory_layouts[rigs[key]]=engine.restore(plan,true).layout
		subtitles.append(names[key]+" · "+Loc.t("ui.insect_detail.flight_"+plan.flight_tier))
		print("参赛 ",names[key]," ",plan.flight_tier," ",data.actor.passive)
	if samples[0].plan.flight_tier == samples[1].plan.flight_tier:
		quit(1)
		return
	var options := Session.Config.battle_options()
	var arena := Arena.new()
	if not arena.configure(samples[0].actor,samples[1].actor,options,36).ok:
		quit(1)
		return
	show.set_content_visuals({"names":names,"rigs":rigs,"levels":{"fusion_0":LEVEL,"fusion_1":LEVEL}})
	show.arena_radius=options.radius
	show.melee_range=options.melee_range
	show.present("battle",arena.snapshot(),false)
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var caption := Label.new()
	overlay.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font",load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size",22)
	caption.add_theme_constant_override("outline_size",6)
	caption.text="     对     ".join(subtitles)
	var finished := 0
	var flights := 0
	for frame in 1600:
		await process_frame
		var step := arena.advance(0.05*2.0*show.sim_scale())
		for event in step.events:
			if event.get("flight",false): flights += 1
		show.present("battle",arena.snapshot(),false,step.events)
		if not step.result.is_empty():
			finished += 1
			if finished >= 40:
				print("录像完成 帧=",frame+1," 胜方=",step.result.winner," 斗盆秒=",step.result.seconds," 飞起脱离=",flights)
				break
	show.set_process(false)
	var sound := root.get_node_or_null("Audio")
	if sound: sound.stop_all()
	for i in 4: await process_frame
	for key in rigs.values(): Rig.memory_layouts.erase(key)
	quit(0 if finished>=40 else 1)
