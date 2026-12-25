extends SceneTree
## Pure presentation stress only. Synthetic receipts never enter a host Session,
## grant inventory/insects, alter discovery history, or imply real game rewards.
const Timeline=preload("res://ui/components/acquisition_timeline.gd")
const View=preload("res://ui/components/acquisition_view.gd")
const Config=preload("res://runtime/game_config.gd")
const FONT=preload("res://assets/ChineseFont.ttc")
const SAVE="presentation-stress-save"
const LEASE="presentation-stress-lease"
var checks=0
var failures=0
var items={}
var insects={}
var item_ids=[]
var insect_ids=[]

func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)

func fresh():
	var timeline=Timeline.new()
	timeline.configure_catalog(items,insects)
	timeline.begin_session(LEASE,SAVE)
	return timeline

func event(id: String,kind: String="item",first: bool=false,identity: String="event",groups: Array=[{"quality":0,"quantity":1}]) -> Dictionary:
	var metadata: Dictionary=items[id] if kind=="item" else insects[id]
	var total=0
	for group in groups: total+=int(group.quantity)
	var result={"event_id":identity,"kind":kind,"name":metadata.name,"content_id":metadata.content_id,"quantity":total,"qualities":groups.duplicate(true),"first":first}
	result["item_id" if kind=="item" else "species"]=id
	return result

func receipt(sequence: Variant,entries: Variant) -> Dictionary:
	return {"ok":true,"applied_now":true,"save_id":SAVE,"request_seq":sequence,"result":{"acquisitions":entries}}

func submit(timeline,sequence: Variant,entries: Variant) -> Dictionary:
	return timeline.submit_receipt(receipt(sequence,entries),LEASE)

func row_bound(timeline) -> bool:
	var rows=timeline._queue.duplicate()
	if not timeline._active.is_empty(): rows.append(timeline._active)
	for row in rows:
		if row.event_ids.size()!=1 or row.qualities.size()>(4 if row.kind=="item" else 5): return false
		for value in row.values():
			if value is Array and value.size()>5: return false
	return true

func same_frame(a: Dictionary,b: Dictionary) -> bool:
	if a.visible!=b.visible or a.pending!=b.pending or a.first_pending!=b.first_pending: return false
	if not a.visible: return true
	return a.entry==b.entry and a.phase==b.phase and is_equal_approx(a.progress,b.progress)

func test_catalog_and_types() -> void:
	check(item_ids.size()>24 and insect_ids.size()>=6,"actual enabled catalog supplies more than 24 items and at least six insects")
	for kind in ["item","insect"]:
		var ids=item_ids if kind=="item" else insect_ids
		for id in ids:
			var t=fresh(); var e=event(id,kind,true,"catalog:"+kind+":"+id)
			var source=var_to_bytes(e)
			check(submit(t,1,[e]).accepted==1,"actual canonical identity accepted "+kind+":"+id)
			var row=t.snapshot().entry
			check(row.name==e.name and row.content_id==e.content_id and var_to_bytes(e)==source,"canonical metadata retained and input untouched "+id)
			check(View.caption(t.snapshot()).contains(e.name+" ×1") and row.destination==("bag" if kind=="item" else "insect_box"),"caption actual name and correct destination "+id)
	# Numeric validation: JSON converts integer-shaped scalars to floats. No other
	# scalar type can masquerade as a whole sequence, quantity, or quality.
	var base=event(item_ids[0],"item",true,"json-whole",[{"quality":3,"quantity":7}])
	var decoded=JSON.parse_string(JSON.stringify(receipt(1,[base])))
	var t=fresh()
	check(decoded.request_seq is float and decoded.result.acquisitions[0].quantity is float,"fixture actually exercises JSON floating-point numbers")
	check(t.submit_receipt(decoded,LEASE).accepted==1 and t.snapshot().entry.quantity==7,"whole JSON numeric fields accepted exactly")
	for invalid in [null,true,false,"1",&"1",-1,0,0.5,NAN,INF,-INF,1000000001.0,1.0e100]:
		for field in ["quantity","group_quantity"]:
			t=fresh(); var e=base.duplicate(true)
			if field=="quantity": e.quantity=invalid
			else: e.qualities[0].quantity=invalid
			check(submit(t,1,[e]).rejected==1 and not t.snapshot().visible,"strict "+field+" rejects "+str(invalid))
	for kind in ["item","insect"]:
		var id=item_ids[0] if kind=="item" else insect_ids[0]
		var max_quality=3 if kind=="item" else 4
		for q in range(max_quality+1):
			t=fresh(); check(submit(t,1,[event(id,kind,false,"quality",[{"quality":float(q),"quantity":1.0}])]).accepted==1,"whole quality accepted "+kind+":"+str(q))
		for invalid in [null,true,false,"0",&"0",-1,0.1,NAN,INF,max_quality+1]:
			t=fresh(); var e=event(id,kind); e.qualities=[{"quality":invalid,"quantity":1}]
			check(submit(t,1,[e]).rejected==1 and not t.snapshot().visible,"strict quality range/type "+kind+":"+str(invalid))
	for invalid in [null,true,false,"1",&"1",0,-1,1.5,NAN,INF,9007199254740992.0]:
		t=fresh(); check(submit(t,invalid,[base]).reason=="sequence" and not t.snapshot().visible,"strict sequence "+str(invalid))
	for mutate in [func(e):e.first=1,func(e):e.first="true",func(e):e.first=null,func(e):e.event_id=&"event",func(e):e.event_id="",func(e):e.event_id="x".repeat(513),func(e):e.name="forged",func(e):e.name=&"forged",func(e):e.content_id="forged",func(e):e.erase("content_id"),func(e):e.content_id=StringName(str(e.content_id)),func(e):e.kind=&"item",func(e):e.item_id=StringName(e.item_id),func(e):e.item_id="missing"]:
		t=fresh(); var e=base.duplicate(true); mutate.call(e)
		check(submit(t,1,[e]).rejected==1 and not t.snapshot().visible,"malformed identity/name/content/first fails closed "+str(e))
	for groups in [[],[null],[true],[{}],[{"quality":0,"quantity":6}],[{"quality":0,"quantity":3},{"quality":0.0,"quantity":4}],[{"quality":0,"quantity":1000000000},{"quality":1,"quantity":1}]]:
		t=fresh(); var e=base.duplicate(true); e.qualities=groups
		check(submit(t,1,[e]).rejected==1 and not t.snapshot().visible,"missing, duplicate-quality, mismatched or overflowing totals rejected")
	for invalid in [null,true,false,1,1.0,[],{},StringName(str(base.content_id))]:
		t=fresh(); var e=base.duplicate(true); e.content_id=invalid
		check(submit(t,1,[e]).rejected==1 and not t.snapshot().visible,"content ID requires exact String/null catalog type, not coercion "+str(invalid))
	for invalid in [null,true,false,1,1.0,[],{},StringName(SAVE)]:
		t=fresh(); var r=receipt(1,[base]); r.save_id=invalid
		var response=t.submit_receipt(r,LEASE)
		check(response.get("reason")=="identity" and not t.snapshot().visible,"save identity wrong scalar/container type safely rejected "+str(invalid))
	for invalid in [null,1,1.0,"true",&"true",[],{}]:
		t=fresh(); var r=receipt(1,[base]); r.replayed=invalid
		var response=t.submit_receipt(r,LEASE)
		check(response.get("reason")=="not_new_success" and not t.snapshot().visible,"replay flag strict boolean without unsafe comparison "+str(invalid))
	for mutate in [func(r):r.ok=1,func(r):r.ok=false,func(r):r.applied_now="true",func(r):r.applied_now=false,func(r):r.replayed=true,func(r):r.replayed=1,func(r):r.save_id="other",func(r):r.result=null,func(r):r.result=[],func(r):r.result.acquisitions={}]:
		t=fresh(); var r=receipt(1,[base]); mutate.call(r); t.submit_receipt(r,LEASE)
		check(not t.snapshot().visible and t._seen.is_empty(),"failed/replayed/malformed envelope cannot reserve or display a discovery")

func test_merges_and_bounds() -> void:
	var t=fresh(); var id: String=item_ids[0]
	var a=event(id,"item",true,"first",[{"quality":3,"quantity":4},{"quality":0,"quantity":2}])
	check(submit(t,1,[a]).accepted==1,"mixed initial qualities accepted")
	t.advance(.23); var before=t.snapshot()
	var b=event(id,"item",false,"repeat-a",[{"quality":1,"quantity":3},{"quality":3,"quantity":5}])
	var c=event(id,"item",false,"repeat-b",[{"quality":2,"quantity":6},{"quality":0,"quantity":7}])
	var report=submit(t,2,[b,c])
	check(report.accepted==2 and report.merged==2 and t.pending_count()==1,"same kind/ID receipt batch merges into one active row")
	check(t.snapshot().entry.quantity==27 and t.snapshot().entry.qualities==[{"quality":0,"quantity":9},{"quality":1,"quantity":3},{"quality":2,"quantity":6},{"quality":3,"quantity":9}],"merged quality groups sorted and exactly summed")
	check(t.snapshot().phase==before.phase and t.snapshot().progress==before.progress and t.snapshot().entry.first,"merge preserves first badge and active phase")
	check(row_bound(t) and t._seen.size()==3,"merged visual carries one identity, dedupe map holds actual identities")
	var duplicate=a.duplicate(true); duplicate.event_id="false-new-first"
	check(submit(t,3,[duplicate]).rejected==1 and t.pending_count()==1,"distinct event cannot claim same catalog first twice")
	check(submit(t,4,[b]).accepted==0 and t.snapshot().entry.quantity==27,"same authoritative event under new sequence cannot increase quantity")
	var same_sequence=submit(t,4,[event(item_ids[1],"item",true,"late-partial")])
	check(same_sequence.reason=="old_sequence" and t.pending_count()==1,"complete receipt sequence not treated as a partial stream")
	var copy=t.snapshot(); copy.entry.event_ids.append("forged"); copy.entry.qualities[0].quantity=0
	check(row_bound(t) and t.snapshot().entry.qualities[0].quantity==9,"snapshot nested arrays detached from active storage")
	# Merge into a queued row too; active row is a different kind/ID.
	t=fresh(); submit(t,1,[event(insect_ids[0],"insect",true,"bug-first"),a]); submit(t,2,[b,c])
	check(t.pending_count()==2 and t._queue[0].quantity==27,"pending same-ID merge stays compact behind unrelated active insect")
	# Product cap is per visual count, not a lossy clamp. At numeric ceiling the
	# next valid gain must be a separate row with its exact quantity preserved.
	t=fresh(); submit(t,1,[event(id,"item",false,"ceiling",[{"quality":0,"quantity":1000000000}])])
	check(submit(t,2,[event(id,"item",false,"ceiling-plus")]).accepted==1 and t.pending_count()==2 and t._queue[0].quantity==1,"merge overflow keeps exact separate entry")
	t=fresh(); t.configure_catalog({"same":{"name":"物品同名ID","content_id":null}},{"same":{"name":"昆虫同名ID","content_id":"content:insect:test"}}); t.begin_session(LEASE,SAVE)
	var item={"event_id":"same-item","kind":"item","item_id":"same","name":"物品同名ID","content_id":null,"quantity":1,"qualities":[{"quality":0,"quantity":1}],"first":true}
	var bug={"event_id":"same-bug","kind":"insect","species":"same","name":"昆虫同名ID","content_id":"content:insect:test","quantity":1,"qualities":[{"quality":4,"quantity":1}],"first":true}
	check(submit(t,1,[item,bug]).accepted==2 and t.first_pending_count()==2,"same bare ID across kinds has independent first and destination identity")
	check(t.snapshot().entry.destination=="bag" and t._queue[0].destination=="insect_box","cross-kind entries never merge")

func test_ten_thousand_receipts() -> void:
	var t=fresh(); var start=Time.get_ticks_msec()
	var totals=[0,0,0,0]; var accepted=0
	for i in 10000:
		var q=i%4; var quantity=1+i%3; totals[q]+=quantity
		var r=submit(t,i+1,[event(item_ids[0],"item",false,"stress:%d"%i,[{"quality":q,"quantity":quantity}])])
		accepted+=int(r.accepted)
		if i%1000==999:
			check(t.pending_count()==1 and row_bound(t),"stress compact visual after %d actual new presentation receipts"%(i+1))
	var duration=Time.get_ticks_msec()-start
	check(accepted==10000 and t._seen.size()<=t.recent_identity_limit,"ten thousand distinct new identities accepted once with bounded recent cache")
	check(t.snapshot().entry.quantity==19999,"ten thousand merged gains retain exact total")
	for q in 4: check(t.snapshot().entry.qualities[q]=={"quality":q,"quantity":totals[q]},"stress exact quality subtotal "+str(q))
	check(var_to_bytes(t.snapshot().entry).size()<4096,"merged row serialized size stays below 4 KiB independent of receipt count")
	check(duration<15000,"ten thousand receipt processing bounded to 15 seconds")
	print("ACQUISITION_STRESS_METRIC receipts=10000 elapsed_ms=%d row_bytes=%d seen=%d"%[duration,var_to_bytes(t.snapshot().entry).size(),t._seen.size()])
	# Recent identity storage is a rolling bound, not a permanent allowance of
	# future acquisitions. Visual row capacity remains separately bounded.
	t=fresh(); t.recent_identity_limit=17; t.repeat_limit=3
	var overflow=0; var expected_accepted=0
	for i in 10000:
		var r=submit(t,i+1,[event(item_ids[i%item_ids.size()],"item",false,"bounded:%d"%i)])
		overflow+=int(r.dropped_repeats)
		if i%item_ids.size()<3: expected_accepted+=1
	check(t._seen.size()<=17 and t.pending_count()==3 and overflow==10000-expected_accepted,"ten thousand events keep finite recent cache and row cap while existing IDs continue merging")
	var batch=[]
	for id in item_ids: batch.append(event(id,"item",true,"reserved:item:"+id))
	for id in insect_ids: batch.append(event(id,"insect",true,"reserved:insect:"+id))
	var report=submit(t,10001,batch)
	var first_count=item_ids.size()+insect_ids.size()
	check(report.accepted==first_count and report.dropped_repeats==0 and t.first_pending_count()==first_count,"all real catalog first discoveries survive full recent cache and repeat queue")
	check(t._seen.size()<=17 and t._first_keys.size()==first_count and row_bound(t),"first reserve memory bounded independently of rolling recent cache")
	var shown={}; var last_first=true
	t.skip_current()
	while t.snapshot().visible:
		var row=t.snapshot().entry
		if row.first:
			check(last_first and not shown.has(row.key),"each first priority entry appears exactly once "+row.key)
			shown[row.key]=true
		else: last_first=false
		t.skip_current()
	check(shown.size()==first_count and not t.snapshot().visible,"every reserved first eventually presents before pending repeats, no starvation")
	t=fresh(); t.repeat_limit=0; t.recent_identity_limit=1
	check(submit(t,1,batch).accepted==first_count and t.first_pending_count()==first_count,"zero repeat capacity still preserves every first")
	var merged=submit(t,2,[event(item_ids[0],"item",false,"first-row-merge")])
	check(merged.accepted==1 and merged.merged==1 and t.first_pending_count()==first_count,"zero repeat row cap still permits an exact merge into an existing first row")
	while t.snapshot().visible: t.skip_current()
	check(submit(t,3,[event(item_ids[0],"item",false,"no-repeat-row")]).dropped_repeats==1 and not t.snapshot().visible,"zero repeat row cap blocks a new repeat-only visual, not future identity history")

func test_rolling_identity_lifetime() -> void:
	# Host contract: synchronous, one complete batch per strictly increasing
	# applied request_seq. This does NOT promise a generic out-of-order event bus
	# or permanent dedupe of old event IDs forged into unrelated future receipts.
	var t=fresh(); var start=Time.get_ticks_msec(); var count=66000
	var earliest=receipt(1,[event(item_ids[0],"item",false,"lifetime:0")])
	var accepted=0
	for i in count:
		accepted+=int(submit(t,i+1,[event(item_ids[0],"item",false,"lifetime:%d"%i)]).accepted)
		if i%4096==4095:
			check(t._seen.size()<=t.recent_identity_limit and t.pending_count()==1 and row_bound(t),"bounded rolling storage at lifetime receipt %d"%(i+1))
	var duration=Time.get_ticks_msec()-start
	check(accepted==count and t.snapshot().entry.quantity==count and t.snapshot().phase=="stash","more than 65,536 new repeat receipts still merge an exact short stash")
	check(not t._seen.has("lifetime:0") and t._seen.size()<=t.recent_identity_limit and t._first_keys.is_empty(),"old repeat IDs evict without occupying finite first-discovery reserve")
	check(var_to_bytes(t.snapshot().entry).size()<4096 and duration<15000,"long lifetime remains bounded in presentation memory and processing time")
	var before=t.snapshot()
	check(t.submit_receipt(earliest,LEASE).reason=="old_sequence" and t.snapshot()==before,"evicted earliest ID cannot replay its actual retired complete receipt")
	t.skip_current()
	var latest=receipt(count+1,[event(item_ids[1],"item",false,"lifetime:new-row")])
	check(t.submit_receipt(latest,LEASE).accepted==1 and t.snapshot().phase=="stash" and t.snapshot().entry.quantity==1,"new short stash still starts after the old permanent cutoff")
	before=t.snapshot()
	check(t.submit_receipt(latest,LEASE).reason=="old_sequence" and t.snapshot()==before,"exact same complete receipt never restarts the latest row")
	t.cancel()
	check(t.submit_receipt(latest,LEASE).reason=="old_sequence" and t.submit_receipt(earliest,LEASE).reason=="old_sequence" and not t.snapshot().visible,"same-load cancel preserves sequence watermark even for evicted IDs")
	var failed=receipt(count+2,[event(item_ids[2],"item",false,"lifetime:after-failure")]); failed.ok=false; failed.applied_now=false
	check(t.submit_receipt(failed,LEASE).reason=="not_new_success" and not t.snapshot().visible,"failed receipt does not animate or consume its future successful sequence")
	failed.ok=true; failed.applied_now=true
	check(t.submit_receipt(failed,LEASE).accepted==1 and t.snapshot().phase=="stash","successful retry at previously failed sequence still presents")
	print("ACQUISITION_LIFETIME_METRIC receipts=%d elapsed_ms=%d row_bytes=%d recent_seen=%d"%[count,duration,var_to_bytes(t.snapshot().entry).size(),t._seen.size()])
	# A separate per-batch identity set is required: a rolling cache of one would
	# otherwise forget the first event before its duplicate appears later here.
	t=fresh(); t.recent_identity_limit=1
	var batch=[]; var unique_count=mini(80,(items.size()+insects.size())*2)
	for i in unique_count: batch.append(event(item_ids[0],"item",false,"batch:%d"%i,[{"quality":i%4,"quantity":1}]))
	for i in range(unique_count-1,-1,-1): batch.append(batch[i].duplicate(true))
	var response=submit(t,1,batch)
	check(response.accepted==unique_count and response.rejected==0 and t.pending_count()==1 and t.snapshot().entry.quantity==unique_count,"large complete batch dedupes every repeated ID even after recent-cache eviction")
	check(t._seen.size()<=1 and row_bound(t),"same-batch dedupe does not retain unbounded identities or row arrays after return")
	var original=t.snapshot()
	check(submit(t,1,batch).reason=="old_sequence" and t.snapshot()==original,"large duplicate complete batch cannot replay via retired sequence")
	var seeded=fresh(); seeded.recent_identity_limit=1
	var old=event(item_ids[0],"item",false,"already-recent")
	submit(seeded,1,[old])
	var seeded_result=submit(seeded,2,[old,event(item_ids[0],"item",false,"evicts-recent"),old])
	check(seeded_result.accepted==1 and seeded.snapshot().entry.quantity==2,"batch-local dedupe also records initially recent-skipped IDs before later entries evict them")
	var first=event(item_ids[1],"item",true,"finite-first")
	check(submit(t,2,[first]).accepted==1,"first reserve survives tiny recent cache")
	submit(t,3,[event(item_ids[0],"item",false,"evict-finite-first")])
	check(not t._seen.has(first.event_id),"first identity can evict from recent cache without erasing first-key history")
	var duplicate_first=first.duplicate(true); duplicate_first.event_id="another-first-claim"
	check(submit(t,4,[duplicate_first]).rejected==1 and t.first_pending_count()==1,"first duplicate flags remain rejected after first event ID has evicted")
	for requested in [0,-100]:
		t=fresh(); t.recent_identity_limit=requested
		for i in 3: submit(t,i+1,[event(item_ids[0],"item",false,"minimum:%d"%i)])
		check(t._seen.size()==1 and t.snapshot().entry.quantity==3,"recent identity limit clamps to one without refusing valid future events "+str(requested))
	t=fresh(); t.recent_identity_limit=1000000000
	for i in 4200: submit(t,i+1,[event(item_ids[0],"item",false,"maximum:%d"%i)])
	check(t._seen.size()==4096 and t.snapshot().entry.quantity==4200,"oversized requested recent cache clamps to fixed 4096 ceiling")
	t.recent_identity_limit=1
	check(submit(t,4201,[event(item_ids[0],"item",false,"lowered-cache")]).accepted==1 and t._seen.size()==1,"lowering recent cache bound trims storage on the next valid event without consuming future presentation")

func test_lifecycle_and_time() -> void:
	var batch=[event(item_ids[0],"item",true,"life:first"),event(item_ids[1],"item",false,"life:repeat"),event(insect_ids[0],"insect",true,"life:insect")]
	var t=fresh(); submit(t,1,batch); t.advance(.24); var before=t.snapshot()
	t.paused=true
	for delta in [0.01,1.0,1000.0,NAN,INF,-1.0]: t.advance(delta)
	check(t.snapshot()==before,"paused time freezes active and full queue even across bad/large deltas")
	t.paused=false
	for delta in [0.0,-1.0,NAN,INF,-INF]: t.advance(delta)
	check(t.snapshot()==before,"invalid/unmoving deltas cannot drain or corrupt queue")
	t.cancel(); var cancelled=t.snapshot()
	check(not cancelled.visible and cancelled.pending==0 and cancelled.generation>before.generation,"cancel fully removes presentation without rewarding or replaying")
	check(submit(t,2,batch).accepted==0 and not t.snapshot().visible,"cancel keeps seen identities across newer sequence deliveries")
	var new_first=event(item_ids[2],"item",true,"life:new")
	check(submit(t,3,[new_first]).accepted==1,"cancel permits a genuinely new committed event")
	t.begin_session("fresh-local-lease",SAVE)
	check(not t.snapshot().visible and t._seen.is_empty() and t._first_keys.is_empty(),"same-save reload establishes new empty local scope with no queued replay")
	check(t.submit_receipt(receipt(4,[new_first]),LEASE).reason=="identity" and not t.snapshot().visible,"old local delivery rejected even when persistent save identity is unchanged")
	check(t.submit_receipt(receipt(1,[event(item_ids[3],"item",true,"post-reload")]),"fresh-local-lease").accepted==1,"fresh scope accepts its own newly committed sequence independently")
	t.begin_session("other-farm-lease","other-save")
	check(t.submit_receipt(receipt(2,[new_first]),"other-farm-lease").reason=="identity" and not t.snapshot().visible,"same local lease cannot cross persistent farm identity")
	t.configure_catalog(items,insects)
	check(not t.snapshot().visible and t.scope.is_empty() and t._seen.is_empty(),"catalog reconfiguration invalidates pending scope and identities")
	for total in [.001,.18,.23,.88,1.03,1.25,1.35,1.53,2.37,2.8,10.0]:
		var single=fresh(); var partitioned=fresh(); submit(single,1,batch); submit(partitioned,1,batch)
		single.advance(total)
		var remaining=float(total)
		var pattern=[.003,.017,.031,.091,.005]; var index=0
		while remaining>0.000000000001:
			var delta=minf(remaining,pattern[index%pattern.size()]); partitioned.advance(delta); remaining-=delta; index+=1
			if index%7==0:
				partitioned.paused=true; partitioned.advance(8.3); partitioned.paused=false
		check(same_frame(single.snapshot(),partitioned.snapshot()),"paused irregular delta partition preserves queue/phase/offset at "+str(total))
	var huge=fresh(); submit(huge,1,batch); huge.advance(3600)
	check(not huge.snapshot().visible and huge.pending_count()==0,"bounded huge delta drains finite backlog without orphan visual")

func test_layout() -> void:
	var t=fresh(); var id: String=item_ids[0]
	for candidate in item_ids:
		if str(items[candidate].name).length()>str(items[id].name).length(): id=candidate
	submit(t,1,[event(id,"item",true,"layout",[{"quality":3,"quantity":1000000000}]),event(insect_ids[0],"insect",true,"layout:next")])
	var frame=t.snapshot()
	for size in [Vector2(360,640),Vector2(480,800),Vector2(1280,720)]:
		root.size=Vector2i(size)
		var safe_top=145.0 if size.x<700 else 105.0
		var safe_bottom=size.y-(210 if size.x<700 else 122)
		for zoom in [.65,1.0,1.6]:
			var transform=Transform2D(0.0,Vector2(zoom,zoom),0.0,Vector2(-73,51))
			for screen_player in [Vector2(0,safe_top),Vector2(size.x,safe_top),Vector2(size.x*.5,safe_bottom),Vector2(size.x*.5,(safe_top+safe_bottom)*.5)]:
				var player=transform.affine_inverse()*screen_player
				for phase in ["raise","hold","lower","stash","shrink"]:
					frame.phase=phase; frame.progress=.4
					var geometry=View.layout(frame,player,transform,Rect2(Vector2.ZERO,size),safe_top,safe_bottom,FONT)
					var box: Rect2=geometry.caption_screen_rect
					var safe=Rect2(Vector2(0,safe_top),Vector2(size.x,safe_bottom-safe_top))
					check(geometry.visible and box.has_area() and safe.encloses(box.grow(4)),"caption/padded background inside actual safe world area "+str(size)+str(zoom)+phase+str(screen_player))
					check((transform*geometry.caption_origin).is_equal_approx(box.position) and geometry.scale>0 and geometry.scale<=1,"layout transform keeps caption origin and valid positive scale")
					if phase in ["raise","hold","lower"]:
						var icon=Rect2(transform*geometry.center-Vector2.ONE*13.6*geometry.scale,Vector2.ONE*27.2*geometry.scale)
						check(safe.encloses(icon),"raised real 16-pixel art remains below HUD and inside viewport")
					# Measure exactly the local font/width passed to draw, including
					# rounding its size under zoom, rather than only trusting metadata.
					var drawn=FONT.get_multiline_string_size(geometry.caption,HORIZONTAL_ALIGNMENT_CENTER,geometry.caption_width,geometry.font_size)*zoom
					check(drawn.x<=box.size.x+8 and drawn.y<=box.size.y+8,"actual zoomed text measurement fits claimed background padding")
	frame.phase="hold"; frame.progress=0
	check(View.caption(frame).contains(items[id].name+" ×1000000000") and View.caption(frame).contains("还有1项"),"longest canonical source label retains exact large total and real backlog")
	frame.phase="shrink"; frame.progress=1
	check(View.sample(frame).scale==0 and View.sample(frame).center==Vector2(11,18),"final shrink ends at waist with no lingering item")
	check(not View.sample({"visible":false}).visible and View.caption({"visible":false}).is_empty(),"empty presentation has no pose or caption")

func _initialize() -> void:
	root.size=Vector2i(1280,720)
	for id in Config.items(): items[id]={"name":Config.items()[id].name,"content_id":Config.Economy.item_metadata(id).get("content_id")}
	for id in Config.insect_settings().species:
		var metadata: Dictionary=Config.insect_settings().species[id]
		insects[id]={"name":metadata.name,"content_id":metadata.get("content_id")}
	item_ids=items.keys(); item_ids.sort(); insect_ids=insects.keys(); insect_ids.sort()
	test_catalog_and_types(); test_merges_and_bounds(); test_ten_thousand_receipts(); test_rolling_identity_lifetime(); test_lifecycle_and_time(); test_layout()
	print("ACQUISITION_QUEUE_STRESS %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
