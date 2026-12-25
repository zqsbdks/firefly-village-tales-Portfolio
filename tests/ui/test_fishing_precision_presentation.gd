extends SceneTree
## Renderer fixtures are not economic rewards or invented host gameplay.
## Real-core probes below use the current configured v14 numerical profiles.
const Canvas=preload("res://ui/components/activity_canvas.gd")
const EngineSession=preload("res://core/fishing_session.gd")
const FishConfig=preload("res://runtime/game_fishing.gd")
const ChineseFont=preload("res://assets/ChineseFont.ttc")
var checks=0
var failures=0
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func sample(phase: String="steady") -> Dictionary:
	return {"state":"FIGHT","phase":phase,"depth":.5,"tension":.2,"x":.0,"swim_direction":1,"result":{},"precision":{"enabled":true,"difficulty_stars":5,"skill":"feint","armed":false,"window_id":3,"window_open":phase=="fatigue","window_used":false,"window_remaining":.5 if phase=="fatigue" else 0.0,"window_duration":.5,"next_direction":-1 if phase=="turning" else 1,"event":{}}}
func event(id: int,kind: String="success") -> Dictionary:
	return {"id":id,"kind":kind,"window_id":3,"depth_gain":.1 if kind=="success" else 0.0,"tension_cost":.03 if kind=="success" else .14}
func make_canvas() -> Control:
	var canvas=Canvas.new(); canvas.sound_enabled=false
	var theme=Theme.new(); theme.default_font=ChineseFont; canvas.theme=theme
	root.add_child(canvas); canvas.size=Vector2(300,270); canvas.set_process(false)
	return canvas
func check_phase_geometry(canvas: Control) -> void:
	for width in [240,300,480,1280]:
		canvas.size=Vector2(width,270)
		for phase in ["steady","turning","quick_turn","warning","surge","dive","feint","fatigue"]:
			var input=sample(phase); var before=input.duplicate(true)
			canvas.present("fish",input,false)
			var visual: Dictionary=canvas.fishing_behavior_presentation(); var layout: Dictionary=canvas.fishing_geometry()
			check(input==before and canvas.state==before,"phase projection is deep-copied/read-only "+phase)
			check(visual.heading==input.swim_direction,"actual facing follows swim_direction, not anticipation "+phase)
			var title_size=canvas.get_theme_default_font().get_string_size(canvas.fishing_phase_caption(),HORIZONTAL_ALIGNMENT_LEFT,-1,layout.title_font_size)
			var cue_size=canvas.get_theme_default_font().get_string_size(visual.cue,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
			check(title_size.x<=layout.title_width and cue_size.x<=layout.water.size.x-16,"phase text fits narrow water without status-column overlap "+str(width)+phase)
			check(not canvas.fishing_behavior_text().is_empty(),"HUD receives actual textual behavior "+phase)
			check(canvas.fishing_revealed_visual().is_empty() and canvas.fishing_identity_text()=="未辨认的鱼","every live skill stays anonymous "+phase)
			canvas.queue_redraw(); await process_frame
	var feint=sample("feint"); canvas.present("fish",feint,false); var false_rest: Dictionary=canvas.fishing_behavior_presentation()
	var fatigue=sample("fatigue"); canvas.present("fish",fatigue,false); var true_rest: Dictionary=canvas.fishing_behavior_presentation()
	check(false_rest.feint and not false_rest.fatigue and true_rest.fatigue and not true_rest.feint,"false rest and actual fatigue have distinct authoritative categories")
	check(false_rest.tail_speed>true_rest.tail_speed and false_rest.tail_amplitude>true_rest.tail_amplitude and false_rest.tail_bias!=true_rest.tail_bias,"false rest keeps tense fast tremor while true fatigue visibly slows/droops")
	check(false_rest.cue!=true_rest.cue and false_rest.caption!=true_rest.caption and false_rest.accent!=true_rest.accent,"not color-only: true and false windows have different text and pose")
	check(not str(false_rest.caption).contains("疲惫") and not str(false_rest.cue).contains("精准"),"false rest never claims a precision opportunity")
	check(canvas.fishing_behavior_text().contains("先松") and canvas.fishing_behavior_text().contains("0.5秒"),"unarmed true fatigue explicitly requests release and shows real remaining time")
	fatigue.precision.armed=true; canvas.present("fish",fatigue,false)
	check(canvas.fishing_behavior_text().contains("双键精准"),"armed actual window explicitly invites precise dual press")
	fatigue.precision.window_used=true; canvas.present("fish",fatigue,false)
	check(canvas.fishing_behavior_text().contains("已使用") and not canvas.fishing_behavior_text().contains("现在双键"),"consumed window does not invite duplicate bonus")
	fatigue.precision.window_open=false; fatigue.precision.window_used=false; canvas.present("fish",fatigue,false)
	check(not canvas.fishing_behavior_text().contains("剩余") and not canvas.fishing_behavior_text().contains("现在双键"),"closed projection does not fabricate a timer or opportunity")
	var ending=sample("fatigue"); ending.precision.window_remaining=.01; canvas.present("fish",ending,false)
	check(canvas.fishing_behavior_text().contains("<0.1秒") and not canvas.fishing_behavior_text().contains("剩余0.0秒"),"still-open final ticks do not misleadingly display an expired zero-second window")
	var diving=sample("warning"); diving.precision.skill="dive"; canvas.present("fish",diving,false)
	check(canvas.fishing_behavior_text().contains("下潜") and not canvas.fishing_behavior_text().contains("要冲了"),"actual dive warning is not mislabeled as a surge")
	for stage in ["turning","quick_turn"]:
		var zigzag=sample(stage); zigzag.precision.skill="zigzag"; canvas.present("fish",zigzag,false)
		check(canvas.fishing_behavior_text().contains("连续变向") and canvas.fishing_behavior_presentation().heading==zigzag.swim_direction,"zigzag is explicitly readable without changing current facing "+stage)
	var turn=sample("turning"); canvas.present("fish",turn,false); var preview: Dictionary=canvas.fishing_behavior_presentation()
	check(preview.heading==1 and preview.preview_direction==-1 and preview.cue.contains("将向左"),"tail-coil predicts left but retains actual right facing")
	turn.phase="quick_turn"; turn.swim_direction=-1; canvas.present("fish",turn,false)
	check(canvas.fishing_behavior_presentation().heading==-1,"fish flips only after core changes actual direction")
	var legacy=sample(); legacy.erase("precision"); canvas.set_fishing_input(true,true); canvas.present("fish",legacy,false)
	check(canvas.fishing_behavior_text().contains("松线"),"legacy no-precision snapshots preserve old dual-release feedback")
	check(canvas.fishing_feedback()=="松线 · 张力下降","legacy direct input feedback still reports dual-key release")
	canvas.present("fish",sample(),false)
	check(canvas.fishing_feedback().contains("双键按住") and canvas.fishing_feedback().contains("松开再触发") and not canvas.fishing_feedback().contains("张力下降"),"new precision direct feedback describes held dual keys without claiming legacy slack")
func check_events(canvas: Control) -> void:
	var input=sample("fatigue"); input.precision.event=event(1)
	canvas.present("fish",input,false)
	await process_frame
	check(canvas.precision_event_count==1 and canvas.precision_feedback_text().contains("成功") and canvas.precision_feedback_text().contains("减少10%") and canvas.precision_feedback_text().contains("+3%"),"success flash uses actual committed core event amounts")
	var before=canvas.precision_feedback_snapshot(); canvas.present("fish",input,false)
	check(canvas.precision_feedback_snapshot()==before,"same event snapshot does not reset duration or duplicate feedback")
	input.precision.event.depth_gain=.7
	check(canvas.precision_feedback_snapshot().event.depth_gain==.1,"event metadata is copied, not retained by reference")
	canvas.present("fish",sample("fatigue"),true); canvas._process(.1)
	check(canvas.precision_feedback_snapshot()==before,"pause freezes feedback lifetime without replay")
	canvas.present("fish",sample("fatigue"),false); canvas._process(.1)
	check(canvas.precision_feedback_snapshot().remaining<before.remaining,"unpaused cosmetic time advances independently of mechanics")
	for i in 10: canvas._process(.1)
	check(canvas.precision_feedback_text().is_empty(),"transient feedback expires with bounded lifetime")
	input.precision.event=event(1); canvas.present("fish",input,false)
	check(canvas.precision_feedback_text().is_empty() and canvas.precision_event_count==1,"expired event never replays on unchanged old snapshot")
	input.precision.event=event(2,"miss"); canvas.present("fish",input,false)
	await process_frame
	check(canvas.precision_event_count==2 and canvas.precision_feedback_text().contains("时机未对") and canvas.precision_feedback_text().contains("+14%"),"real miss displays actual tension cost without false reward")
	var miss=canvas.precision_feedback_snapshot(); input.precision.event=event(1); canvas.present("fish",input,false)
	check(canvas.precision_feedback_snapshot()==miss,"outdated lower event ID cannot replace later feedback")
	for invalid in [{},null,{"id":true},{"id":3,"kind":"invented","window_id":3,"depth_gain":.1,"tension_cost":.1},{"id":3,"kind":"success","window_id":3,"depth_gain":"one","tension_cost":.1},{"id":3,"kind":"success","window_id":3,"depth_gain":INF,"tension_cost":.1}]:
		input.precision.event=invalid; canvas.present("fish",input,false)
		check(canvas.precision_feedback_snapshot()==miss,"malformed event metadata is ignored without an engine exception")
	var history=make_canvas(); input.precision.event=event(5); input.state="TERMINAL"; input.result={"caught":true}
	history.mark_precision_event_seen(input); history.present("fish",input,false)
	check(history.precision_feedback_text().is_empty() and history.precision_event_count==0,"reopened history retires existing event silently")
	input.precision.event=event(6); history.present("fish",input,false)
	check(history.precision_event_count==1,"retirement watermark does not block a genuinely newer event")
	history.queue_free()
func real_core_probe(style: String,difficulty: int,finish_with_precision: bool) -> Dictionary:
	var config: Dictionary=FishConfig.configuration().profiles[style].engine_config.duplicate(true)
	config.precision=FishConfig.precision_profile(difficulty,style)
	var engine=EngineSession.new(); check(engine.configure(config,123,"pure-presentation-real-core").is_empty(),"current host numerical profile configures actual core")
	for i in 2000:
		if engine.snapshot().state=="BITE": break
		engine.advance(.01)
	check(engine.pull_hook(),"real core hook reaches combat")
	var seen={}; var canvas=make_canvas(); var got_event=false
	for i in 2200:
		var snapshot: Dictionary=engine.snapshot(); seen[snapshot.phase]=true
		canvas.present("fish",snapshot,false)
		check(canvas.state==snapshot and canvas.fishing_behavior_presentation().heading==snapshot.swim_direction,"actual core phase passes through without changing motion")
		if snapshot.state=="TERMINAL": break
		if snapshot.phase=="fatigue" and not got_event:
			engine.advance(.01,false,false); canvas.present("fish",engine.snapshot(),false)
			engine.advance(.01,true,true); canvas.present("fish",engine.snapshot(),false); got_event=true
			check(canvas.precision_event_count==1 and canvas.precision_feedback_text().contains("成功"),"actual fatigue dual-press event drives one visual success")
			if not finish_with_precision: break
		else:
			engine.advance(.01,finish_with_precision and snapshot.swim_direction>=0,finish_with_precision and snapshot.swim_direction<0)
	var terminal=engine.snapshot()
	if finish_with_precision:
		check(terminal.state=="TERMINAL" and terminal.result.caught and got_event,"real configured fight can end on actual precision burst")
		var feedback=canvas.precision_feedback_snapshot(); canvas.present("fish",terminal,false)
		check(canvas.precision_feedback_snapshot()==feedback and feedback.count==1,"retained canvas preserves final burst event through terminal presentation")
	check(canvas.audio_cues.cue_count==0,"no precision sound cues were added")
	canvas.queue_free(); return seen
func run() -> void:
	root.size=Vector2i(1280,720); var canvas=make_canvas(); await process_frame
	await check_phase_geometry(canvas); await check_events(canvas)
	var feint=real_core_probe("cunning",5,false)
	check(feint.has("feint") and feint.has("warning") and feint.has("surge") and feint.has("fatigue"),"current five-skill profile visibly progresses false rest→warning→real rush→true fatigue")
	var turn=real_core_probe("endurance",1,true)
	check(turn.has("turning") and turn.has("quick_turn") and turn.has("fatigue"),"actual one-skill profile has telegraphed turn followed by fatigue")
	canvas.queue_free(); await process_frame; await process_frame
	print("FISHING_PRECISION_PRESENTATION %d checks, %d failures"%[checks,failures]); quit(1 if failures else 0)
