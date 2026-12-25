extends SceneTree
## Pure cosmetic queue tests; synthetic receipts never invoke or grant game state.
const Timeline=preload("res://ui/components/acquisition_timeline.gd")
const View=preload("res://ui/components/acquisition_view.gd")
var checks=0
var failures=0
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)
func fresh(count: int=24):
	var timeline=Timeline.new(); var items={}
	for i in count: items["item_%d"%i]={"name":"物品%d"%i,"content_id":"content:item:%d"%i}
	timeline.configure_catalog(items,{"ladybug":{"name":"瓢虫","content_id":"content:bug:ladybug"}})
	timeline.begin_session("lease:1","save:test"); return timeline
func event(index: int,first: bool=true,quantity: int=1,quality: int=0) -> Dictionary:
	return {"event_id":"event:%d"%index,"kind":"item","item_id":"item_%d"%index,"name":"物品%d"%index,"content_id":"content:item:%d"%index,"quantity":quantity,"qualities":[{"quality":quality,"quantity":quantity}],"first":first}
func receipt(sequence: int,entries: Array) -> Dictionary:
	return {"ok":true,"applied_now":true,"request_seq":sequence,"save_id":"save:test","result":{"acquisitions":entries}}
func submit(timeline,sequence: int,entries: Array) -> Dictionary: return timeline.submit_receipt(receipt(sequence,entries),"lease:1")
func _initialize() -> void:
	var t=fresh(); var input=receipt(1,[event(0)]); var copy=input.duplicate(true)
	check(t.submit_receipt(input,"lease:1").accepted==1 and input==copy,"new committed first receipt accepted without modifying input")
	check(t.snapshot().phase=="raise" and t.snapshot().entry.name=="物品0" and t.snapshot().entry.destination=="bag","actual name/destination start raised first sequence")
	t.advance(.18); check(t.snapshot().phase=="hold","first begins clear overhead hold")
	var held=t.snapshot(); t.paused=true; t.advance(300)
	check(t.snapshot()==held,"paused phase and offset frozen exactly")
	t.paused=false; t.advance(.70); check(t.snapshot().phase=="lower","first lowers toward hand before stow")
	t.advance(.15); check(t.snapshot().phase=="stash","first proceeds from hand to waist")
	t.advance(.22); check(t.snapshot().phase=="shrink","first shrinks at waist")
	t.advance(.10); check(not t.snapshot().visible,"first completes without a persistent item ghost")
	var repeat=event(0,false,2,2); repeat.event_id="repeat:0"
	submit(t,2,[repeat]); check(t.snapshot().phase=="stash" and not t.snapshot().entry.first,"repeat skips hold-up but still stows")
	check(View.caption(t.snapshot()).contains("物品0 ×2") and not View.caption(t.snapshot()).contains("首次"),"repeat label uses actual merged quantity not first badge")
	t.advance(.32); check(not t.snapshot().visible,"short repeated stash completes")
	# Partitioning and very different frame rates preserve the same cosmetic time.
	for fps in [30,60,144]:
		var x=fresh(); submit(x,1,[event(0),event(1)])
		for i in fps: x.advance(1.0/fps)
		check(x.snapshot().phase=="lower" and is_equal_approx(x.snapshot().progress,0.8),"frame-rate independent offset "+str(fps))
		var before=x.snapshot(); x.advance(NAN); x.advance(INF); x.advance(-1)
		check(x.snapshot()==before,"invalid deltas do not consume animation "+str(fps))
	# Repeat queue pressure never silently removes first discoveries.
	t=fresh(); t.repeat_limit=2
	var batch=[]
	for i in 24: batch.append(event(i,false))
	var crowded=submit(t,1,batch)
	check(crowded.accepted==2 and crowded.dropped_repeats==22 and t.pending_count()==2,"repeat-only backlog is bounded and reports skipped repeats")
	batch=[]
	for i in range(2,24):
		var first=event(i); first.event_id="first:%d"%i; batch.append(first)
	crowded=submit(t,2,batch)
	check(crowded.accepted==22 and crowded.dropped_repeats==0 and t.first_pending_count()==22,"twenty-two distinct firsts survive a full short-repeat backlog")
	t.skip_current(); check(t.snapshot().entry.id=="item_2" and t.snapshot().entry.first,"first queue is ahead of queued repeats")
	var firsts=0
	while t.snapshot().visible:
		if t.snapshot().entry.first: firsts+=1
		t.skip_current()
	check(firsts==22,"every queued first remains explicitly playable/skippable")
	# Retired identities are bounded, but later legitimate repeats never stop.
	t=fresh(); t.recent_identity_limit=1
	submit(t,1,[event(0,false)]); var another=event(1,false); another.event_id="repeat:1"
	check(submit(t,2,[another]).accepted==1 and t._seen.size()==1,"recent identity memory is bounded rather than a permanent acquisition budget")
	t.skip_current(); t.skip_current(); var later=event(0,false); later.event_id="later:0"
	check(submit(t,3,[later]).accepted==1 and t.snapshot().phase=="stash","new repeats still stow after previous IDs retire")
	check(submit(t,1,[event(0,false)]).reason=="old_sequence","retired complete receipt cannot replay under old sequence")
	check(submit(t,4,[event(2)]).accepted==1 and t.first_pending_count()==1,"new first remains accepted independently of recent identity size")
	# Same-ID multi-gains merge exact quality groups without resetting active time.
	t=fresh(); submit(t,1,[event(0,true,1,0)]); t.advance(.3); var phase_before=t.snapshot().progress
	var mixed=event(0,false,3,2); mixed.event_id="sameid:new"
	check(submit(t,2,[mixed]).merged==1 and t.pending_count()==1,"active same-ID gain merges rather than queues one visual per unit")
	check(t.snapshot().entry.quantity==4 and t.snapshot().entry.qualities==[{"quality":0,"quantity":1},{"quality":2,"quantity":3}] and t.snapshot().progress==phase_before,"merged actual quality counts preserve current phase")
	var snapshot=t.snapshot(); snapshot.entry.name="forged"; snapshot.entry.qualities.clear()
	check(t.snapshot().entry.name=="物品0" and t.snapshot().entry.qualities.size()==2,"snapshot deeply copied")
	# Real insects can be orange (q4); item goods may not.
	t=fresh(); var bug={"event_id":"bug:1","kind":"insect","species":"ladybug","name":"瓢虫","content_id":"content:bug:ladybug","quantity":1,"qualities":[{"quality":4,"quantity":1}],"first":true}
	check(submit(t,1,[bug]).accepted==1 and t.snapshot().entry.destination=="insect_box","actual orange insect quality accepted and not mislabeled bag item")
	check(View.caption(t.snapshot()).contains("首次捕获") and View.caption(t.snapshot()).contains("收入虫箱") and not View.caption(t.snapshot()).contains("背包"),"insect label distinguishes box from bag")
	check(submit(t,2,[event(0,true,1,4)]).rejected==1,"orange item quality rejected")
	# Wrong envelopes, metadata and lossy coercions must never yield a fake item.
	for apply in [func(r):r.ok=1,func(r):r.applied_now=false,func(r):r.applied_now="true",func(r):r.replayed=true,func(r):r.save_id="other",func(r):r.request_seq=1.5,func(r):r.request_seq=true,func(r):r.request_seq="1",func(r):r.result=[],func(r):r.result.acquisitions={}]:
		t=fresh(); var r=receipt(1,[event(0)]); apply.call(r); t.submit_receipt(r,"lease:1")
		check(not t.snapshot().visible,"malformed/non-new envelope rejected")
	for apply in [func(e):e.kind=1,func(e):e.item_id=[],func(e):e.item_id="unknown",func(e):e.name="fake",func(e):e.name=null,func(e):e.content_id="wrong",func(e):e.event_id=1,func(e):e.event_id="",func(e):e.first=1,func(e):e.quantity=true,func(e):e.quantity=1.2,func(e):e.quantity=INF,func(e):e.quantity=1000000001,func(e):e.qualities=[],func(e):e.qualities=[{"quality":0,"quantity":2}],func(e):e.qualities=[{"quality":"0","quantity":1}],func(e):e.qualities=[{"quality":-1,"quantity":1}],func(e):e.qualities=[{"quality":0,"quantity":0.5}],func(e):e.qualities=[{"quality":0,"quantity":1},{"quality":0,"quantity":1}]]:
		t=fresh(); var e=event(0); apply.call(e); var r=submit(t,1,[e])
		check(r.rejected==1 and not t.snapshot().visible,"malformed item metadata fails closed")
	t=fresh(); var numeric=event(0); numeric.quantity=1.0; numeric.qualities=[{"quality":0.0,"quantity":1.0}]
	var loaded_receipt=receipt(1,[numeric]); loaded_receipt.request_seq=1.0
	check(t.submit_receipt(loaded_receipt,"lease:1").accepted==1,"finite whole JSON-derived numbers accepted without string/bool coercion")
	var before=t.snapshot()
	check(t.submit_receipt(loaded_receipt,"lease:1").reason=="old_sequence" and t.snapshot()==before,"duplicate complete receipt has no visual restart")
	check(submit(t,2,[numeric]).accepted==0 and t.snapshot()==before,"authoritative event ID dedupes even under a different sequence")
	t.cancel(); check(not t.snapshot().visible,"detach cancel clears active and pending")
	check(submit(t,3,[numeric]).accepted==0 and not t.snapshot().visible,"cancel retains seen-event dedupe")
	t.begin_session("lease:2","save:test")
	check(t.submit_receipt(receipt(4,[event(1)]),"lease:1").reason=="identity","late old-view delivery cannot enter same-save new load")
	check(not t.snapshot().visible,"new load starts silent, never replays unseen former first")
	# Same model snapshots feed deterministic world-anchor geometry; no UI claims.
	t=fresh(); submit(t,1,[event(0)]); t.advance(.3)
	var font=ThemeDB.fallback_font
	for size in [Vector2(360,640),Vector2(480,800),Vector2(1280,720)]:
		for zoom in [.65,1.0,1.6]:
			var transform=Transform2D(0.0,Vector2(zoom,zoom),0.0,Vector2.ZERO)
			var geometry=View.layout(t.snapshot(),Vector2(100,90),transform,Rect2(Vector2.ZERO,size),130,560,font)
			var box: Rect2=geometry.caption_screen_rect
			var icon=Rect2(transform*geometry.center-Vector2.ONE*13.6,Vector2.ONE*27.2)
			check(not box.grow_individual(5,4,5,4).intersects(icon),"measured caption background never paints over held item, including HUD displacement")
			check(box.position.x>=0 and box.end.x<=size.x and box.position.y>=130 and box.end.y<=560,"caption remains in safe viewport "+str(size)+str(zoom))
			check(geometry.displaced and not geometry.caption.contains("贴边"),"HUD displacement stays a geometry flag, not player-facing debug text")
			check(geometry.arm_target.is_equal_approx(Vector2(100,90)+View.sample(t.snapshot()).center+Vector2(0,9/zoom)),"displaced preview never stretches actual raised arms")
			var moved=View.layout(t.snapshot(),Vector2(107,90),transform,Rect2(Vector2.ZERO,size),130,560,font)
			check(is_equal_approx(moved.center.x-geometry.center.x,7.0),"edge preview still follows lateral player movement")
	var frame=t.snapshot(); frame.phase="shrink"; frame.progress=.9
	check(View.sample(frame).scale<.1 and View.sample(frame).center==Vector2(11,18),"item rapidly disappears at waist, not from overhead")
	var waist_layout=View.layout(frame,Vector2(200,300),Transform2D.IDENTITY,Rect2(0,0,480,800),100,700,font)
	check(waist_layout.arm_target==waist_layout.center,"stow hand ends at the item waist anchor, not nine pixels below toward the feet")
	print("ACQUISITION_TIMELINE %d checks, %d failures"%[checks,failures]); quit(1 if failures else 0)
