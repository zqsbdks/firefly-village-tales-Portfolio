extends SceneTree
## Real cast/engine/settlement contract. Any resource patch is labeled isolated fixture.
const S=preload("res://runtime/game_session.gd")
const F=preload("res://runtime/game_fishing.gd")
const C=preload("res://runtime/game_config.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://bait_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(value:bool,label:String):
 checks+=1
 if not value:failures+=1;printerr("FAIL: "+label)
func fresh():
 serial+=1;var s=S.new();s.autosave_path=folder+"/auto%d.json"%serial
 check(s.new_game().ok,"new real farm");s.set_player_position(Vector2(1080,550));return s
func req(s,args:Dictionary,label:String):
 var a=args.duplicate(true);a.merge({"request_seq":int(s.ledger.resource_snapshot().committed_seq)+1,"save_id":s._save_id,"operation_id":label});return a
func enc(value):return L._encode(value)
func catch_live(s):
 for i in 5000:
  var v=s.fishing_session.snapshot()
  if v.state=="TERMINAL":break
  if v.state=="BITE":s.fishing_session.pull_hook()
  v=s.fishing_session.snapshot();var pull=v.tension<0.6
  s.fishing_session.advance(0.01,pull and v.swim_direction>=0,pull and v.swim_direction<0)
 check(s.fishing_session.snapshot().result.get("caught",false),"actual minigame caught")
func reject(s,action,args,label):
 var before=s.ledger.to_json();var engine=s.fishing_session;var r=s.command(action,args)
 check(not r.ok,label+" rejected");check(s.ledger.to_json()==before and s.fishing_session==engine,label+" atomic");return r
func test_paired_cast():
 var a=fresh();var path=folder+"/same_before.json";check(a.save_game(path).ok,"real before-cast save")
 var b=fresh();check(b.load_game(path).ok,"same identity/seq independent branch")
 var a_req=req(a,{"bait":false},"plain");var b_req=req(b,{"bait":true},"baited")
 var ar=a.command("fish_start",a_req);var br=b.command("fish_start",b_req)
 check(ar.ok and br.ok,"explicit plain and baited starts")
 if not ar.ok or not br.ok:return
 check(a._quantity("bait")==5 and b._quantity("bait")==4,"only chosen bait branch debits actual one")
 check(a.ledger.resource_snapshot().stamina==298 and b.ledger.resource_snapshot().stamina==298,"same stamina exactly once")
 var ac=a._snapshot().fishing_state.active;var bc=b._snapshot().fishing_state.active
 check(enc(ac.encounter)==enc(bc.encounter) and ac.session_id==bc.session_id,"bait never changes selected fish or cast identity")
 var plain=a.fishing_session._config.duplicate(true);var baited=b.fishing_session._config.duplicate(true)
 check(is_equal_approx(baited.wait_seconds,plain.wait_seconds*0.6),"configured WAIT-only provisional0.6 benefit")
 baited.wait_seconds=plain.wait_seconds;check(enc(plain)==enc(baited),"no hook/tease/fight/quality/treasure tuning change")
 check(not ar.result.fishing_context.bait_used and br.result.fishing_context.bait_used and br.result.fishing_context.bait_wait_multiplier==0.6 and br.result.fishing_context.bait_effect_implemented,"public costs/effect truthful without revealing fish")
 check(not ar.result.fishing_context.reveal_identity and not br.result.fishing_context.reveal_identity and not br.result.has("acquisitions"),"cast is not acquisition or premature identity reveal")
 var before=b.ledger.to_json();var engine=b.fishing_session;var replay=b.command("fish_start",b_req)
 check(replay.ok and replay.replayed and not replay.applied_now and b.ledger.to_json()==before and b.fishing_session==engine,"duplicate start cannot spend or recreate engine")
 var conflict=b_req.duplicate(true);conflict.bait=false;reject(b,"fish_start",conflict,"same sequence changed bait")
 a.fishing_session.advance(0.59);b.fishing_session.advance(0.59)
 check(a.fishing_session.snapshot().state=="WAIT" and b.fishing_session.snapshot().state=="WAIT","before accelerated threshold both wait")
 a.fishing_session.advance(0.01);b.fishing_session.advance(0.01)
 check(a.fishing_session.snapshot().state=="WAIT" and b.fishing_session.snapshot().state=="TEASE","real engine crosses0.6 not1.0")
 a.fishing_session.advance(0.4);check(a.fishing_session.snapshot().state=="TEASE","no-bait remains1.0")
 catch_live(a);catch_live(b)
 check(enc(a.fishing_session.snapshot().result)==enc(b.fishing_session.snapshot().result),"identical fixed fish fight/result after different WAIT duration")
 var finish=req(b,{"session_id":bc.session_id},"finish");var done=b.command("fish_finish",finish);check(done.ok and done.applied_now,"successful baited real catch commit")
 check(b._quantity("bait")==4 and done.result.acquisitions.size()==1 and done.result.acquisitions[0].first,"no second bait debit and real first acquisition")
 var target=folder+"/baited.json";check(b.save_game(target).ok,"baited native14 save")
 var loaded=fresh();check(loaded.load_game(target).ok and loaded.ledger.to_json()==b.ledger.to_json(),"native14 exact reload")
 before=loaded.ledger.to_json();replay=loaded.command("fish_finish",finish)
 check(replay.ok and replay.replayed and not replay.applied_now and loaded.ledger.to_json()==before,"old finish no repeated item/first/bait debit")
 replay=loaded.command("fish_start",b_req);check(replay.ok and replay.replayed and loaded.ledger.to_json()==before,"start replay after reload inert")
 check(loaded._snapshot().last_fish.size()==7,"legacy seven-field summary stays strict")
 a.command("fish_finish",{"session_id":ac.session_id})
func test_failures_and_choice():
 var s=fresh()
 for bait in [null,1,0,0.6,"true",[],{}]:reject(s,"fish_start",{"bait":bait},"strict bait bool")
 s.set_player_position(Vector2(295,330));reject(s,"fish_start",{"bait":true},"out of reach bait")
 s.set_player_position(Vector2(1080,550))
 for i in 5:
  var before=s._quantity("bait");var r=s.command("fish_start",{"bait":true});check(r.ok and s._quantity("bait")==before-1,"actual consumed bait %d"%i)
  if not r.ok:return
  s.fishing_session.cancel();var done=s.command("fish_finish",{"session_id":r.result.session_id})
  check(done.ok and not done.result.caught and not done.result.has("catch_context") and not done.result.has("acquisitions") and s._quantity("bait")==before-1,"cancel no refund/no discovery")
 check(s._quantity("bait")==0,"actual five starts exhausted initial bait")
 var view=s.view().fishing_sites[0]
 check(view.can_cast and not view.can_cast_with_bait and view.bait_blocked_reason=="bait_required" and view.bait_effect_implemented,"separate authoritative available choices")
 reject(s,"fish_start",{"bait":true},"no bait cannot silently fall back")
 var r=s.command("fish_start",{"bait":false});check(r.ok and s._quantity("bait")==0,"explicit no-bait allowed")
 s.fishing_session.pull_hook();var done=s.command("fish_finish",{"session_id":r.result.session_id});check(done.ok and done.result.reason=="early_pull","failed hook has no fabricated refund/acquisition")
func test_fullbag():
 var s=fresh();var doc=JSON.parse_string(s.ledger.to_json())
 # Isolated capacity fixture, not a natural economy claim. Preserve actual rod.
 var slots=[{"id":"rod","quality":0,"quantity":1}]
 for i in 47:slots.append({"id":"bait","quality":0,"quantity":99})
 doc.state.slots=slots;var patched=s._ledger();check(patched.load_json(JSON.stringify(doc)).ok,"explicit fullbag fixture valid");s.ledger=patched
 var start=s.command("fish_start",{"bait":true});check(start.ok,"full bag baited cast")
 catch_live(s);var sid=start.result.session_id;var before=s.ledger.to_json();var bait=s._quantity("bait");var engine=s.fishing_session
 var failed=req(s,{"session_id":sid},"failed_fullbag");var r=s.command("fish_finish",failed)
 check(not r.ok and r.error=="inventory_full" and s.ledger.to_json()==before and s.fishing_session==engine,"failed award keeps same cast and bait debit")
 check(not s.save_game(folder+"/active.json").ok and s.ledger.to_json()==before,"active caught save still forbidden")
 var candidates=s.view().fishing_recovery.candidates;check(not candidates.is_empty(),"explicit recovery candidates")
 var selected=candidates.back();var disposal={"session_id":sid,"slot_index":selected.slot_index,"item_id":selected.item_id,"quality":selected.quality,"quantity":selected.quantity}
 var freed=s.command("fish_free_slot",disposal);check(freed.ok and s.fishing_session==engine,"confirmed entire stack frees slot, not a new cast")
 check(not s.command("fish_finish",failed).ok,"old failed seq now conflicts after recovery")
 var done=s.command("fish_finish",{"session_id":sid});check(done.ok and done.result.acquisitions.size()==1,"same caught fish finally acquired")
 check(s._quantity("bait")==bait-selected.quantity,"finish never consumes another bait after fullbag retry")
func test_malformed_native():
 var s=fresh();var r=s.command("fish_start",{"bait":true});s.fishing_session.cancel();check(s.command("fish_finish",{"session_id":r.result.session_id}).ok,"native uncaught fixture")
 var path=folder+"/valid.json";check(s.save_game(path).ok,"valid native fixture written")
 var original=JSON.parse_string(FileAccess.get_file_as_string(path));var victim=fresh();check(victim.command("fish_start",{"bait":false}).ok,"active recipient")
 var before=victim.ledger.to_json();var engine=victim.fishing_session
 var patches=[func(g):g.fishing_state.last.bait.used=false,func(g):g.fishing_state.last.bait.wait_multiplier=1,func(g):g.fishing_state.last.bait.used=[],func(g):g.fishing_state.last.version=1,func(g):g.fishing_state.bait_policy_start_seq=4,func(g):g.fishing_state.bait_boundary=[],func(g):g.commands["seq:2"].result.start_context.bait.used=false,func(g):g.commands["seq:2"].result.fishing_context.bait_used=false,func(g):g.commands["seq:3"].result.catch_context.bait.provisional=false]
 for i in patches.size():
  var bad=original.duplicate(true);var payload=JSON.parse_string(bad.payload);patches[i].call(payload.state.domains.game);bad.payload=JSON.stringify(payload);bad.checksum=bad.payload.sha256_text()
  var target=folder+"/bad%d.json"%i;var file=FileAccess.open(target,FileAccess.WRITE);file.store_string(JSON.stringify(bad));file.close()
  check(not victim.load_game(target).ok and victim.ledger.to_json()==before and victim.fishing_session==engine,"bad bait/cutover metadata rejects preserving active %d"%i)
 victim.command("activity_discard",{"session_id":victim._snapshot().active_fish})
func _initialize():
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
 test_paired_cast();test_failures_and_choice();test_fullbag();test_malformed_native()
 print("GAME_FISHING_BAIT: %d checks, %d failures; %s"%[checks,failures,folder]);quit(1 if failures else 0)
