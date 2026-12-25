extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
## Explicit isolated inventory/seed fixtures test quality/policy boundaries, never a grant API.
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const P=preload("res://runtime/game_progression.gd")
const F=preload("res://core/farming_domain.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_v11_host_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(v:bool,label:String):
 checks+=1
 if not v: failures+=1; push_error(label)
func fresh():
 serial+=1; var s=S.new(); s.autosave_path=folder+"/auto%d.json"%serial
 check(s.new_game().ok,"new host")
 while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
 return s
func approach(s,id="npc.fujino_sohei"):
 for n in s.view().characters:
  if n.id==id: s.set_player_position(Vector2(n.position[0],n.position[1]))
func patch(s,apply:Callable):
 var doc=JSON.parse_string(s.ledger.to_json()); apply.call(doc)
 var next=s._ledger(); check(next.load_json(JSON.stringify(doc)).ok,"valid isolated ledger fixture"); s.ledger=next
func intent(s,args:Dictionary,label:String):
 var a=args.duplicate(true); a.merge({"operation_id":label,"request_seq":s.view().next_request_seq,"save_id":s.view().save_id}); return a
func reject(s,args,label):
 var before=s.ledger.to_json(); var r=s.command("gift",args)
 check(not r.ok,label+" rejects"); check(s.ledger.to_json()==before,label+" atomic")
func quantity(s,id,quality):
 var total=0
 for slot in s.ledger.resource_snapshot().slots:
  if slot.id==id and slot.quality==quality: total+=int(slot.quantity)
 return total
func skill(s,id):
 for v in s.view().progression.skills:
  if v.id==id: return v.xp
 return -1
func mature(crop):
 var total=0
 for days in C.crops()[crop].stage_days: total+=int(days)
 return {"tilled":true,"crop":crop,"growth":total,"watered":true,"withered":false,"empty_nights":0,"fertilizer":"none","regrowing":false,"regrow_progress":0}
func mutant_serial(crop):
 var f=F.new(); f.configure(C.crops(),C.fertilizers(),C.plots(),71,C.crops()[crop].seasons[0])
 for i in 2048:
  var state=f.snapshot(); state.seed="71"; state.serial=i; state.plots.plot_01=mature(crop)
  if not f.load_snapshot(state).ok: return -1
  var result=f.harvest("plot_01")
  if result.ok and result.mutated: return i
 return -1
func _initialize():
 DirAccess.make_dir_recursive_absolute(folder)
 var s=fresh()
 var before=s.ledger.to_json()
 var initial=s.gift_candidates("npc.fujino_sohei")
 check(initial.ok and initial.blocked_reason=="npc_out_of_reach","projection actual reach")
 # 2026-11-09 礼物规则（tools/data/villager_gifts.py）把钓具、饲料、虫食也列成能送的类别：开局的水、种子不能送，蚯蚓、干草、嫩桑叶能送。
 var start_ids=initial.items.map(func(i): return str(i.item_id)); start_ids.sort()
 check(start_ids==["bait","hay","leaf_feed"],"starting water/seeds are not gifts; bait, hay and leaf feed are")
 for value in [null,[],{},true,1,"neighbor"]:
  check(not s.gift_candidates(value).ok,"strict candidate NPC")
 check(s.ledger.to_json()==before,"projection does not mutate ledger")
 approach(s)
 initial=s.gift_candidates("npc.fujino_sohei")
 check(initial.available and initial.items[0].can_gift and initial.quantity_per_gift==1,"approach enables candidate")
 initial.items[0].quantity=999; initial.items.clear()
 check(s.gift_candidates("npc.fujino_sohei").items.filter(func(i): return i.item_id=="hay")[0].quantity==4,"defensive projection")
 for item in ["water","turnip_seed","potato_seed","fertilizer_normal","hoe","net"]:
  check(not s._gift_allowed(item),"conservative exclusion "+item)
  reject(s,{"npc_id":"npc.fujino_sohei","item_id":item},"excluded "+item)
 # 2026-11-09 新物品：没有变异作物、大号鸡蛋、通用料理了，换成土豆、味噌汤。
 for item in ["turnip","potato","cherry","fish","egg","milk","wool","wood","fiber","hay","insect_jelly","miso_soup","cabbage","bait","leaf_feed"]:
  check(s._gift_allowed(item),"shared eligibility "+item)
 for item in C.items():
  var meta=S.Economy.item_metadata(item); var cats=C.gift_policy().categories
  check(s._gift_allowed(item)==(str(meta.get("cls","")) in cats or str(meta.get("category","")) in cats or item in C.gift_policy().items),"complete eligibility matches exact policy "+item)
 for value in [null,[],{},1,true]:
  check(not s._gift_allowed(value),"strict gift predicate type")
  reject(s,{"npc_id":"npc.fujino_sohei","item_id":value},"strict item")
 # Quality-specific payment and rounding through real Social core; no UI preferences.
 # 2026-11-09 起礼物喜好开发定（tools/data/villager_gifts.py）：按村长对这几样的档位和五档数值算（木材、纤维是全村都讨厌的生材料）。
 for row in [["cabbage"],["fish"],["fiber"],["insect_jelly"],["wood"],["miso_soup"],["potato"],["egg"]]:
  row.append(S.Village.Social.GIFT_VALUES[S.Village.gift_tier("npc.fujino_sohei",row[0])])
  for quality in 4:
   var q=fresh(); approach(q)
   patch(q,func(doc):
    doc.state.slots.append({"id":row[0],"quality":quality,"quantity":2})
    doc.state.slots.append({"id":row[0],"quality":quality,"quantity":1}))
   var projected=q.gift_candidates("npc.fujino_sohei"); var found={}
   for item in projected.items:
    if item.item_id==row[0] and item.quality==quality: found=item
   check(not found.is_empty() and found.quantity==3 and found.can_gift,"aggregate duplicate actual-quality stacks")
   var req=intent(q,{"npc_id":"npc.fujino_sohei","item_id":row[0],"quality":quality},"gift")
   var result=q.command("gift",req)
   var expected=int(floor(float(row[1])*[1.0,1.15,1.3,1.5][quality]))
   check(result.ok and result.result.gain==expected,"source preference and quality "+str(row)+str(quality))
   check(quantity(q,row[0],quality)==2,"one exact quality paid")
   before=q.ledger.to_json(); var replay=q.command("gift",req)
   check(replay.get("replayed",false) and q.ledger.to_json()==before,"exact gift retry inert")
   check(not q.command("gift",intent(q,{"npc_id":"npc.fujino_sohei","item_id":row[0],"quality":quality},"gift_again")).ok,"a second gift the same day is refused")
   check(q.gift_candidates("npc.fujino_sohei").blocked_reason=="gift_daily_limit","projection daily quota")
   reject(q,{"npc_id":"npc.fujino_sohei","item_id":row[0],"quality":quality},"new request daily quota")
 # Wrong quality cannot consume ordinary item; other NPC allowance remains independent.
 var exact=fresh(); approach(exact)
 reject(exact,{"npc_id":"npc.fujino_sohei","item_id":"hay","quality":3},"missing selected quality")
 check(exact.gift_candidates("npc.fujino_sohei").available and exact._quantity("hay")==4,"failed gift no quota/cost")
 check(exact.command("gift",{"npc_id":"npc.fujino_sohei","item_id":"hay"}).ok,"actual hay gift")
 approach(exact,"npc.kuze_moriichi"); check(exact.gift_candidates("npc.kuze_moriichi").available,"independent NPC allowance")
 check(FishSite.start(exact).ok,"active activity starts")
 check(exact.gift_candidates("npc.kuze_moriichi").blocked_reason=="session_active","activity disables gift projection")
 # All 34 metadata records: 11 available/23 unknown names, no source-impossible claim.
 var known=0; var unknown=0
 for crop in C.crops():
  for fertilizer in C.fertilizers():
   var m=s.mutation_info(crop,fertilizer)
   check(m.ok and m.fertilizer_chance==C.fertilizers()[fertilizer].mutation_chance,"actual fertilizer chance")
   check(m.roll_timing=="harvest_not_daily" and not m.failed_commit_rerolls and m.mutant_quality==3 and m.mutant_quantity==1,"actual roll contract")
  var m=s.mutation_info(crop)
  if m.source_name_known:
   known+=1; check(m.runtime_variant_available and C.items().has(m.mutant_item_id) and m.mutant_name==C.items()[m.mutant_item_id].name,"known variant identity")
  else:
   unknown+=1; check(false,"every crop has a mutant (%s)"%crop)
 # 2026-11-11 照原件恢复变异作物（主管定）：每种作物都有“变异××”，默认 1%。
 check(known==C.crops().size() and unknown==0,"every crop in the new table has a mutant variant")
 check(not s.mutation_info([],"none").ok and not s.mutation_info("turnip",{}).ok,"strict mutation metadata inputs")
 # Pure adapter optional-map validation + original three-field hash compatibility.
 var base=P.sample_configuration(); var old=P.new(); check(old.configure(base,"old").ok,"old three-field config supported")
 check(old.initial_snapshot().config_hash==L._encode(base).sha256_text(),"absent optional map keeps exact old hash")
 var config=C.progression()
 for value in [null,[],1,true,"x"]:
  var bad=config.duplicate(true); bad.mutation_templates=value; var p=P.new()
  check(not p.configure(bad,"bad").ok,"reject map bad type")
 # Ordinary purple crop is NOT a mutant identity, even at the same visual quality.
 var ordinary=P.new(); check(ordinary.configure(config,"ordinary-purple").ok,"ordinary purple bridge")
 var normal=ordinary.plan_observation(ordinary.initial_snapshot(),1,"harvest",{"id":"turnip","quality":3,"quantity":1,"mutated":false},{"day":1})
 check(normal.ok,"ordinary purple crop accepted without mutation flag")
 var normal_view=ordinary.inspect(normal.candidate).view
 check(normal_view.xp.farming==14 and normal_view.diary["1"]["harvest:turnip"].template=="practice_harvest","ordinary purple keeps XP14 and generic diary")
 check(not ordinary.plan_observation(ordinary.initial_snapshot(),1,"harvest",{"id":"turnip","quality":3,"quantity":1,"mutated":true},{"day":1}).ok,"normal item cannot claim mutation diary/bonus")
 # Every existing variant has exact pure-observer mapping; spring host harvests use real source-rate RNG.
 for crop in C.crops():
  if C.crops()[crop].mutant=="": continue
  var bridge=P.new(); check(bridge.configure(C.progression(),"all-known-mutants").ok,"known-mutant bridge")
  var mutant=C.crops()[crop].mutant
  var observed=bridge.plan_observation(bridge.initial_snapshot(),1,"harvest",{"id":mutant,"quality":3,"quantity":1,"mutated":true},{"day":1})
  check(observed.ok,"all known mutants accepted as exact observation")
  var shown=bridge.inspect(observed.candidate)
  check(shown.ok and shown.view.diary["1"]["harvest:"+mutant].template==C.progression().mutation_templates[mutant].template,"all known mutants exact template")
  for outcome in [{"id":mutant,"quality":2,"quantity":1,"mutated":true},{"id":mutant,"quality":3,"quantity":2,"mutated":true},{"id":mutant,"quality":3,"quantity":1,"mutated":false}]:
   check(not bridge.plan_observation(bridge.initial_snapshot(),1,"harvest",outcome,{"day":1}).ok,"mutant observation cannot forge quality/count/flag")
  if not "spring" in C.crops()[crop].seasons: continue
  var q=fresh(); var pick=mutant_serial(crop); check(pick>=0,"source-rate deterministic mutation found")
  if pick<0: continue
  patch(q,func(doc):
   doc.state.domains.game.farm.seed="71"; doc.state.domains.game.farm.serial=pick
   doc.state.domains.game.farm.plots.plot_01=mature(crop))
  var req=intent(q,{"plot_id":"plot_01"},"named-mutant")
  var result=q.command("harvest",req); check(result.ok and result.result.harvest.mutated,"actual mutated harvest")
  var id=C.crops()[crop].mutant; var diary=q.view().progression.diary.today
  check(diary.size()==1 and diary[0].mutated and diary[0].item_id==id and diary[0].quality==3 and diary[0].text.contains(C.items()[id].name) and diary[0].text.contains("紫星"),"specific mutation diary")
  check(skill(q,"farming")==24 and quantity(q,id,3)==1,"existing XP24 and one purple item unchanged")
  before=q.ledger.to_json(); check(q.command("harvest",req).get("replayed",false) and q.ledger.to_json()==before,"diary exact replay inert")
  check(q.command("sleep").ok,"close named diary")
  var page=q.view().progression.diary.pages[0].entries
  check(page==diary,"closed diary retains exact variant text/metadata")
  var path=folder+"/mutant_"+crop+".json"; check(q.save_game(path).ok,"save named diary")
  var loaded=S.new(); check(loaded.load_game(path).ok and loaded.view().progression.diary.pages[0].entries==page,"reload named diary")
 print("GAME_SOCIAL_MUTATION_HOST: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
