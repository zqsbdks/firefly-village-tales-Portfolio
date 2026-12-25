extends SceneTree
const Arena=preload("res://core/battle_arena.gd")
const Feedback=preload("res://ui/components/battle_feedback.gd")
const Canvas=preload("res://ui/components/activity_canvas.gd")
var checks:=0
var failures:=0
var max_audio_drain_msec:=0
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func arena(seed_value: int=42):
	var stats={"血量":40,"攻击":12,"防御":10,"速度":0,"敏捷":30,"耐久":10}
	var left={"id":"my_ladybug","element":"甲","stats":stats,"affection":1000,"passive":"none","skills":[]}
	var right={"id":"practice_rival","element":"甲","stats":stats.duplicate(true),"affection":0,"passive":"hard_shell","skills":[]}
	var options={"radius":10.0,"melee_range":1.0,"move_scale":0.1,"turn_scale":0.1,"left_position":[-.4,0.0],"right_position":[.4,0.0],"left_heading":0.0,"right_heading":0.0}
	var value=Arena.new()
	check(value.configure(left,right,options,seed_value).ok,"real hard-shell arena fixture")
	return value
func run_feedback(step: float) -> Dictionary:
	var fight=arena()
	var feedback=Feedback.new()
	var original_events: Array=[]
	for i in 10000:
		var update=fight.advance(step)
		original_events.append_array(update.events)
		feedback.consume(update.events,fight.snapshot())
		if not update.result.is_empty(): break
	return {"feedback":feedback.snapshot(),"state":fight.snapshot(),"events":original_events}
func make_canvas() -> Control:
	var value=Canvas.new(); root.add_child(value)
	value.size=Vector2(700,270); value.set_process(false)
	var theme=Theme.new(); theme.default_font=load("res://assets/ChineseFont.ttc"); value.theme=theme
	return value
func audio_resource_refs(canvases: Array) -> Array:
	# Weak references observe real generated resources without keeping them alive.
	# Keep strong temporary references inside this short helper, not across await.
	var refs: Array=[]
	for canvas in canvases:
		for stream in canvas.audio_cues._streams.values(): refs.append(weakref(stream))
		for voice in canvas.audio_cues._voices:
			if voice.playing:
				var playback=voice.get_stream_playback()
				if playback!=null: refs.append(weakref(playback))
	return refs
func audio_resources_freed(refs: Array) -> bool:
	# Return a bool before awaiting, so a coroutine never holds the temporary
	# strong reference returned by WeakRef.get_ref() while waiting for release.
	for ref in refs:
		if ref.get_ref()!=null: return false
	return true
func audio_resource_types(refs: Array) -> Array[String]:
	var types: Array[String]=[]
	for ref in refs:
		var resource=ref.get_ref()
		if resource!=null: types.append(resource.get_class())
	return types
func close_and_drain_audio(canvases: Array, label: String) -> void:
	var refs=audio_resource_refs(canvases)
	check(not refs.is_empty(),label+" observes actual WAV/playback resources")
	var started=Time.get_ticks_msec()
	for canvas in canvases: canvas.queue_free()
	await process_frame
	# Wait for observed AudioServer release, not a fixed sleep. A resource still
	# alive at the bounded deadline FAILS; no production/game timing is changed.
	while not audio_resources_freed(refs) and Time.get_ticks_msec()-started<2000:
		await create_timer(.01).timeout
	max_audio_drain_msec=maxi(max_audio_drain_msec,Time.get_ticks_msec()-started)
	var nodes_freed=true
	for canvas in canvases:
		if is_instance_valid(canvas): nodes_freed=false
	check(nodes_freed,label+" removes all real canvas nodes")
	check(audio_resources_freed(refs),label+" releases every captured WAV/playback weak reference within2000ms; remaining types="+str(audio_resource_types(refs)))

func run() -> void:
	root.size=Vector2i(1280,720)
	var normal=run_feedback(.1)
	var split=run_feedback(.01)
	var skipped=run_feedback(60.0)
	check(not normal.state.result.is_empty(),"real fixture reaches knockout")
	check(normal.state.actors==split.state.actors and normal.state.actors==skipped.state.actors and normal.state.result==split.state.result and normal.state.result==skipped.state.result and normal.state.ticks==split.state.ticks and normal.state.ticks==skipped.state.ticks,"presentation chunking never changes real actor/result state")
	for candidate in [split,skipped]:
		check(candidate.feedback.event_count==normal.feedback.event_count,"all real events counted across normal/split/skip")
		check(candidate.feedback.mitigation_totals_by_target==normal.feedback.mitigation_totals_by_target,"exact mitigation totals invariant across batch size")
		check(candidate.feedback.recent_events==normal.feedback.recent_events,"last real event log invariant across batch size")
	var all_events: Array=normal.events
	var combined: Dictionary={}
	var exact_sum=0.0
	for event in all_events:
		exact_sum+=float(event.mitigation.prevented_damage)
		if event.get("critical",false) and event.get("back",false): combined=event.duplicate(true)
	check(not combined.is_empty(),"actual core event has critical plus back plus hard-shell together")
	check(normal.feedback.mitigation_totals_by_target["1"].hits==all_events.size(),"hard shell counts only actual target hits")
	check(is_equal_approx(normal.feedback.mitigation_totals_by_target["1"].prevented_damage,exact_sum),"computed prevention summed without display rounding")
	var text=Feedback.event_text(combined)
	check(text.contains("暴击") and text.contains("背击") and text.contains("硬壳") and text.contains("物理减伤15%"),"all three effects coexist in log")
	check(text.contains("计算减伤") and not text.contains("保住") and not text.contains("实际HP"),"mitigation is computed damage reduction, not claimed HP saved")
	var canvas=make_canvas()
	var labels=canvas.impact_labels(combined)
	check(labels[0].contains("暴击") and labels[0].contains("背击") and labels[1].contains("硬壳"),"floating impact does not let critical erase back or shell")
	var before_events=all_events.duplicate(true)
	canvas.present("battle",normal.state,false,all_events)
	check(all_events==before_events,"renderer leaves original event dictionaries untouched")
	check(canvas.feedback_snapshot().event_count==all_events.size(),"final batch is consumed even when result already terminal")
	check(canvas.recent_events[0]==Feedback.event_text(all_events.back()),"final real hit persists at top of log")
	check(canvas.battle_feedback.last_event==all_events.back(),"terminal card retains final real event")
	check(canvas.audio_cues.cue_count<=2,"terminal skip batch plays one prioritized hit cue plus result cue at most")
	var accepted=canvas.feedback_snapshot()
	var sounds=canvas.audio_cues.cue_count
	var flash_count=canvas.flashes.size()
	canvas.present("battle",normal.state,false,all_events)
	check(canvas.feedback_snapshot()==accepted and canvas.audio_cues.cue_count==sounds and canvas.flashes.size()==flash_count,"raw core batch replay does not duplicate totals, logs, flashes or audio")
	for i in 20: canvas._process(.1)
	check(canvas.flashes.is_empty() and canvas.battle_feedback.last_event==all_events.back(),"final event remains readable after transient flash lifetime")
	var reopened=make_canvas()
	check(reopened.restore_feedback(canvas.feedback_snapshot()),"restore result feedback snapshot")
	reopened.present("battle",normal.state,false,all_events)
	check(reopened.recent_events==canvas.recent_events and reopened.feedback_snapshot().mitigation_totals_by_target==canvas.feedback_snapshot().mitigation_totals_by_target,"reopened result restores exact persistent log and totals")
	check(reopened.flashes.is_empty() and reopened.audio_cues.cue_count==0 and reopened._result_seen,"static reopen does not replay hits or result sound")
	var before_invalid=reopened.feedback_snapshot()
	var invalid=before_invalid.duplicate(true); invalid.mitigation_totals_by_target["1"].prevented_damage+=1
	check(not reopened.restore_feedback(invalid) and reopened.feedback_snapshot()==before_invalid,"malformed restore is rejected without replacing current feedback")
	# A large accelerated batch is presentation-bounded, not silently under-counted.
	var stress=make_canvas()
	var large: Array=[]
	var expected_total=0.0
	for i in 10000:
		var event=combined.duplicate(true)
		event.presentation_id="battle:stress:%d" % (i+1)
		large.append(event); expected_total+=float(event.mitigation.prevented_damage)
	var stress_state=normal.state.duplicate(true)
	stress_state.result={}; stress_state.actors[0].attacks=10000; stress_state.ticks=6000
	stress.present("battle",stress_state,false,large)
	var large_feedback=stress.feedback_snapshot()
	check(large_feedback.event_count==10000 and large_feedback.mitigation_totals_by_target["1"].hits==10000,"skip batch accounts for every mitigation event")
	check(is_equal_approx(large_feedback.mitigation_totals_by_target["1"].prevented_damage,expected_total),"bounded display retains full exact skip total")
	check(stress.flashes.size()<=Feedback.MAX_FLASHES and stress.recent_events.size()<=Feedback.MAX_LOG,"skip flash and log queues bounded")
	check(stress.audio_cues.cue_count==1 and stress.audio_cues.last_cue=="critical","skip selects one highest-priority cue")
	check(large_feedback.last_sequence==10000 and large_feedback.id_scope=="battle:stress","identity high-water mark uses bounded storage")
	stress.present("battle",stress_state,false,large)
	check(stress.feedback_snapshot()==large_feedback and stress.audio_cues.cue_count==1,"same tagged skip replay is inert")
	var old_fragment=[large[0].duplicate(true),large[1].duplicate(true)]
	stress.present("battle",stress_state,false,old_fragment)
	check(stress.feedback_snapshot()==large_feedback,"older tagged subset replay is inert")
	var next_event=combined.duplicate(true); next_event.presentation_id="battle:stress:10001"
	stress_state.actors[0].attacks=10001
	stress.present("battle",stress_state,false,[next_event,next_event])
	check(stress.feedback_snapshot().event_count==10001 and stress.feedback_snapshot().seen_attack_counts[0]==10001,"duplicate ID inside batch counted once without inflating fallback counter")
	var later=combined.duplicate(true); later.presentation_id="battle:stress:10003"
	var earlier=combined.duplicate(true); earlier.presentation_id="battle:stress:10002"
	stress_state.actors[0].attacks=10003
	stress.present("battle",stress_state,false,[later,earlier])
	check(stress.feedback_snapshot().event_count==10003,"unique out-of-order IDs within batch accepted exactly once")
	var foreign=combined.duplicate(true); foreign.presentation_id="battle:foreign:10004"
	var count_before=stress.feedback_snapshot().event_count
	stress.present("battle",stress_state,false,[foreign])
	check(stress.feedback_snapshot().event_count==count_before,"foreign battle scope cannot contaminate feedback")
	var muted=make_canvas(); muted.set_sound_enabled(false)
	muted.present("battle",stress_state,false,[combined])
	check(muted.audio_cues.cue_count==0,"muted feedback retains accounting without sounds")
	var animation_before=stress.animation_time
	stress.present("battle",stress_state,true,[]); stress._process(.1)
	check(stress.animation_time==animation_before,"pause freezes feedback motion")
	# Unsupported or malformed mitigation must never be displayed as hard-shell proof.
	for change in ["magic","other_passive","wrong_factor","wrong_delta","negative","nonfinite"]:
		var event=combined.duplicate(true)
		match change:
			"magic": event.kind="magic"
			"other_passive": event.mitigation.passive="scale_wings"
			"wrong_factor": event.mitigation.multiplier=.8
			"wrong_delta": event.mitigation.prevented_damage+=1
			"negative": event.mitigation.prevented_damage=-1
			"nonfinite": event.mitigation.damage_before=NAN
		check(Feedback.mitigation_for(event).is_empty() and not Feedback.event_text(event).contains("硬壳"),"no invented mitigation claim: "+change)
	var fresh=Feedback.new()
	check(fresh.snapshot().event_count==0 and fresh.summary_lines().is_empty(),"new fight starts with no previous totals")
	check(canvas.mitigation_summary_lines()[0].contains("计算减伤") and canvas.mitigation_summary_lines()[0].contains("15%"),"result summary explicitly labels computed reduction")
	for width in [260,480,900]:
		canvas.size=Vector2(width,270); canvas.queue_redraw(); await process_frame
		var font=canvas.get_theme_default_font()
		for line in canvas.impact_labels(canvas.battle_feedback.last_event):
			check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=width-32,"terminal line fits minimum canvas width "+str(width))
	await close_and_drain_audio([canvas,reopened,stress,muted],"main presentation teardown")
	# Repeated actual play/close cycles must not accumulate server-owned resources.
	for cycle in 12:
		var closing=make_canvas()
		for cue in ["impact","critical","success"]:
			check(closing.audio_cues.play_cue(cue),"cleanup cycle plays real cue "+cue)
		await close_and_drain_audio([closing],"audio close cycle "+str(cycle))
	print("AUDIO_RESOURCE_DRAIN observed max ",max_audio_drain_msec," ms across13 actual close cycles")
	print("BATTLE_FEEDBACK_PRESENTATION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
