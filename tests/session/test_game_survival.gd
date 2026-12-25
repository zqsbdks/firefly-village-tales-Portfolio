extends SceneTree
const Catch=preload("res://tests/support/game_test_insects.gd")
const Session=preload("res://runtime/game_session.gd")
const Survival=preload("res://runtime/game_survival.gd")
const Config=preload("res://runtime/game_config.gd")
const Clock=preload("res://core/world_clock.gd")
const Ledger=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_survival_%s" % Crypto.new().generate_random_bytes(12).hex_encode()
func check(value: bool,label: String):
	checks+=1
	if not value: failures+=1; push_error(label)
func fresh():
	serial+=1; var s=Session.new(); check(s.new_game().ok,"new survival game")
	s.autosave_path=folder+"/auto%d.json" % serial; return s
func fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json()); patch.call(doc); var l=s._ledger()
	check(l.load_json(JSON.stringify(doc)).ok,"isolated fixture ledger valid"); s.ledger=l
func health(s,stamina: int,hp: float,exhausted: bool=false):
	fixture(s,func(doc):
		var c=JSON.parse_string(doc.state.domains.game.clock)
		c.state.stamina=stamina; c.state.hp=hp; c.state.exhausted=exhausted
		doc.state.domains.game.clock=JSON.stringify(c); doc.state.stamina=stamina)
func foods(s,quality: int=0):
	fixture(s,func(doc): doc.state.slots.append({"id":"miso_soup","quantity":3,"quality":quality}))
func request(s,args: Dictionary,label: String):
	var out=args.duplicate(true); out["operation_id"]=label; out["request_seq"]=s.view().next_request_seq; out["save_id"]=s.view().save_id; return out
func reject(s,action,args,label):
	var before=s.ledger.to_json(); var r=s.command(action,args)
	check(not r.ok,label+" rejected"); check(s.ledger.to_json()==before,label+" atomic"); return r
func write_save(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	# Every source protection is independently classified; real poultry eggs remain eligible.
	for type in ["tool","animal_tool","souvenir","recipe","cookware","egg","insect_egg"]:
		check(Survival.protected_item("fixture",{"tool":false},{"type":type}),"protected type "+type)
	for id in ["ring","bracelet"]: check(Survival.protected_item(id,{"tool":false},{}),"protected id "+id)
	for flag in ["important","quest_item"]: check(Survival.protected_item("fixture",{"tool":false},{flag:true}),"protected flag "+flag)
	check(Survival.protected_item("fixture",{"tool":true},{}),"ledger tool flag always protected")
	check(not Survival.protected_item("egg",Config.items().egg,Config.survival_items().egg),"hen egg not insect egg")
	check(not Survival.protected_item("miso_soup",Config.items().miso_soup,{}),"ordinary food eligible")
	# All protectors present in the same pure loss plan: no protected pick at any quality.
	var defs={}; var meta={}; var slots=[]
	for type in Survival.PROTECTED_TYPES:
		defs[type]={"name":type}; meta[type]={"type":type}; slots.append({"id":type,"quantity":1,"quality":3})
	for id in Survival.PROTECTED_IDS:
		defs[id]={"name":id}; slots.append({"id":id,"quantity":1,"quality":2})
	for flag in ["important","quest_item"]:
		defs[flag]={"name":flag}; meta[flag]={flag:true}; slots.append({"id":flag,"quantity":1,"quality":1})
	defs["goods"]={"name":"goods"}; slots.append({"id":"goods","quantity":99,"quality":3})
	var clock=Clock.new(); clock.advance_real(1200); var pending=clock.snapshot().pending
	for seed in 50:
		pending.loss_selection_request.seed=seed
		var plan=Survival.plan(pending,slots,0,defs,meta,"save:test")
		check(plan.ok and plan.medical_fee==0 and plan.losses.size()==1 and plan.losses[0].id=="goods" and plan.losses[0].quality==3,"eligible cap/protection deterministic seed")
		check(Ledger._encode(plan)==Ledger._encode(Survival.plan(pending,slots,0,defs,meta,"save:test")),"pure repeat deterministic")
	check(Survival.plan(pending,[],17,defs,meta,"save:test").losses.is_empty(),"empty bag loses nothing")
	for count in [1,2,3]:
		var selection=pending.duplicate(true); selection.loss_selection_request.count=count
		var candidates=[]
		for i in 5: candidates.append({"id":"goods","quality":i%4,"quantity":99})
		var selected=Survival.plan(selection,candidates,500,defs,meta,"save:test")
		check(selected.ok and selected.losses.size()==count and selected.medical_fee==100,"one through three actual slot selections")
		var indices={}
		for loss in selected.losses: indices[loss.slot_index]=true; check(loss.quantity==1,"one item per selected slot")
		check(indices.size()==count,"selected indices distinct")
	for value in [null,"3",{},true,0,4]:
		var bad=pending.duplicate(true); bad.loss_selection_request.count=value
		check(not Survival.plan(bad,slots,5,defs,meta,"save:test").ok,"bad loss count rejected")
	# Exact indexed debits are a private candidate stage: subsequent cost failure
	# and malformed indices must never change its existing ledger.
	var staged=fresh(); var staging_before=staged.ledger.to_json()
	var loss={"slot_index":5,"id":"turnip_seed","name":Config.items().turnip_seed.name,"quality":0,"quantity":1}
	var loss_domains={"game":{"last_day_end":{"losses":[loss]}}}
	check(not staged.ledger.commit_day_end(staged.ledger.snapshot().revision,2,{"money":501},{},loss_domains,[loss]).ok and staged.ledger.to_json()==staging_before,"failed fee rolls back staged slot debit")
	check(not staged.ledger.commit_day_end(staged.ledger.snapshot().revision,2,{}, {"items":[{"id":"turnip","quantity":999999}]},loss_domains,[loss]).ok and staged.ledger.to_json()==staging_before,"failed capacity rolls back staged slot debit")
	for malformed in [{"slot_index":-1}, {"slot_index":1000},{"quantity":2},{"quality":3},{"id":"hoe"},{"name":"wrong"},{"extra":1}]:
		var changed=loss.duplicate(true); changed.merge(malformed,true); var losses=[changed]
		check(not staged.ledger.commit_day_end(staged.ledger.snapshot().revision,2,{},{},{"game":{"last_day_end":{"losses":losses}}},losses).ok and staged.ledger.to_json()==staging_before,"invalid staged loss atomic")
	check(not staged.ledger.commit_day_end(staged.ledger.snapshot().revision,2,{},{},{"game":{"last_day_end":{"losses":[loss,loss]}}},[loss,loss]).ok and staged.ledger.to_json()==staging_before,"duplicate staged slot rejects")
	check(not staged.ledger.commit_day_end(staged.ledger.snapshot().revision,2,{},{},loss_domains,[]).ok and staged.ledger.to_json()==staging_before,"loss must be receipt-bound")
	# Exact same-ID/same-quality stacks each lose one, never twice from first stack.
	var s=fresh(); fixture(s,func(doc):
		doc.state.money=17; doc.state.slots=[{"id":"hoe","quantity":1,"quality":3},{"id":"milker","quantity":1,"quality":2},{"id":"turnip","quantity":99,"quality":1},{"id":"turnip","quantity":80,"quality":1},{"id":"turnip","quantity":77,"quality":3}])
	var bugs=s._snapshot().insects; s.set_player_position(Vector2(900,600))
	var before=s.ledger.to_json(); var ended=s.advance_time(1200)
	check(ended.ok,"forced endday settles")
	var v=s.view(); check(not v.is_empty(),"settled view remains valid")
	if v.is_empty(): print(s._domains(s._snapshot())); quit(1); return
	check(v.day==2 and v.hp==50 and v.stamina==150 and v.max_hp==100 and v.max_stamina==300,"half recovery and real limits")
	check(v.money==0 and v.last_day_end.medical_fee==17 and v.last_day_end.reason=="timeout","fee capped by actual wallet")
	check(v.last_day_end.losses.size()==3 and v.last_day_end.requested_loss_count==3,"real three distinct-slot request")
	var after=s.ledger.snapshot().slots
	check(after[0].quantity==1 and after[1].quantity==1 and after[2].quantity==98 and after[3].quantity==79 and after[4].quantity==76,"exact selected stack debits with protected qualities")
	check(v.player_position==Vector2(295,330) and s._snapshot().position==[295.0,330.0],"durable home return")
	check(s._snapshot().insects.bugs==bugs.bugs,"insects excluded from backpack losses")
	var reopened=Session.new(); check(reopened.load_game(s.autosave_path).ok,"forced autosave reopens")
	check(Ledger._encode(reopened.view().last_day_end)==Ledger._encode(v.last_day_end) and reopened.view().player_position==Vector2(295,330),"report and home persist")
	# Full/empty wallets and zero/one eligible slots never block forced sleep.
	for amount in [0,99,100,500]:
		var short=fresh(); fixture(short,func(doc): doc.state.money=amount; doc.state.slots=[{"id":"hoe","quantity":1,"quality":0},{"id":"bait","quantity":1,"quality":2}])
		check(short.advance_time(1200).ok,"short inventory endday")
		check(short.view().money==maxi(0,amount-100) and short.view().last_day_end.losses.size()==1 and short.ledger.snapshot().slots.size()==1,"short inventory count and capped fee")
	var protected_bag=fresh(); fixture(protected_bag,func(doc):
		doc.state.slots=[]
		for i in 48: doc.state.slots.append({"id":"hoe","quantity":1,"quality":i%4}))
	check(protected_bag.advance_time(1200).ok and protected_bag.view().last_day_end.losses.is_empty() and protected_bag.ledger.snapshot().slots.size()==48,"full all-protected bag settles without fabricated losses")
	var none=fresh(); fixture(none,func(doc): doc.state.money=0; doc.state.slots=[])
	check(none.advance_time(1200).ok and none.view().last_day_end.losses.is_empty(),"empty inventory/zero money no softlock")
	# Manual sleep has no penalty, restores full, clears exhaustion and goes home.
	var manual=fresh(); health(manual,0,3,true); var initial_slots=manual.ledger.snapshot().slots
	manual.set_player_position(Vector2(860,600)); var op=request(manual,{"expected_day":1},"manual_sleep")
	check(manual.command("sleep",op).ok,"manual sleep success")
	check(manual.view().hp==100 and manual.view().stamina==300 and manual.view().money==500 and not manual.view().exhausted and manual.view().movement_multiplier==1,"manual full recovery no fee")
	check(manual.ledger.snapshot().slots==initial_slots and manual.view().last_day_end.losses.is_empty() and manual.view().last_day_end.reason=="sleep","manual no loss")
	before=manual.ledger.to_json(); check(manual.command("sleep",op).get("replayed",false) and manual.ledger.to_json()==before,"manual duplicate no second day")
	# Failed autosave retains wallet, slots, day, position and held time. Sleep cannot dodge it.
	var failed=fresh(); failed.set_player_position(Vector2(840,600)); failed.autosave_path=folder+"/missing/auto.json"
	before=failed.ledger.to_json(); check(not failed.advance_time(1200).ok,"forced autosave failure")
	check(failed.ledger.to_json()==before and failed._elapsed==1200 and failed.player_position==Vector2(840,600),"all survival side effects rollback")
	check(failed.quote_trade("sell",{"item_id":"turnip_seed"}).get("error")=="day_end_pending","quote respects held forced settlement")
	check(reject(failed,"sell",{"item_id":"turnip_seed"},"inventory edit while held endday").error=="day_end_pending","no postfailure reroll edits")
	check(not failed.command("sleep").ok and failed.ledger.to_json()==before and failed._elapsed==1200,"manual sleep failure keeps original forced cause")
	check(failed.save_game(folder+"/pending.json").ok,"pending forced time saved")
	var retry=Session.new(); check(retry.load_game(folder+"/pending.json").ok,"pending forced time restored")
	retry.autosave_path=folder+"/retry.json"; failed.autosave_path=folder+"/recover.json"
	check(reject(retry,"eat",{"item_id":"miso_soup"},"pending-day food").error=="day_end_pending","pending cannot consume")
	check(failed.command("sleep").ok and retry.advance_time(0).ok,"forced recovery by sleep or timer succeeds")
	check(failed.view().last_day_end.reason=="timeout" and failed.view().hp==50 and failed.view().money==400,"manual command cannot downgrade held timeout")
	check(Ledger._encode(failed.view().last_day_end)==Ledger._encode(retry.view().last_day_end) and Ledger._encode(failed.view().inventory)==Ledger._encode(retry.view().inventory),"failed/save/load retry has identical loss selection")
	before=retry.ledger.to_json(); check(retry.advance_time(0).ok and retry.ledger.to_json()==before,"recovered time does not double settle")
	# Manual failed save must not relocate or lose buffered time.
	var mfail=fresh(); mfail.set_player_position(Vector2(800,600)); mfail.advance_time(4); mfail.autosave_path=folder+"/missing/manual.json"
	before=mfail.ledger.to_json(); check(not mfail.command("sleep").ok and mfail.ledger.to_json()==before and mfail.player_position==Vector2(800,600) and mfail._elapsed==4,"manual save rollback position and fraction")
	# Food uses actual exact-quality items, no benefit or failure cannot consume/heal.
	var eater=fresh(); foods(eater,3)
	# 2026-11-09 新料理：味噌汤（开局就会做），体力和回血按新表（回血是体力的一半）。
	var soup=float(Config.foods().miso_soup.stamina)
	var soup_view=eater.view().foods.filter(func(f): return f.id=="miso_soup")
	check(soup_view.size()==1 and not soup_view[0].provisional and soup_view[0].stamina==soup and soup_view[0].health==float(Config.foods().miso_soup.health),"miso soup restores its table stamina")
	check(reject(eater,"eat",{"item_id":"miso_soup","quality":3},"full recovery food").error=="no_benefit","no-benefit code")
	health(eater,300,99)
	var eaten=request(eater,{"item_id":"miso_soup","quality":3},"health_only")
	var meal=eater.command("eat",eaten); check(meal.ok and meal.result.health_gain==1 and meal.result.stamina_gain==0 and eater._quantity("miso_soup")==2,"health-only heal capped and consumes exact one")
	before=eater.ledger.to_json(); check(eater.command("eat",eaten).get("replayed",false) and eater.ledger.to_json()==before,"food receipt no double consumption")
	health(eater,0,20,true)
	reject(eater,"eat",{"item_id":"miso_soup","quality":0},"wrong quality food cannot use purple")
	check(eater.command("eat",{"item_id":"miso_soup","quality":3}).ok and eater.view().stamina==soup and eater.view().hp==20+float(Config.foods().miso_soup.health),"food heals both actual resources")
	check(eater.view().exhausted and eater.view().movement_multiplier==.3,"eating never clears daily exhaustion")
	check(eater.save_game(folder+"/exhausted.json").ok,"exhausted save")
	var persisted=Session.new(); check(persisted.load_game(folder+"/exhausted.json").ok and persisted.view().exhausted and persisted.view().movement_multiplier==.3,"exhaustion and fractional hp persist")
	persisted.autosave_path=folder+"/food_sleep.json"; check(persisted.command("sleep").ok and not persisted.view().exhausted,"next day clears exhaustion")
	for args in [{"item_id":"miso_soup","quality":"0"},{"item_id":null},{"item_id":"hoe"},{"item_id":"miso_soup","quantity":2},{"item_id":"miso_soup","health":1000},{"item_id":"miso_soup","quality":4}]: reject(eater,"eat",args,"strict food intent")
	reject(eater,"sleep",{"expected_day":"1"},"strict sleep day"); reject(eater,"sleep",{"reason":"sleep","fee":0},"client cannot choose penalty")
	# Reaching zero by a real paid action latches exhaustion; failed unpaid actions do not.
	var tired=fresh(); health(tired,2,100)
	check(tired.command("till",{"plot_id":"plot_01"}).ok and tired.view().stamina==0 and tired.view().exhausted,"actual final stamina action sets latch")
	reject(tired,"till",{"plot_id":"plot_02"},"exhausted insufficient stamina")
	# Roster UI receives actual daily source/feed observations, no invented box capacity.
	var roster=fresh(); check(roster.view().capture_sources_remaining==8,"eight actual daily net sources")
	var caught=Catch.capture(roster); check(caught.ok and roster.view().capture_sources_remaining==7 and not roster.view().insects[0].fed_today,"capture updates available source count")
	check(roster.command("feed",{"insect_id":caught.insect_id}).ok and roster.view().insects[0].fed_today,"actual daily feed projection")
	check(roster.command("sleep").ok and roster.view().capture_sources_remaining==int(8*Catch.Life.Capture.roaming_density(roster.view().weather)) and not roster.view().insects[0].fed_today,"source/feed projections reset next day")
	# Natural hail damage reaches zero via Clock, never a player-facing damage cheat.
	var faint=fresh()
	for i in 112:
		if faint.view().weather=="hail": break
		check(faint.command("sleep").ok,"seek real deterministic hail day")
	check(faint.view().weather=="hail","found actual hail calendar day")
	health(faint,77,1); var old_day=faint.view().day; var old_money=faint.view().money
	check(faint.advance_time(30).ok and faint.view().day==old_day+1,"hail triggers actual faint endday")
	check(faint.view().last_day_end.reason=="faint" and faint.view().hp==50 and faint.view().stamina==150 and faint.view().money==maxi(0,old_money-100),"faint same durable survival policy")
	# Typed, protected, duplicate, and forged report corruption rejected atomically.
	var good=JSON.parse_string(FileAccess.get_file_as_string(s.autosave_path)); var path=folder+"/bad.json"
	for value in [null,[],"bad",1,true,{}]:
		var bad=good.duplicate(true); var payload=JSON.parse_string(bad.payload); payload.state.domains.game.last_day_end=value
		bad.payload=JSON.stringify(payload); bad.checksum=bad.payload.sha256_text(); write_save(path,bad)
		before=s.ledger.to_json(); check(not s.load_game(path).ok and s.ledger.to_json()==before,"malformed report rejected with no mutation")
	for field in ["reason","day","next_day","medical_fee","money_before","losses","requested_loss_count","recovery_fraction","hp","stamina","home_position"]:
		var bad=good.duplicate(true); var payload=JSON.parse_string(bad.payload); payload.state.domains.game.last_day_end[field]="bad"
		bad.payload=JSON.stringify(payload); bad.checksum=bad.payload.sha256_text(); write_save(path,bad)
		before=s.ledger.to_json(); check(not s.load_game(path).ok and s.ledger.to_json()==before,"typed report field rejected "+field)
	for mutation in ["protected","duplicate","quality","quantity"]:
		var bad=good.duplicate(true); var payload=JSON.parse_string(bad.payload); var report=payload.state.domains.game.last_day_end
		if mutation=="protected": report.losses[0].id="hoe"; report.losses[0].name=Config.items().hoe.name
		elif mutation=="duplicate": report.losses[1]=report.losses[0].duplicate(true)
		elif mutation=="quality": report.losses[0].quality="3"
		else: report.losses[0].quantity=2
		bad.payload=JSON.stringify(payload); bad.checksum=bad.payload.sha256_text(); write_save(path,bad)
		before=s.ledger.to_json(); check(not s.load_game(path).ok and s.ledger.to_json()==before,"invalid loss report rejected "+mutation)
	var old=good.duplicate(true); old.version=6; write_save(path,old)
	check(not s.load_game(path).ok,"relabeling current bytes as v6 is not a valid legacy migration")
	print("GAME_SURVIVAL: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
