extends SceneTree
## Real host operations; explicitly labeled inventory fixtures only for failure boundaries.
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const Trade=preload("res://tests/support/game_test_trade.gd")
const L=preload("res://core/inventory_ledger.gd")
const Farm=preload("res://core/farming_domain.gd")
const F=preload("res://runtime/game_fishing.gd")
const Fish=preload("res://tests/support/game_test_fishing.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_acquisition_host_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func fresh():
 serial+=1;var s=S.new();s.autosave_path=folder+"/auto%d.json"%serial;check(s.new_game().ok,"new real farm");return s
func run(s,action,args={}):
 var r=Trade.command(s,action,args);check(r.get("ok",false),action+" "+str(r));return r
func request(s,args:Dictionary,label:String):
 var a=args.duplicate(true);a.merge({"operation_id":label,"request_seq":s.view().next_request_seq,"save_id":s._save_id});return a
func patch(s,fn:Callable):
 var doc=JSON.parse_string(s.ledger.to_json());fn.call(doc);var candidate=s._ledger();check(candidate.load_json(JSON.stringify(doc)).ok,"explicit valid inventory fixture");s.ledger=candidate
func events(r)->Array:return r.get("result",{}).get("acquisitions",[])
func valid(s,r):
 check(r.ok and r.applied_now,"new success receipt")
 check(s._acquisition().valid_events(events(r),s._snapshot().acquisition_history,s._save_id,int(r.request_seq)),"actual typed events valid against committed history")
func replay(s,action,args,result):
 var before=s.ledger.to_json();var r=s.command(action,args)
 check(r.ok and r.get("replayed",false) and not r.applied_now,"historical result not animated")
 check(L._encode(r.result)==L._encode(JSON.parse_string(JSON.stringify(result.result))) and s.ledger.to_json()==before,"historical acquisition receipt exact and inert")
## 2026-11-10 新鱼表里四星的鱼用下面的简单拉线法钓不上（离线模拟开局农场池塘 600 竿：一到三星 574 竿全钓上，四星 26 竿全没钓上），
## 碰上就偶发失败。开竿前先只读预判下一竿上钩的鱼（和开竿用同一个准备函数），不是一、二星就用一条不相干的管理命令
## 把命令序号往后推一格再看。不改鱼、不改随机数。
func easy_fish(s):
 Fish.prepare(s)
 for i in 30:
  var p=s._prepare_fishing(s._domains(s._snapshot()).clock,"farm_pond",int(s.ledger.resource_snapshot().committed_seq)+1,false)
  if not p.ok:check(false,"predict next cast "+str(p));return
  if int(F.ecology().species[p.context.encounter.species_id].difficulty_stars)<=2:return
  run(s,"animal_grazing",{"enabled":false})
 check(false,"easy fish within 30 casts")
func catch_fish(s):
 easy_fish(s);var start=run(s,"fish_start")
 for i in 1000:
  if s.fishing_session.snapshot().state=="BITE":break
  s.fishing_session.advance(.01)
 check(s.fishing_session.snapshot().state=="BITE","real fish bite")
 s.fishing_session.pull_hook()
 for i in 2000:
  var f=s.fishing_session.snapshot()
  if f.state=="TERMINAL":break
  var pull=f.tension<.60;s.fishing_session.advance(.01,pull and f.swim_direction>=0,pull and f.swim_direction<0)
 check(s.fishing_session.snapshot().result.get("caught",false),"actual fishing catch")
 return start
func test_real_items():
 var s=fresh();var history=s._snapshot().acquisition_history
 check(history.known_items.size()==11 and history.known_insects.is_empty() and history.uncertain_items.is_empty(),"starting gifts silent known, no uncertain newgame")
 var prepared=Trade.prepare(s,"buy",{"item_id":"fiber","quantity":2});check(prepared.ok,"real workshop gate")
 var req=request(s,prepared.args,"first-fiber");var first=s.command("buy",req);valid(s,first)
 check(events(first).size()==1 and events(first)[0].item_id=="fiber" and events(first)[0].quantity==2 and events(first)[0].first,"actual purchase one grouped first")
 replay(s,"buy",req,first)
 var next=run(s,"buy",{"item_id":"fiber","quantity":3});valid(s,next)
 check(not events(next)[0].first and events(next)[0].quantity==3,"repeated pickup still emits short-stow event")
 # 2026-11-09 开局就会合成的肥料是草木灰（木材 3 → 5 份）。
 var ash=C.item_id_by_name("草木灰")
 run(s,"buy",{"item_id":"wood","quantity":3})
 var craft=run(s,"craft",{"recipe_id":ash});valid(s,craft)
 check(events(craft).size()==1 and events(craft)[0].item_id==ash and events(craft)[0].quantity==5 and events(craft)[0].first,"craft true output, no fake acquired consumed materials")
 check(s._quantity("fiber")==5 and s._quantity("wood")==0 and s._quantity(ash)==5,"actual craft resource debits/grant")
 var bought_again=run(s,"buy",{"item_id":"fiber","quantity":1});check(not events(bought_again)[0].first,"consumed previous item remains known")
 var sold=run(s,"sell",{"shop_id":"azhu_workshop","item_id":"fiber","quantity":1});check(events(sold).is_empty(),"zero-price sale does not acquire items")
 check(s._snapshot().acquisition_history.known_items.has("fiber"),"sold item first history retained")
 var path=folder+"/items.json";check(s.save_game(path).ok,"persist successful history")
 var loaded=fresh();check(loaded.load_game(path).ok,"native12 reload")
 replay(loaded,"buy",req,first)
 check(not events(run(loaded,"buy",{"item_id":"fiber","quantity":1}))[0].first,"reload cannot repeat first")
 var before=loaded.ledger.to_json();check(not loaded.save_game(folder+"/missing/manual.json").ok and loaded.ledger.to_json()==before,"manual save failure leaves already committed resource/history intact")
 check(loaded._snapshot().acquisition_history.known_items.has("fiber"),"manual failure no selective history rollback")
func test_harvest_and_food():
 var s=fresh();run(s,"till",{"plot_id":"plot_01"});run(s,"sow",{"plot_id":"plot_01"})
 for i in 4:run(s,"water",{"plot_id":"plot_01"});run(s,"sleep")
 var req=request(s,{"plot_id":"plot_01"},"actual-harvest");var r=s.command("harvest",req);valid(s,r)
 check(events(r).size()==1 and events(r)[0].item_id==r.result.harvest.product and events(r)[0].quantity==r.result.harvest.quantity and L._encode(events(r)[0].qualities)==L._encode([{"quality":r.result.harvest.quality,"quantity":r.result.harvest.quantity}]) and events(r)[0].first,"real harvest event exact RNG item/quality/count")
 replay(s,"harvest",req,r)
 # 2026-11-09 默认料理是味噌汤（味噌 1 + 芜菁 1）。
 var miso=C.item_id_by_name("味噌")
 var cooked=fresh();patch(cooked,func(doc):
  doc.state.slots.append({"id":"turnip","quality":0,"quantity":1})
  doc.state.slots.append({"id":miso,"quality":0,"quantity":1}))
 var meal=run(cooked,"cook");valid(cooked,meal)
 check(events(meal).size()==1 and events(meal)[0].item_id=="miso_soup" and events(meal)[0].first and cooked._quantity("turnip")==0 and cooked._quantity(miso)==0,"explicit input fixture cook grants one actual miso soup")
 var eat=run(cooked,"till",{"plot_id":"plot_01"});check(events(eat).is_empty(),"stamina spending not item acquisition")
 eat=run(cooked,"eat",{"item_id":"miso_soup","quality":0});check(events(eat).is_empty() and cooked._quantity("miso_soup")==0,"eating never plays acquisition")
func test_fishing():
 var s=fresh();var cast=catch_fish(s);var req=request(s,{"session_id":cast.session_id},"first-fish")
 var result=s.command("fish_finish",req);valid(s,result)
 check(events(result).size()==1 and events(result)[0].item_id==s._snapshot().fishing_state.last.encounter.species_id and events(result)[0].first and events(result)[0].quantity==1,"only actual caught fish enters inventory")
 check(not s._snapshot().last_fish.has("acquisitions") and s._valid_fish_fields(s._snapshot().last_fish),"strict fish summary remains separate from animation receipt")
 replay(s,"fish_finish",req,result)
 var blocked=fresh();patch(blocked,func(doc):
  doc.state.slots=[]
  for i in 48:doc.state.slots.append({"id":"turnip_seed","quality":0,"quantity":99}))
 patch(blocked,func(doc):doc.state.slots[0]={"id":"rod","quantity":1,"quality":0})
 cast=catch_fish(blocked);var selected=blocked._snapshot().fishing_state.active.encounter.species_id;var before=blocked.ledger.to_json();var actual=blocked.fishing_session
 var failed=blocked.command("fish_finish",{"session_id":cast.session_id})
 check(not failed.ok and events(failed).is_empty() and blocked.ledger.to_json()==before and blocked.fishing_session==actual,"fullbag caught fish atomic, live session preserved")
 check(not blocked._snapshot().acquisition_history.known_items.has(selected),"failed fish never marks species item first")
 var discard=run(blocked,"activity_discard",{"session_id":cast.session_id});check(events(discard).is_empty() and not blocked._snapshot().acquisition_history.known_items.has(selected),"discard/cancel no acquisition")
func test_actual_insects():
 var s=fresh();var seen={};var caught=0
 for day in 3:
  for point in s.view().capture_points:
   if not point.available:continue
   s.set_player_position(Vector2(point.position[0],point.position[1]))
   var req=request(s,{"point_id":point.id},"net-%d-%s"%[day,point.id]);var r=s.command("capture",req)
   check(r.ok,"actual net attempt")
   if r.result.capture.caught:
    caught+=1;valid(s,r);var e=events(r)[0];var actual=s._snapshot().insects.bugs[r.insect_id]
    check(events(r).size()==1 and e.kind=="insect" and e.species==actual.species and e.first==not seen.has(actual.species) and e.quantity==1 and L._encode(e.qualities)==L._encode([{"quality":0,"quantity":1}]),"capture actual species not UID/quality key")
    check(not e.has("item_id"),"insect never fabricated as bag item")
    seen[actual.species]=true;replay(s,"capture",req,r)
   else:check(events(r).is_empty(),"paid missed capture no event/first")
  if day<2:run(s,"sleep")
 check(caught>0 and seen.size()>0,"real generated insects exercised")
 var before=s.ledger.to_json();var saved=folder+"/bugs.json";check(s.save_game(saved).ok,"insect first history persisted")
 var loaded=fresh();check(loaded.load_game(saved).ok and L._encode(loaded._snapshot().acquisition_history)==L._encode(s._snapshot().acquisition_history),"native restore preserves species first history")
 check(s.ledger.to_json()==before,"saving doesn't animate/reaward")
func test_mutant_quality_and_tool_net():
 # Explicit mature-plot/seed fixtures exercise the real source-rate RNG, never production grants.
 var mature={"tilled":true,"crop":"turnip","growth":4,"watered":true,"withered":false,"empty_nights":0,"fertilizer":"none","regrowing":false,"regrow_progress":0}
 var picks={}
 for i in 2048:
  var farm=Farm.new();farm.configure(C.crops(),C.fertilizers(),C.plots(),71)
  var state=farm.snapshot();state.serial=i;state.plots.plot_01=mature.duplicate(true)
  check(farm.load_snapshot(state).ok,"bounded source-rate harvest fixture")
  var result=farm.harvest("plot_01")
  # 2026-11-11 照原件恢复了变异作物（主管定，农牧检查报告第一节第 2 条）：普通、紫星品质和变异是三种结果。
  var key="mutant" if result.mutated else "normal%d"%int(result.quality)
  if key in ["mutant","normal0","normal3"] and not picks.has(key):picks[key]=i
  if picks.has_all(["mutant","normal0","normal3"]):break
 check(picks.has_all(["mutant","normal0","normal3"]),"real RNG includes normal0/normal3/distinct mutant")
 if not picks.has_all(["mutant","normal0","normal3"]):return
 var s=fresh()
 for key in ["normal0","normal3","mutant"]:
  patch(s,func(doc):
   doc.state.domains.game.farm.seed="71";doc.state.domains.game.farm.serial=picks[key]
   doc.state.domains.game.farm.plots.plot_01=mature.duplicate(true))
  var req=request(s,{"plot_id":"plot_01"},key);var r=s.command("harvest",req);valid(s,r)
  check(events(r).size()==1 and events(r)[0].first==(key!="normal3"),"same item new quality is repeat; distinct mutation ID first")
  check(events(r)[0].item_id==("mutant_turnip" if key=="mutant" else "turnip") and int(events(r)[0].qualities[0].quality)==(0 if key=="normal0" else 3),"real normal purple vs mutant purple identities remain separate")
  replay(s,"harvest",req,r)
 var cows=fresh();patch(cows,func(doc):doc.state.money=20000) # Explicit economy boundary fixture only.
 var cow=run(cows,"animal_buy",{"species":"cow"});check(events(cow).is_empty(),"animal purchase not a fabricated inventory pickup")
 run(cows,"animal_grazing",{"enabled":false});run(cows,"animal_feed",{"quantity":1});run(cows,"sleep")
 var tool=run(cows,"buy",{"item_id":"milker"});check(events(tool).size()==1 and events(tool)[0].item_id=="milker" and events(tool)[0].first,"actual bought tool gets real acquisition")
 var milk=run(cows,"animal_collect",{"animal_id":cow.animal_id});valid(cows,milk)
 check(events(milk).size()==1 and events(milk)[0].item_id=="milk" and events(milk)[0].first and cows._quantity("milker")==1,"tool debit/return net0 never produces extra acquisition")
 run(cows,"animal_feed",{"quantity":1});run(cows,"sleep")
 var again=run(cows,"animal_collect",{"animal_id":cow.animal_id});valid(cows,again)
 check(events(again).size()==1 and events(again)[0].item_id=="milk" and not events(again)[0].first,"later actual animal product short stow")
func _initialize():
 DirAccess.make_dir_recursive_absolute(folder)
 test_real_items();test_harvest_and_food();test_fishing();test_actual_insects();test_mutant_quality_and_tool_net()
 print("GAME_ACQUISITION_SESSION: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
