extends SceneTree
const FishingFixture = preload("res://tests/support/game_ui_fishing_fixture.gd")
const Canvas = preload("res://ui/components/activity_canvas.gd")
const Audio = preload("res://ui/components/activity_audio.gd")
const Session = preload("res://runtime/game_session.gd")
const Registry = preload("res://runtime/content_registry.gd")
const InsectFixture = preload("res://tests/support/game_ui_insect_fixture.gd")
var checks := 0
var failures := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.size=Vector2i(1280,720)
	var canvas = Canvas.new(); root.add_child(canvas); canvas.size=Vector2(700,270)
	await process_frame
	canvas.set_process(false)
	check(is_instance_valid(canvas.audio_cues),"canvas creates local optional audio helper")
	for cue in Audio.CUES:
		var stream = Audio.make_stream(cue)
		check(stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo and stream.mix_rate==22050,"valid PCM format "+cue)
		check(stream.get_length()>.04 and stream.get_length()<.4,"bounded short cue duration "+cue)
		var nonzero = false
		for i in stream.data.size()/2:
			if stream.data.decode_s16(i*2)!=0: nonzero=true; break
		check(nonzero,"cue contains actual waveform "+cue)
	canvas.set_sound_enabled(false)
	check(not canvas.audio_cues.play_cue("bite"),"muted cues never play")
	canvas.set_sound_enabled(true)
	canvas.audio_cues.set_volume(10)
	check(canvas.audio_cues.volume_db==-6.0,"audio upper volume is bounded")
	canvas.audio_cues.set_volume(-18)
	var session = Session.new(); check(session.new_game().ok,"real session for presentation")
	check(InsectFixture.seed_session(session,"activity_presentation"),"deterministic starting identity without granting insects")
	check(FishingFixture.move_session_to_site(session),"actual source pond position before cast")
	check(session.command("fish_start",{"site_id":"farm_pond","bait":false}).ok,"real source cast without inactive bait benefit")
	canvas.present("fish",session.fishing_session.snapshot(),false)
	check(canvas.audio_cues.last_cue=="cast","cast cue follows real initial state")
	var emitted = canvas.audio_cues.cue_count
	canvas.present("fish",session.fishing_session.snapshot(),false)
	check(canvas.audio_cues.cue_count==emitted,"unchanged wait state does not repeat sound")
	for i in 1200:
		if session.fishing_session.snapshot().state=="BITE": break
		session.fishing_session.advance(.01)
		canvas.present("fish",session.fishing_session.snapshot(),false)
	check(canvas.audio_cues.last_cue=="bite" and canvas.state.state=="BITE","one bite cue follows actual bite transition")
	emitted=canvas.audio_cues.cue_count
	canvas.present("fish",session.fishing_session.snapshot(),false)
	check(canvas.audio_cues.cue_count==emitted,"bite does not spam audio each frame")
	var before=canvas.animation_time
	canvas.present("fish",session.fishing_session.snapshot(),true); canvas._process(.1)
	check(canvas.animation_time==before and canvas.audio_cues.paused,"pause freezes presentation and audio")
	canvas.present("fish",session.fishing_session.snapshot(),false)
	session.fishing_session.pull_hook(); canvas.present("fish",session.fishing_session.snapshot(),false)
	check(canvas.audio_cues.last_cue=="hook","hook cue follows real successful hook")
	var direction=int(canvas.state.swim_direction)
	canvas.set_fishing_input(direction>=0,direction<0)
	check(canvas.fishing_feedback().contains("正在收线"),"correct counter pull clearly indicates reeling")
	canvas.set_fishing_input(direction<0,direction>=0)
	check(canvas.fishing_feedback().contains("方向反了"),"wrong pull has readable feedback")
	canvas.set_fishing_input(false,false)
	check(canvas.fishing_feedback().contains("松线"),"released input clearly indicates slack line")
	canvas.set_fishing_input(true,true)
	check(not canvas.fishing_precision().is_empty() and canvas.fishing_feedback().contains("双键"),"new host precision cast keeps simultaneous inputs distinct from ordinary release")
	var snapshot=canvas.state.duplicate(true)
	canvas._process(.1)
	check(canvas.state==snapshot,"presentation animation never mutates authoritative snapshot")
	# Full real battle passes actual positions and event batches to the renderer.
	session.command("activity_discard",{"session_id":session.view().active_fish})
	var capture_point: Dictionary={}
	for point in session.view().capture_points:
		if point.available: capture_point=point; break
	session.set_player_position(Vector2(capture_point.position[0],capture_point.position[1]))
	check(session.command("capture",{"point_id":capture_point.id}).ok,"capture real insect at actual available point")
	check(session.command("battle_start",{"insect_id":session.view().insects[0].id}).ok,"start real battle")
	var battle = Canvas.new(); root.add_child(battle); battle.size=Vector2(700,270); battle.set_sound_enabled(false)
	await process_frame; battle.set_process(false)
	battle.present("battle",session.battle_arena.snapshot(),false)
	var had_events=false
	for i in 1200:
		var update: Dictionary=session.battle_arena.advance(.05)
		battle.present("battle",session.battle_arena.snapshot(),false,update.events)
		battle._process(.05)
		if not update.events.is_empty(): had_events=true
		if not session.battle_arena.snapshot().result.is_empty(): break
	check(had_events and not battle.recent_events.is_empty(),"actual combat events drive impact log")
	check(not battle.state.result.is_empty() and battle._result_seen,"real terminal state starts one result presentation")
	check(battle.state.actors==session.battle_arena.snapshot().actors,"display preserves real actor HP and positions")
	var expected = "平局" if battle.state.result.winner=="draw" else ("我方获胜！" if battle.state.result.winner==battle.state.actors[0].id else "对手获胜")
	check(battle.battle_result_caption()==expected,"result caption compares actual actor identities")
	var result_before=battle.result_age; battle._process(.1)
	check(battle.result_age>result_before,"terminal reveal advances without delaying true settlement")
	var event={"attacker":0,"target":1,"skill":"test_poison","kind":"poison"}
	check(battle.event_name(event)=="施加中毒","nonbasic skills described by actual event kind")
	var sample=battle.state.actors[0].duplicate(true)
	sample.effects={"poison":{"remaining":2},"攻击":{"remaining":3,"multiplier":1.2},"速度":{"remaining":1,"multiplier":.8}}
	check(battle.status_text(sample).contains("中毒") and battle.status_text(sample).contains("攻击↑") and battle.status_text(sample).contains("速度↓"),"status labels report real modifier direction")
	# Exercise every draw branch on constrained sizes without asserting pixel appearance.
	for width in [260,320,700,1200]:
		canvas.size=Vector2(width,270); battle.size=Vector2(width,270)
		canvas.queue_redraw(); battle.queue_redraw(); await process_frame
		check(canvas.water_rect().size.x==width-78 and canvas.water_rect().size.y>120,"usable responsive fishing water reserves separate solid-bar sidebar "+str(width))
		for actor in battle.state.actors:
			var p=battle.actor_screen_position(actor)
			check(p.x>=0 and p.x<=width and p.y>=80 and p.y<=270,"battle actor in rendered arena "+str(width))
	# Runtime-bound registry visuals are supplied by the world, never loaded by a canvas.
	var registry=Registry.new(); check(registry.load_default().ok,"real content registry available to caller")
	var fish=registry.visual_for_runtime("fish","fish")
	# 2026-11-09 新虫的图走 item: 编号（不在旧登记表里），这里拿登记表里还有的旧虫样子来验证画布照原样用调用方给的样子。
	var insect=registry.visual_for_runtime("insect","cricket")
	var actor_bindings={}
	for actor in battle.state.actors: actor_bindings[str(actor.id)]=insect
	var visuals={"fish":fish,"actors":actor_bindings}
	canvas.set_content_visuals(visuals); battle.set_content_visuals(visuals)
	check(canvas.fish_visual_name()=="鲤鱼" and battle.actor_visual_name(str(battle.state.actors[0].id))==str(insect.name),"labels use the supplied visuals only")
	check(canvas.fish_visual().asset_key==fish.asset_key and battle.actor_visual(str(battle.state.actors[1].id)).asset_key==insect.asset_key,"provided stable asset keys preserved")
	visuals.fish.name="changed outside"; visuals.actors.clear()
	check(canvas.fish_visual_name()=="鲤鱼" and battle.actor_visual_name(str(battle.state.actors[0].id))==str(insect.name),"visual setter defensively copies binding records")
	for width in [260,700]:
		canvas.size=Vector2(width,270); battle.size=Vector2(width,270)
		canvas.queue_redraw(); battle.queue_redraw(); await process_frame
		check(not canvas.fish_visual().placeholder.blocks.is_empty() and not battle.actor_visual(str(battle.state.actors[0].id)).placeholder.blocks.is_empty(),"supplied pixel-block body render path "+str(width))
	var image=Image.create(4,4,false,Image.FORMAT_RGBA8); image.fill(Color("8dccbb"))
	var texture=ImageTexture.create_from_image(image)
	var native_fish=registry.visual_for_runtime("fish","fish"); native_fish.texture=texture; native_fish.use_placeholder=false
	var native_insect=insect.duplicate(true); native_insect.texture=texture; native_insect.use_placeholder=false
	actor_bindings={}
	for actor in battle.state.actors: actor_bindings[str(actor.id)]=native_insect
	canvas.set_content_visuals({"fish":native_fish}); battle.set_content_visuals({"actors":actor_bindings})
	canvas.queue_redraw(); battle.queue_redraw(); await process_frame
	check(canvas.fish_visual().texture==texture and battle.actor_visual(str(battle.state.actors[0].id)).texture==texture,"native replacement textures pass through adapter without registry reload")
	check(canvas.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"pixel replacement textures keep nearest sampling")
	canvas.set_content_visuals({"fish":{"found":false,"name":"Unbound species"}})
	battle.set_content_visuals({"actors":{}})
	check(canvas.fish_visual().is_empty() and canvas.fish_visual_name().is_empty() and battle.actor_visual_name(str(battle.state.actors[0].id)).is_empty(),"unbound or missing visuals use existing fallback without invented species labels")
	canvas.queue_redraw(); battle.queue_redraw(); await process_frame
	canvas.queue_free(); battle.queue_free(); await process_frame
	print("ACTIVITY_PRESENTATION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
