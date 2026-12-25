extends SceneTree
## Read-only prediction advances actual harmless command identities; no seed/species grants.
const S=preload("res://runtime/game_session.gd")
const F=preload("res://runtime/game_fishing.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var folder="user://gg_fish_repeats_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(v:bool,label:String):
 checks+=1
 if not v:failures+=1;printerr("FAIL: "+label)
func selected(s,id:String):
 s.set_player_position(Vector2(1080,550))
 for i in 128:
  var d=s._domains(s._snapshot());var prepared=F.prepare_context(s._fishing_host_context(d.clock,"farm_pond"),s._save_id,int(s.ledger.resource_snapshot().committed_seq)+1)
  if prepared.ok and prepared.context.encounter.species_id==id:return
  check(s.command("animal_grazing",{"enabled":false}).ok,"actual harmless identity advance")
 check(false,"bounded desired eligible species")
func caught(s,id:String,imperfect:bool=false)->Dictionary:
 selected(s,id);var start=s.command("fish_start",{"bait":false});check(start.ok,"actual selected cast")
 var fighting=0.0
 for i in 4000:
  var f=s.fishing_session.snapshot()
  if f.state=="TERMINAL":break
  if f.state=="BITE":s.fishing_session.pull_hook()
  f=s.fishing_session.snapshot()
  var wrong=imperfect and f.state=="FIGHT" and fighting<3.0
  var pull=f.tension<(.85 if imperfect else .60)
  s.fishing_session.advance(.01, f.swim_direction<0 if wrong else pull and f.swim_direction>=0, f.swim_direction>=0 if wrong else pull and f.swim_direction<0)
  if f.state=="FIGHT":fighting+=.01
 var terminal=s.fishing_session.snapshot().result
 check(terminal.get("caught",false),"real engine caught")
 check(terminal.perfect!=imperfect,"real control performance quality, not injected quality")
 var req={"session_id":start.session_id,"operation_id":"fish-repeat-%d"%int(s.ledger.resource_snapshot().committed_seq+1),"request_seq":s.ledger.resource_snapshot().committed_seq+1,"save_id":s._save_id}
 var r=s.command("fish_finish",req);check(r.ok,"real atomic finish")
 return {"receipt":r,"request":req}
func _initialize():
 DirAccess.make_dir_recursive_absolute(folder)
 var s=S.new();check(s.new_game().ok,"new");s.autosave_path=folder+"/auto.json"
 # 2026-11-09 新鱼：按开局这会儿池塘的鱼池挑一条非鲤鱼。
 var medaka="";var eco=F.ecology()
 s.set_player_position(Vector2(1080,550))
 var host=s._fishing_host_context(s._domains(s._snapshot()).clock,"farm_pond")
 var pool=F.Ecology.candidate_pool(eco,{"location":"pond","season":host.season,"weather":host.weather,"minute":host.minute,"day":host.day,"available_locations":["pond"],"enabled_species":F.IDS})
 for id in pool.get("candidate_ids",[]):
  if medaka=="" and id!="fish":medaka=id
 check(medaka!="","a spring pond fish besides carp")
 var other=caught(s,medaka)
 check(other.receipt.result.acquisitions[0].first,"actual noncarp first")
 var task=s.command("quest_accept",{"quest_id":"practice_carp"});check(task.ok,"accept actual carp practice")
 var before=s.ledger.to_json();var rejected=s.command("quest_claim",{"instance_id":task.instance_id})
 check(not rejected.ok and rejected.error=="carp_catalog_required" and s.ledger.to_json()==before,"other species cannot satisfy named carp practice")
 check(not s.view().progression.quests[0].can_claim,"projection matches exact carp gate")
 var first=caught(s,"fish")
 check(first.receipt.result.acquisitions[0].first and first.receipt.result.acquisitions[0].qualities[0].quality==1,"first actual carp q1")
 check(s.view().progression.quests[0].can_claim,"actual carp unlocks existing practice condition")
 var claimed=s.command("quest_claim",{"instance_id":task.instance_id});check(claimed.ok,"same provisional reward, no new fish rewards")
 var saved=folder+"/first.json";check(s.save_game(saved).ok,"save first species")
 var loaded=S.new();check(loaded.load_game(saved).ok,"reload same first provenance")
 var second=caught(loaded,"fish",true);var e=second.receipt.result.acquisitions[0]
 check(e.item_id=="fish" and not e.first and e.quantity==1 and e.qualities[0].quality==0,"same species new quality is repeat not first")
 var counts={}
 for slot in loaded.ledger.resource_snapshot().slots:
  if slot.id=="fish":counts[str(int(slot.quality))]=int(slot.quantity)
 check(counts=={"0":1,"1":1},"two actual quality-specific fish stacks")
 before=loaded.ledger.to_json();var replay=loaded.command("fish_finish",second.request)
 check(replay.ok and replay.replayed and not replay.applied_now and loaded.ledger.to_json()==before,"repeat receipt cannot repeat acquisition/XP")
 # A retained native caught repeat still requires its actual physical event.
 var repeat_path=folder+"/repeat.json";check(loaded.save_game(repeat_path).ok,"persist real repeat receipt")
 var bad=JSON.parse_string(FileAccess.get_file_as_string(repeat_path));var payload=JSON.parse_string(bad.payload)
 payload.state.domains.game.commands["seq:%d"%int(second.request.request_seq)].result.erase("acquisitions")
 bad.payload=JSON.stringify(payload);bad.checksum=bad.payload.sha256_text();var file=FileAccess.open(folder+"/missing_repeat_event.json",FileAccess.WRITE);file.store_string(JSON.stringify(bad));file.close()
 var victim=S.new();victim.new_game();victim.set_player_position(Vector2(1080,550));check(victim.command("fish_start").ok,"live recipient for missing-repeat-event load")
 var stable=victim.ledger.to_json();var live=victim.fishing_session
 check(not victim.load_game(folder+"/missing_repeat_event.json").ok and victim.ledger.to_json()==stable and victim.fishing_session==live,"native caught repeat cannot omit actual acquisition metadata")
 print("GAME_FISHING_REPEATS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
