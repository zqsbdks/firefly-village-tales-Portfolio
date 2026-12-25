extends SceneTree
## Actual minigame/cast/settlement operations; full-bag fixtures are explicitly isolated.
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const F=preload("res://runtime/game_fishing.gd")
const L=preload("res://core/inventory_ledger.gd")
const Trade=preload("res://tests/support/game_test_trade.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_farm_fishing_host_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func fresh():
 serial+=1;var s=S.new();s.autosave_path=folder+"/auto%d.json"%serial;check(s.new_game().ok,"new real farm");return s
func near(s):s.set_player_position(Vector2(1080,550))
func request(s,args:Dictionary,label:String)->Dictionary:
 var out=args.duplicate(true);out.merge({"request_seq":s.ledger.resource_snapshot().committed_seq+1,"operation_id":label,"save_id":s._save_id});return out
func patch(s,fn:Callable):
 var doc=JSON.parse_string(s.ledger.to_json());fn.call(doc);var candidate=s._ledger();check(candidate.load_json(JSON.stringify(doc)).ok,"explicit inventory-only fixture valid");s.ledger=candidate
func reject(s,action,args,label):
 var before=s.ledger.to_json();var engine=s.fishing_session;var r=s.command(action,args)
 check(not r.ok,label+" rejected");check(s.ledger.to_json()==before and s.fishing_session==engine,label+" atomic");return r
func catch_live(s):
 for i in 4000:
  var state=s.fishing_session.snapshot()
  if state.state=="TERMINAL":break
  if state.state=="BITE":s.fishing_session.pull_hook()
  state=s.fishing_session.snapshot();var pull=state.tension<.60
  s.fishing_session.advance(.01,pull and state.swim_direction>=0,pull and state.swim_direction<0)
 check(s.fishing_session.snapshot().result.get("caught",false),"actual minigame caught")
func cast(s):
 near(s);var r=s.command("fish_start",{"site_id":"farm_pond","bait":false});check(r.ok,"actual host cast "+str(r))
 if not r.ok:return r
 check(not r.result.has("start_context") and not r.result.fishing_context.reveal_identity and r.result.fishing_context.species_id=="","public cast hides private selected identity")
 check(not s.view().fishing_context.reveal_identity and s.view().fishing_context.content_id==null,"live projection hides before catch")
 catch_live(s);return r
func replay(s,action,args,expected):
 var before=s.ledger.to_json();var r=s.command(action,args)
 check(r.ok and r.get("replayed",false) and not r.applied_now and L._encode(r.result)==L._encode(JSON.parse_string(JSON.stringify(expected.result))) and s.ledger.to_json()==before,"exact inert receipt replay")
 if not (r.ok and r.get("replayed",false) and not r.applied_now and L._encode(r.result)==L._encode(JSON.parse_string(JSON.stringify(expected.result))) and s.ledger.to_json()==before):printerr("REPLAY DETAIL "+str({"args":args,"actual":r,"expected":expected,"ledger_same":s.ledger.to_json()==before}))
func write_bad(original,path,change:Callable):
 var doc=JSON.parse_string(FileAccess.get_file_as_string(original));var payload=JSON.parse_string(doc.payload);change.call(payload.state.domains.game)
 doc.payload=JSON.stringify(payload);doc.checksum=doc.payload.sha256_text();var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(doc));file.close()
func test_gates_and_cancel():
 var s=fresh();reject(s,"fish_start",{},"remote pond")
 near(s)
 for args in [{"bait":1},{"bait":[]},{"site_id":[]},{"site_id":"sea"},{"species":"fish"},{"quality":3},{"seed":1},{"reward":{"items":[]}}]:reject(s,"fish_start",args,"untrusted intent")
 s.set_player_position(Vector2(1184.01,550));reject(s,"fish_start",{},"outside104")
 s.set_player_position(Vector2(1184,550));var before=s._quantity("bait");var r=s.command("fish_start")
 check(r.ok and s._quantity("bait")==before,"exact104 no-bait default consumes no bait")
 var start_request=s._snapshot().commands["seq:2"].result
 check(start_request.has("start_context") and not r.result.has("start_context"),"stored authoritative start separated from public response")
 s.fishing_session.pull_hook();var req=request(s,{"session_id":r.session_id},"uncaught");var finished=s.command("fish_finish",req)
 check(finished.ok and not finished.result.caught and not finished.result.has("catch_context") and not finished.result.has("acquisitions"),"early pull no private identity/discovery/acquisition")
 replay(s,"fish_finish",req,finished)
 check(s._snapshot().acquisition_history.known_items.size()==11 and not s.view().last_fish_context.reveal_identity,"uncaught no known acquisition")
 var path=folder+"/uncaught.json";check(s.save_game(path).ok,"save uncaught private validation data")
 var loaded=fresh();check(loaded.load_game(path).ok,"uncaught valid saved receipt");replay(loaded,"fish_finish",req,finished)
 near(loaded);var bait_before=loaded._quantity("bait");r=loaded.command("fish_start",{"bait":true})
 check(r.ok and loaded._quantity("bait")==bait_before-1,"explicit bait cost once; separate bait suite proves actual waiting benefit")
 var no_history=L._encode(loaded._snapshot().acquisition_history);check(loaded.command("activity_discard",{"session_id":r.session_id}).ok and L._encode(loaded._snapshot().acquisition_history)==no_history,"discard creates no discovery")
 patch(loaded,func(doc):doc.state.slots=doc.state.slots.filter(func(slot):return slot.id!="rod"))
 reject(loaded,"fish_start",{},"actual rod ownership required")
func test_fullbag_recovery():
 var s=fresh();patch(s,func(doc):
  doc.state.slots=[{"id":"rod","quantity":1,"quality":0}]
  for i in 47:doc.state.slots.append({"id":"turnip_seed","quantity":99,"quality":2 if i==4 else 0}))
 var start=cast(s);var sid=start.session_id;var selected=s._snapshot().fishing_state.active.encounter.species_id;var live=s.fishing_session
 var original=s.ledger.resource_snapshot().slots.duplicate(true)
 reject(s,"fish_free_slot",{"session_id":sid,"slot_index":5,"item_id":"turnip_seed","quality":2,"quantity":99},"cannot discard before actual capacity rejection")
 check(reject(s,"fish_finish",{"session_id":sid},"fullbag finish").error=="inventory_full","actual capacity failure")
 check(s.fishing_session==live and s.view().fishing_context.reveal_identity and s.view().fishing_context.species_id==selected,"same caught identity visible but not acquired")
 var recovery=s.view().fishing_recovery
 check(recovery.available and recovery.candidates.size()==47 and recovery.session_id==sid,"only actual disposable stacks projected")
 var before=s.ledger.to_json();var engine_state=L._encode(live.snapshot());var history=L._encode(s._snapshot().acquisition_history)
 check(not s.save_game(folder+"/active.json").ok and s.ledger.to_json()==before and L._encode(live.snapshot())==engine_state,"blocked storage preserves catch/ledger")
 # Cancelling confirmation is read-only; no host command or silent selection.
 for i in 3:s.view()
 check(s.ledger.to_json()==before,"cancel/read-only candidate viewing changes nothing")
 reject(s,"fish_free_slot",{"session_id":sid,"slot_index":0,"item_id":"rod","quality":0,"quantity":1},"protected rod")
 for args in [{"session_id":sid,"slot_index":5,"item_id":"turnip_seed","quality":2,"quantity":1},{"session_id":sid,"slot_index":5,"item_id":"turnip_seed","quality":0,"quantity":99},{"session_id":"stale","slot_index":5,"item_id":"turnip_seed","quality":2,"quantity":99},{"session_id":sid,"slot_index":true,"item_id":"turnip_seed","quality":2,"quantity":99}]:reject(s,"fish_free_slot",args,"partial/stale/type disposal")
 var req=request(s,{"session_id":sid,"slot_index":5,"item_id":"turnip_seed","quality":2,"quantity":99},"confirmed-full-stack")
 var freed=s.command("fish_free_slot",req);check(freed.ok and not freed.result.has("acquisitions"),"confirmed full stack removal only")
 original.remove_at(5)
 check(L._encode(s.ledger.resource_snapshot().slots)==L._encode(original) and s.fishing_session==live and L._encode(live.snapshot())==engine_state and L._encode(s._snapshot().acquisition_history)==history,"exact duplicate-stack index removed, no catch/first/RNG change")
 replay(s,"fish_free_slot",req,freed)
 check(not s.view().fishing_recovery.available and s.view().fishing_recovery.blocked_reason=="capacity_available","no extra disposal once fish can fit")
 reject(s,"fish_free_slot",{"session_id":sid,"slot_index":1,"item_id":"turnip_seed","quality":0,"quantity":99},"no unnecessary second disposal")
 var finish_req=request(s,{"session_id":sid},"same-catch-retry");var result=s.command("fish_finish",finish_req)
 check(result.ok and result.result.acquisitions[0].item_id==selected and result.result.acquisitions[0].first and s._quantity(selected)==1,"same fish retry enters bag exactly once")
 check(s._snapshot().last_fish.size()==7 and not s._snapshot().last_fish.has("catch_context"),"strict seven-field engine summary")
 var path=folder+"/recovery.json";check(s.save_game(path).ok,"completed recovery durable save")
 var loaded=fresh();check(loaded.load_game(path).ok,"completed recovery reload")
 replay(loaded,"fish_free_slot",req,freed);replay(loaded,"fish_finish",finish_req,result)
 var active=cast(loaded);var live_loaded=loaded.fishing_session;before=loaded.ledger.to_json()
 replay(loaded,"fish_free_slot",req,freed)
 check(loaded.fishing_session==live_loaded and loaded.ledger.to_json()==before,"old disposal never affects different current catch or stack")
 loaded.command("activity_discard",{"session_id":active.session_id})
func test_native_validation():
 var s=fresh();var start=cast(s);var finish=s.command("fish_finish",{"session_id":start.session_id});check(finish.ok,"native catch")
 var path=folder+"/native.json";check(s.save_game(path).ok,"native source receipt saved")
 var victim=fresh();var active=cast(victim);var old=victim.ledger.to_json();var engine=victim.fishing_session
 var patches=[func(g):g.last_fish.treasure=true,func(g):g.last_fish.fight_seconds=999,func(g):g.commands["seq:2"].result.fishing_context.name="伪造",func(g):g.commands["seq:2"].result.erase("fishing_context"),func(g):g.commands["seq:3"].result.erase("action"),func(g):g.commands["seq:3"].result.catch_context.encounter.name="伪造",func(g):g.last_fish.reason=[],func(g):g.fishing_state.last.cast_context.day=999]
 for i in patches.size():
  var bad=folder+"/bad%d.json"%i;write_bad(path,bad,patches[i]);check(not victim.load_game(bad).ok,"bad native context/receipt/summary rejected %d"%i);check(victim.ledger.to_json()==old and victim.fishing_session==engine,"failed load preserves real active minigame")
 # A legacy label is not permission to reclassify source-scoped native receipts.
 var downgrade=folder+"/downgrade.json"
 write_bad(path,downgrade,func(g):
  g.fishing_state.policy_start_seq=4
  g.fishing_state.legacy_boundary={"validator_version":12,"save_id":s._save_id,"committed_seq":3,"source_config_hash":F.LEGACY_CONFIG_HASH,"source_payload_hash":"a".repeat(64)}
  g.fishing_state.last=F.legacy_context();g.fishing_state.last_binding={}
  g.commands["seq:2"].result.erase("start_context");g.commands["seq:2"].result.erase("fishing_context")
  g.commands["seq:3"].result.erase("action");g.commands["seq:3"].result.erase("catch_context"))
 check(not victim.load_game(downgrade).ok and victim.ledger.to_json()==old and victim.fishing_session==engine,"native scoped identity cannot be relabeled historical carp")
 for i in 66:check(s.command("animal_grazing",{"enabled":false}).ok,"actual commands retire last catch receipt")
 var retired=folder+"/retired.json";check(s.save_game(retired).ok,"durable last binding after retirement")
 var reopened=fresh();check(reopened.load_game(retired).ok,"valid retired native outcome reload")
 for i in 3:
  var bad=folder+"/retired_bad%d.json"%i
  var change=[func(g):g.last_fish.treasure=true,func(g):g.last_fish.fight_seconds+=1,func(g):g.fishing_state.last_binding.digest="0".repeat(64)][i]
  write_bad(retired,bad,change);check(not victim.load_game(bad).ok and victim.ledger.to_json()==old and victim.fishing_session==engine,"retired last binding rejects single-field contradictions")
 victim.command("activity_discard",{"session_id":active.session_id})
func test_nine_actual_species():
 var s=fresh();var seen={};var styles={};var base=F.ecology()
 # 2026-11-09 新鱼：农场池塘（farm_pond 对池塘）能钓的、不挑地图和日子的鱼都试一遍。
 var target=base.ordered_ids.filter(func(i): return "pond" in base.species[i].ecology.locations_any and not base.species[i].ecology.has("area") and not base.species[i].ecology.has("day_of_season"))
 # Real day advances and costs; predictive read-only host preparation picks which
 # already-seeded next cast to exercise, never injects a species/seed/reward.
 for day in range(1,86):
  if s.view().minute<540:check(s.advance_time(float(540-s.view().minute)).ok,"actual calendar to09")
  near(s)
  var host_clock=s._domains(s._snapshot()).clock
  var host=s._fishing_host_context(host_clock,"farm_pond")
  var pool=F.Ecology.candidate_pool(base,{"location":"pond","season":host.season,"weather":host.weather,"minute":host.minute,"day":host.day,"available_locations":["pond"],"enabled_species":F.IDS,"verified_gates":{}})
  var remaining=[]
  for id in pool.candidate_ids:
   if not seen.has(id):remaining.append(id)
  for attempt in (0 if remaining.is_empty() else 80):
   var d=s._domains(s._snapshot());var p=F.prepare_context(s._fishing_host_context(d.clock,"farm_pond"),s._save_id,int(s.ledger.resource_snapshot().committed_seq)+1)
   check(p.ok,"actual calendar eligible source pool")
   if not p.ok:break
   var id=p.context.encounter.species_id
   if seen.has(id):
    check(s.command("animal_grazing",{"enabled":false}).ok,"real inert management advances command identity only")
    if attempt>20:break
    continue
   var start=cast(s);var caught=s.fishing_session.snapshot().result;var req=request(s,{"session_id":start.session_id},"fish-%d-%d"%[day,attempt]);var result=s.command("fish_finish",req)
   check(result.ok and result.result.acquisitions[0].item_id==id and result.result.catch_context.encounter.species_id==id,"selected species flows to real result/first/bag")
   check(s._quantity(id)==1 and s._domains(s._snapshot()).progression_view.catalog.has(id),"actual catalog and inventory species")
   check(result.result.acquisitions[0].qualities[0].quality==(1 if caught.perfect else 0) and not result.result.treasure,"explicit provisional quality, no treasure")
   check(result.result.catch_context.encounter.measured_size_cm==null,"no fabricated fish length")
   seen[id]=true;styles[base.species[id].engine_style]=true;replay(s,"fish_finish",req,result)
   remaining.erase(id)
   if remaining.is_empty():break
  if seen.size()>=target.size():break
  if day<85:check(s.command("sleep").ok,"real natural next day")
 check(seen.size()>=mini(5,target.size()) and styles.size()>=2,"several actual pond fish and engine styles exercised")
 for id in seen:
  var quote=Trade.prepare(s,"sell",{"shop_id":"laozhou_fishing","item_id":id,"quality":1,"quantity":1})
  check(quote.ok,"source fish merchant navigation")
  var sale=s.quote_trade("sell",quote.args)
  check(sale.ok and sale.total_price==int(floor(float(base.species[id].source_sale_price)*1.25/2.0)),"source per-fish quality quote")
 var path=folder+"/nine.json";check(s.save_game(path).ok,"all9 saved")
 var loaded=fresh();check(loaded.load_game(path).ok,"all9 current source states reload")
func _initialize():
 DirAccess.make_dir_recursive_absolute(folder)
 test_gates_and_cancel();test_fullbag_recovery();test_native_validation();test_nine_actual_species()
 print("GAME_FISHING_SESSION: %d checks, %d failures; fixtures %s"%[checks,failures,folder]);quit(1 if failures else 0)
