extends SceneTree
## Pure display fixtures cover geometry/color, not mechanics or gameplay awards.
## The real SceneTree redraw checks only renderer safety; root owns desktop QA.
const Canvas=preload("res://ui/components/activity_canvas.gd")
const Registry=preload("res://runtime/content_registry.gd")
const ChineseFont=preload("res://assets/ChineseFont.ttc")
var checks=0
var failures=0
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func frame(depth: float=.5,tension: float=.1,phase: String="FIGHT") -> Dictionary:
	return {"state":phase,"depth":depth,"tension":tension,"x":0.0,"swim_direction":1,"phase":"steady","warning":false,"teases":0,"result":{}}
func text_rect(canvas: Control,at: Vector2,text: String,font_size: int) -> Rect2:
	var font=canvas.get_theme_default_font()
	var dimensions=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
	return Rect2(at-Vector2(0,font.get_ascent(font_size)),Vector2(dimensions.x,font.get_height(font_size)))
func run() -> void:
	root.size=Vector2i(1280,720)
	var canvas=Canvas.new(); canvas.sound_enabled=false
	var theme=Theme.new(); theme.default_font=ChineseFont; canvas.theme=theme
	root.add_child(canvas); await process_frame; canvas.set_process(false)
	var methods=["fishing_geometry","fishing_line_status","fishing_line_color","fishing_fish_position","fishing_distance_text","fishing_phase_caption","fishing_revealed_visual","fishing_identity_text"]
	var ready=true
	for method in methods:
		check(canvas.has_method(method),"presentation helper exists: "+method); ready=ready and canvas.has_method(method)
	if ready:
		var registry=Registry.new(); check(registry.load_default().ok,"actual canonical registry is available")
		var visual=registry.visual_for_runtime("fish","fish")
		check(visual.found,"canonical fish visual exists")
		for width in [240,300,480,1280]:
			canvas.size=Vector2(width,270); canvas.present("fish",frame(),false)
			var geometry: Dictionary=canvas.fishing_geometry()
			var water: Rect2=geometry.water; var bar: Rect2=geometry.line_status
			var bounds=Rect2(Vector2.ZERO,canvas.size)
			check(bounds.encloses(water) and water.size.x>=160 and water.size.y>=150,"usable water remains within canvas "+str(width))
			check(bar.size.x==18 and bar.size.y==water.size.y and bar.position.y==water.position.y,"right-side line status keeps full water height "+str(width))
			check(bar.position.x>water.end.x+12 and bounds.encloses(bar),"water and line-status interaction regions are separate "+str(width))
			check(geometry.rod_base.y>water.end.y and geometry.rod_tip.y<water.end.y and geometry.rod_base.distance_to(geometry.rod_tip)>35,"real visible rod spans bottom shoreline "+str(width))
			var rod_bounds=Rect2(Vector2(minf(geometry.rod_base.x,geometry.rod_tip.x),minf(geometry.rod_base.y,geometry.rod_tip.y)),Vector2(absf(geometry.rod_base.x-geometry.rod_tip.x),absf(geometry.rod_base.y-geometry.rod_tip.y))).grow(4)
			check(bounds.encloses(rod_bounds),"rod fully inside canvas "+str(width))
			var distance_bounds=text_rect(canvas,geometry.distance_at,geometry.distance_text,geometry.distance_font_size)
			var identity_bounds=text_rect(canvas,geometry.identity_at,geometry.identity_text,geometry.identity_font_size)
			var endpoints_bounds=text_rect(canvas,geometry.endpoints_at,geometry.endpoints_text,geometry.endpoints_font_size)
			for row in [distance_bounds,identity_bounds,endpoints_bounds]: check(bounds.encloses(row),"actual Chinese footer glyph bounds inside canvas "+str(width))
			check(not distance_bounds.intersects(identity_bounds) and not distance_bounds.intersects(endpoints_bounds),"distance, identity and near/far captions do not overlap "+str(width))
			check(not rod_bounds.intersects(distance_bounds) and not rod_bounds.intersects(identity_bounds),"rod never overlays footer glyphs "+str(width))
			check(distance_bounds.end.x<=identity_bounds.position.x-5,"distance/identity maintain visible gap "+str(width))
			check(geometry.distance_text=="距岸 50%" and geometry.endpoints_text.contains("近岸") and geometry.endpoints_text.contains("远端"),"player-facing normalized progress uses no invented measurement "+str(width))
			check(not (geometry.distance_text+geometry.endpoints_text).contains("归一化") and not (geometry.distance_text+geometry.endpoints_text).contains("cm") and not (geometry.distance_text+geometry.endpoints_text).contains("米"),"no debug terminology or physical unit "+str(width))
			for phase in ["WAIT","TEASE","BITE","FIGHT","TERMINAL"]:
				canvas.present("fish",frame(.5,.1,phase),false); geometry=canvas.fishing_geometry()
				var title=text_rect(canvas,geometry.title_at,canvas.fishing_phase_caption(),geometry.title_font_size)
				check(title.end.x<=water.end.x and title.end.y<water.position.y,"phase caption fits before status column "+str(width)+phase)
				if phase=="BITE": check(canvas.fishing_phase_caption().contains("左击"),"bite instruction is mouse-first")
				if phase in ["WAIT","TEASE","BITE"]: check(canvas.fishing_distance_text()=="距岸 —","unhooked fish does not pretend visual distance is measured "+phase)
				canvas.queue_redraw(); await process_frame
			var previous_y=INF
			for depth in [0.0,.25,.5,.75,1.0]:
				canvas.present("fish",frame(depth),false)
				var position: Vector2=canvas.fishing_fish_position()
				check(water.has_point(position) and position.y<previous_y,"actual depth maps monotonically from near bottom to far top "+str(width)+":"+str(depth))
				check(canvas.fishing_distance_text()=="距岸 %d%%"%roundi(depth*100),"distance reports actual depth without altering it "+str(depth))
				check(canvas.state.depth==depth,"display preserves authoritative depth "+str(depth)); previous_y=position.y
			var original_bar=bar
			var previous_color=canvas.fishing_line_color(0)
			for i in range(101):
				var tension=i/100.0; canvas.present("fish",frame(.5,tension),false)
				var status: Dictionary=canvas.fishing_line_status(); var color: Color=status.color
				check(status.rect==original_bar,"status bar never shrinks/fills with tension "+str(width)+":"+str(i))
				check(color.is_equal_approx(Color("62c996").lerp(Color("ed6655"),tension)),"whole bar color comes from continuous true tension "+str(i))
				if i>0: check(color.r>=previous_color.r and color.g<=previous_color.g and color.b<=previous_color.b and absf(color.r-previous_color.r)<.01,"smooth green-to-red color without threshold jumps "+str(i))
				previous_color=color
			check(canvas.fishing_line_color(-1)==canvas.fishing_line_color(0) and canvas.fishing_line_color(2)==canvas.fishing_line_color(1),"terminal numeric overshoot only clamps displayed color")
			# The binding is deliberately supplied early: visual gating must not
			# reveal a fish just because a caller accidentally retained metadata.
			canvas.set_content_visuals({"fish":visual})
			canvas.present("fish",frame(),false)
			check(canvas.fishing_revealed_visual().is_empty() and canvas.fishing_identity_text()=="未辨认的鱼","live fish remains anonymous despite supplied old binding "+str(width))
			var caught=frame(0,.4,"TERMINAL"); caught.result={"caught":true}
			canvas.present("fish",caught,false)
			check(canvas.fishing_identity_text()=="鲤鱼" and canvas.fishing_revealed_visual().asset_key==visual.asset_key,"only caught terminal reveals supplied actual registry binding "+str(width))
			canvas.queue_redraw(); await process_frame
			caught.result.caught=false; canvas.present("fish",caught,false)
			check(canvas.fishing_revealed_visual().is_empty(),"uncaught terminal cannot expose old species "+str(width))
			canvas.set_content_visuals({}); canvas.queue_redraw(); await process_frame
		# Geometry/rendering remain read-only and do not change the state or inputs.
		canvas.set_fishing_input(true,true); var before=canvas.state.duplicate(true)
		canvas.fishing_geometry(); canvas.fishing_line_status(); canvas.fishing_distance_text()
		check(canvas.state==before and canvas.input_left and canvas.input_right,"presentation preserves two independent button states and domain snapshot")
		check(canvas.fishing_feedback()=="松线 · 张力下降","legacy snapshots without precision retain their actual dual-release feedback")
		check(canvas.audio_cues.cue_count==0,"presentation tests add no sound or playback")
	canvas.queue_free(); await process_frame; await process_frame
	print("FISHING_MOUSE_PRESENTATION %d checks, %d failures"%[checks,failures]); quit(1 if failures else 0)
