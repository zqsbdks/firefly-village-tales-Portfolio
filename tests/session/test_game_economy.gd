extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const Catch=preload("res://tests/support/game_test_insects.gd")
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const E=preload("res://runtime/game_economy.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_v8_economy_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func fresh():
	serial+=1;var s=S.new();check(s.new_game().ok,"new");s.autosave_path=folder+"/auto%d.json"%serial;return s
func fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json());patch.call(doc);var ledger=s._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"isolated resource fixture");s.ledger=ledger
func stock(s,id: String,n: int,q: int=0):
	fixture(s,func(doc):doc.state.slots.append({"id":id,"quantity":n,"quality":q}))
func near(s,id: String):
	var p=C.interaction_sites()[id].position;s.set_player_position(Vector2(p[0],p[1]))
func offer(id: String,shop: String="mira_grocery") -> String:
	for o in E.offers():
		if o.item==id and o.shop==shop:return o.reference_id
	return ""
func buy(s,id: String,n: int=1,shop: String="mira_grocery") -> Dictionary:
	near(s,shop);return s.command("buy",{"offer_id":offer(id,shop),"quantity":n})
func reject(s,action: String,args: Dictionary,label: String) -> Dictionary:
	var before=s.ledger.to_json();var r=s.command(action,args);check(not r.ok,label+" rejected");check(s.ledger.to_json()==before,label+" atomic");return r
func request(s,args: Dictionary,label: String) -> Dictionary:
	var out=args.duplicate(true);out["operation_id"]=label;out["request_seq"]=s.view().next_request_seq;out["save_id"]=s.view().save_id;return out
func count(s,id: String,q: int=0) -> int:
	var n=0
	for slot in s.ledger.snapshot().slots:
		if slot.id==id and slot.quality==q:n+=int(slot.quantity)
	return n
func save_doc(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(doc));f.close()
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	# 2026-11-09 物品改读新物品总表（1000 多件，作物 85 种，9 家店）。
	check(C.items().size()>1000 and C.crops().size()==85,"items from the new table including 85 crops and 60 fish")
	check(E.offers().size()>100 and E.commerce().items.has("hay"),"shops sell the new table; hay has a price")
	check(not E.commerce().items.has("meal") and not E.commerce().items.has("hoe"),"no dropped items and no tool resale")
	check(offer("insect_jelly","ahu_insect_shop")!="","jelly is sold at the insect shop")
	check(C.interaction_sites().size()==6 and C.WEEKDAY_NAMES[0]=="周一","shared entrances and explicit weekday convention")
	var s=fresh();var view=s.view();check(view.calendar.weekday==0 and view.weekday_name=="周一" and view.forecast is String,"calendar forecast exposed")
	check(view.crop_choices.size()==85 and view.merchants.size()==9,"normalized choices and merchants")
	for choice in view.crop_choices:
		check(choice.content_id is String and choice.seed_content_id is String and choice.stage_intervals_provisional,"crop art and timing provenance")
	check(view.shipping.pending==0 and not view.shipping.withdrawal_allowed,"empty real bin no invented withdrawal")
	near(s,"mira_grocery");check(reject(s,"buy",{"offer_id":offer("turnip_seed")},"early store").error=="shop_closed","source grocery9 opening")
	check(s.advance_time(180).ok,"time to9")
	s.set_player_position(Vector2(1040+104.01,200));check(reject(s,"buy",{"offer_id":offer("turnip_seed")},"outside exact reach").error=="shop_location_required","outside reach")
	s.set_player_position(Vector2(1040+104,200));var old=s.ledger.to_json();var quote=s.quote_trade("buy",{"offer_id":offer("turnip_seed"),"quantity":2})
	check(quote.ok and quote.can_commit and quote.total_price==40 and quote.unit_price==20,"actual source buy quote")
	check(s.ledger.to_json()==old,"quote pure")
	var args=request(s,{"offer_id":offer("turnip_seed"),"quantity":2},"buy_source")
	check(s.command("buy",args).ok and s.view().money==460 and count(s,"turnip_seed")==10,"boundary buy exact cost and stock")
	old=s.ledger.to_json();check(s.command("buy",args).get("replayed",false) and s.ledger.to_json()==old,"source purchase replay")
	near(s,"mira_grocery");check(reject(s,"buy",{"offer_id":offer("tomato_seed")},"wrong season").error=="out_of_season","summer offer locked in spring")
	for unknown in [{"offer_id":offer("turnip_seed"),"quantity":true},{"offer_id":offer("turnip_seed"),"quantity":0},{"offer_id":offer("turnip_seed"),"quantity":1,"unlocks":["winter_seeds"]},{"item_id":"turnip_seed"}]:reject(s,"buy",unknown,"malformed/forged buy")
	for bad_offer in [[],{},true,1,null]:
		old=s.ledger.to_json();var rejected_quote=s.quote_trade("buy",{"offer_id":bad_offer})
		check(not rejected_quote.get("ok",false) and s.ledger.to_json()==old,"bad offer type quote clean rejection")
		reject(s,"buy",{"offer_id":bad_offer},"bad offer type command clean rejection")
	stock(s,"turnip",3,0);stock(s,"potato",2,3);stock(s,"fish",2,0)
	quote=s.quote_trade("sell",{"shop_id":"mira_grocery","item_id":"turnip","quantity":3,"quality":0})
	check(quote.ok and quote.total_price==51,"35 shipping becomes floor17 each, not old35 nor batch52")
	var money=s.view().money;check(s.command("sell",{"shop_id":"mira_grocery","item_id":"turnip","quantity":3,"quality":0}).ok and s.view().money==money+51,"real sale pays source half")
	# 2026-11-09 没有变异作物了：紫星土豆出货价翻倍 160，店里给一半 80。
	quote=s.quote_trade("sell",{"shop_id":"mira_grocery","item_id":"potato","quantity":1,"quality":3})
	check(quote.ok and quote.total_price==80,"purple potato ships at double, the shop pays half")
	check(s.command("sell",{"shop_id":"mira_grocery","item_id":"potato","quantity":1,"quality":3}).ok,"purple real sale")
	check(reject(s,"sell",{"shop_id":"mira_grocery","item_id":"fish","quantity":1},"wrong merchant fish").error=="category_not_accepted","host checks source category")
	check(reject(s,"sell",{"shop_id":"mira_grocery","item_id":"turnip_seed","quantity":1},"seed not accepted").error=="category_not_accepted","purchase does not imply acceptance")
	near(s,"laozhou_fishing");quote=s.quote_trade("sell",{"shop_id":"laozhou_fishing","item_id":"fish","quantity":1})
	check(quote.ok and quote.total_price==20,"source carp shipping40/store20")
	check(s.command("sell",{"shop_id":"laozhou_fishing","item_id":"fish","quantity":1}).ok,"real fish sale")
	money=s.view().money;check(buy(s,"bait",1,"laozhou_fishing").ok and s.view().money==money-10,"bait sells for 10")
	# 2026-11-09 新物品：干草在牧场 20G 一份；牧场只收畜产品，不收回干草。
	money=s.view().money;check(buy(s,"hay",1,"suhe_ranch").ok and s.view().money==money-20,"hay sells for 20 at the ranch")
	near(s,"suhe_ranch")
	check(reject(s,"sell",{"item_id":"hay","quantity":1,"shop_id":"suhe_ranch"},"ranch buys only animal products").error=="category_not_accepted","the ranch does not buy hay back")
	# Full inventory has no hidden purchase escape; quote remains pure and descriptive.
	var packed=fresh();fixture(packed,func(doc):
		doc.state.slots=[]
		for i in 48:doc.state.slots.append({"id":"hoe","quantity":1,"quality":i%4}))
	near(packed,"laozhou_fishing");old=packed.ledger.to_json()
	quote=packed.quote_trade("buy",{"offer_id":offer("bait","laozhou_fishing"),"quantity":1})
	check(quote.ok and not quote.can_commit and quote.commit_error=="inventory_full" and packed.ledger.to_json()==old,"fullbag quote precise and side-effect free")
	reject(packed,"buy",{"offer_id":offer("bait","laozhou_fishing"),"quantity":1},"fullbag source purchase")
	# Aggregation never crosses quality or reprices previous committed lines.
	var merged=fresh();near(merged,"shipping_bin");stock(merged,"turnip_seed",2,3)
	check(merged.command("ship",{"item_id":"turnip_seed","quantity":2}).ok,"first ordinary manifest")
	check(merged.command("ship",{"item_id":"turnip_seed","quantity":3}).ok,"merge ordinary manifest")
	check(merged.command("ship",{"item_id":"turnip_seed","quantity":1,"quality":3}).ok,"separate rare manifest")
	check(merged.view().shipping.lines.size()==2 and merged.view().shipping.lines[0].quantity==5 and merged.view().shipping.pending==70,"merged exact quality values50+20")
	# A previously valid quote is not permission after an actual closing-time change.
	var closing=fresh();check(closing.advance_time(180).ok,"9am stalequote fixture");near(closing,"mira_grocery")
	check(closing.quote_trade("buy",{"offer_id":offer("turnip_seed")}).ok,"open source quote")
	check(closing.advance_time(480).ok,"17am close boundary")
	check(reject(closing,"buy",{"offer_id":offer("turnip_seed")},"stale quote after closing").error=="shop_closed","host rechecks current hours")
	# Shipping stores committed unit values, exact quality and total; no immediate payout.
	near(s,"shipping_bin");money=s.view().money;args=request(s,{"item_id":"potato","quality":3,"quantity":1},"ship_purple")
	check(s.command("ship",args).ok and s.view().money==money and count(s,"potato",3)==0,"ship debits rare exact quality without cash")
	check(s.view().shipping.pending==160 and s.view().shipping.lines[0].unit_price==160,"purple potato shipping value160")
	old=s.ledger.to_json();check(s.command("ship",args).get("replayed",false) and s.ledger.to_json()==old,"ship replay no duplicate pending")
	check(s.save_game(folder+"/pending.json").ok,"save pending shipment")
	var load=fresh();check(load.load_game(folder+"/pending.json").ok and load.view().shipping.pending==160,"pending and physical debit survive load")
	check(load.command("ship",args).get("replayed",false),"old shipping receipt survives load")
	check(load.command("sleep").ok and load.view().money==money+160 and load.view().last_day_end.shipping_income==160,"manual atomic payout")
	check(load.view().shipping.pending==0 and load.view().shipping.lines.is_empty() and load.view().shipping.shipped_total==160,"manifest clears only on settlement")
	check(load.command("sleep").ok and load.view().money==money+160 and load.view().last_day_end.shipping_income==0,"no repeated nextday payment")
	# Failed forced save retains pending + exact bag; fee based on old17G, not income.
	var forced=fresh();fixture(forced,func(doc):doc.state.money=17);near(forced,"shipping_bin")
	check(forced.command("ship",{"item_id":"turnip_seed","quantity":2}).ok,"forced fixture real shipment20")
	forced.autosave_path=folder+"/missing/auto.json";old=forced.ledger.to_json()
	check(not forced.advance_time(1200).ok and forced.ledger.to_json()==old and forced._elapsed==1200,"failed forced settlement holds all resources")
	check(forced.command("buy",{"offer_id":offer("bait","laozhou_fishing")}).get("error")=="day_end_pending","pending failure cannot shop away fee/loss")
	check(forced.save_game(folder+"/held.json").ok,"held forced state manually persists")
	var recovered=fresh();check(recovered.load_game(folder+"/held.json").ok,"load pending dayend+shipment")
	check(recovered.command("sleep").ok,"recover exact held timeout not free sleep")
	check(recovered.view().money==20 and recovered.view().last_day_end.medical_fee==17 and recovered.view().last_day_end.shipping_income==20 and recovered.view().last_day_end.reason=="timeout","fee before payout policy exact")
	# Reserved headroom protects ALL rewards, not only ship.
	var cap=fresh();fixture(cap,func(doc):doc.state.money=999999990);near(cap,"shipping_bin");old=cap.ledger.to_json()
	quote=cap.quote_trade("ship",{"item_id":"turnip_seed","quantity":2})
	check(quote.ok and not quote.can_commit and quote.commit_error=="wallet_pending_overflow","quote reserves future wallet")
	check(reject(cap,"ship",{"item_id":"turnip_seed","quantity":2},"wallet reservation").error=="wallet_pending_overflow","ship cannot create future hardlock")
	var commission=fresh();fixture(commission,func(doc):doc.state.money=999999910);stock(commission,"turnip",2);near(commission,"shipping_bin")
	check(commission.command("ship",{"item_id":"turnip_seed","quantity":2}).ok,"valid reserve20")
	var accepted=commission.command("quest_accept",{"quest_id":"practice_turnips"});check(accepted.ok,"practice accepted")
	check(commission.command("quest_deliver",{"instance_id":accepted.instance_id,"item_id":"turnip","quantity":2}).ok,"physical commission delivered")
	check(reject(commission,"quest_claim",{"instance_id":accepted.instance_id},"quest reward respects pending").error=="wallet_pending_overflow","all money awards reserve pending")
	# Source food replenishment and exact quality feeding; effects remain labeled provisional.
	var feed=fresh();check(feed.advance_time(240).ok,"time to insect shop10")
	var captured=Catch.capture(feed);check(captured.ok,"real captured insect");money=feed.view().money
	var jelly_price=0
	for o in E.offers():
		if o.item=="insect_jelly" and o.shop=="ahu_insect_shop": jelly_price=int(o.price)
	check(jelly_price>0 and buy(feed,"insect_jelly",1,"ahu_insect_shop").ok and feed.view().money==money-jelly_price,"jelly bought at the insect shop shelf price")
	stock(feed,"insect_jelly",1,3);var normal=count(feed,"insect_jelly",0)
	check(feed.command("feed",{"insect_id":captured.insect_id,"item_id":"insect_jelly","quality":3}).ok,"select rare actual jelly")
	check(count(feed,"insect_jelly",3)==0 and count(feed,"insect_jelly",0)==normal,"rare debit never ordinary")
	check(feed.view().insects[0].fed_today and feed.view().insects[0].affection==2,"real daily quota and explicit sample effect")
	reject(feed,"feed",{"insect_id":captured.insect_id,"item_id":"leaf_feed","quality":0},"switch food cannot bypass daily quota")
	check(feed.command("sleep").ok,"new insect feed day");stock(feed,"carrot",1,2)
	check(feed.command("feed",{"insect_id":captured.insect_id,"item_id":"carrot","quality":2}).ok and count(feed,"carrot",2)==0,"new source crop edible with exact quality")
	check(feed.command("sleep").ok,"next feed day")
	reject(feed,"feed",{"insect_id":captured.insect_id,"item_id":"carrot","quality":2},"missing food rolls back insect training")
	check(not feed.view().insects[0].fed_today,"failed feed does not spend quota")
	check(feed.command("feed",{"insect_id":captured.insect_id}).ok,"historical leaf_feed default remains usable")
	# New crop natural source purchase and real farming path, not just registration.
	# 2026-11-09 新作物：胡萝卜成了秋天的菜，春天用小松菜走一遍买种子、种、浇、收。
	var leaf=C.item_id_by_name("小松菜"); var leaf_seed=str(C.crops()[leaf].seed_item)
	var crop=fresh();check(crop.advance_time(180).ok,"crop store opening");check(buy(crop,leaf_seed).ok,"new source seed bought")
	check(crop.command("till",{"plot_id":"plot_01"}).ok and crop.command("sow",{"plot_id":"plot_01","crop_id":leaf}).ok,"new crop planted")
	var days=int(E.metadata()[leaf].maturity_days)
	for day in days:
		check(crop.command("water",{"plot_id":"plot_01"}).ok,"new crop water")
		check(crop.command("sleep").ok,"new crop day")
	check(crop.view().plots[0].stage=="harvest","source maturity through host")
	var harvest=crop.command("harvest",{"plot_id":"plot_01"});check(harvest.ok and harvest.result.harvest.product==leaf and not harvest.result.harvest.mutated,"no mutant crops")
	check(crop.view().progression.catalog.any(func(record):return record.id==leaf),"new real crop progression identity")
	# Festival and winter locked acquisition: natural calendar, no client gates.
	while crop.view().day<13:check(crop.command("sleep").ok,"advance to festival")
	check(crop.advance_time(180).ok,"festival9");near(crop,"mira_grocery")
	check(reject(crop,"buy",{"offer_id":offer("turnip_seed")},"source festival store rest").error=="shop_closed","spring13 festival closure")
	check(not S._festival({"season":"summer","day":8}),"unearned firefly festival stays unavailable")
	# All 85 configured crops use actual domain maturation; unnamed variants stay absent.
	var farm_type=preload("res://core/farming_domain.gd")
	for id in C.crops():
		var definition=C.crops()[id];var farm=farm_type.new();check(farm.configure(C.crops(),C.fertilizers(),C.plots(),71,definition.seasons[0]).ok,"source crop domain config "+id)
		check(farm.till("plot_01").ok and farm.sow("plot_01",id).ok,"all crops sow actual definition "+id)
		var maturity=int(E.metadata()[id].maturity_days)
		for day in maturity:
			farm.water("plot_01");check(farm.settle_day(day+1,definition.seasons[0],false).ok,"source growth tick "+id)
		check(farm.stage("plot_01")=="harvest","all34 source maturity "+id)
		var output=farm.harvest("plot_01");check(output.ok and output.product in [id,definition.mutant],"all34 actual configured harvest identity "+id)
		if definition.mutant=="":check(not output.mutated,"no inferred mutant "+id)
		if definition.regrow_days>0:
			for n in definition.regrow_days:farm.water("plot_01");farm.settle_day(maturity+n+1,definition.seasons[0],false)
			check(farm.stage("plot_01")=="harvest" and farm.harvest("plot_01").ok,"actual source regrowth "+id)
	# Current save malformed manifest and report cannot replace an active fish object.
	var secure=fresh();check(FishSite.start(secure).ok,"active secure session");var active=secure.fishing_session.get_instance_id();old=secure.ledger.to_json()
	var original=JSON.parse_string(FileAccess.get_file_as_string(folder+"/pending.json"))
	for patch in [func(p):p.state.domains.game.shipping_manifest.lines[0].quality="3",func(p):p.state.domains.game.shipping_manifest.lines[0].value=106,func(p):p.state.domains.game.shipping_manifest.lines.append(p.state.domains.game.shipping_manifest.lines[0].duplicate(true)),func(p):p.state.domains.game.shipping_manifest.legacy_pending=1,func(p):p.state.domains.game.migration={"from_version":6,"day":1,"source_config_hash":"fake"}]:
		var doc=original.duplicate(true);var payload=JSON.parse_string(doc.payload);patch.call(payload);doc.payload=JSON.stringify(payload);doc.checksum=doc.payload.sha256_text();save_doc(folder+"/bad.json",doc)
		check(not secure.load_game(folder+"/bad.json").ok,"bad v8 manifest/marker rejected")
		check(secure.ledger.to_json()==old and secure.fishing_session.get_instance_id()==active,"failed v8 load keeps active object")
	var paid_doc=JSON.parse_string(FileAccess.get_file_as_string(load.autosave_path))
	for income in [null,"0",true,-1,1000000001,1000]:
		var doc=paid_doc.duplicate(true);var payload=JSON.parse_string(doc.payload);payload.state.domains.game.last_day_end.shipping_income=income
		doc.payload=JSON.stringify(payload);doc.checksum=doc.payload.sha256_text();save_doc(folder+"/bad_income.json",doc)
		check(not secure.load_game(folder+"/bad_income.json").ok and secure.ledger.to_json()==old and secure.fishing_session.get_instance_id()==active,"invalid/unrecorded impossible current income rejected")
	for reason in [[],{},null,3,true]:
		var doc=paid_doc.duplicate(true);var payload=JSON.parse_string(doc.payload);payload.state.domains.game.last_day_end.reason=reason
		doc.payload=JSON.stringify(payload);doc.checksum=doc.payload.sha256_text();save_doc(folder+"/bad_reason.json",doc)
		check(not secure.load_game(folder+"/bad_reason.json").ok and secure.ledger.to_json()==old and secure.fishing_session.get_instance_id()==active,"reason type rejected cleanly with activity intact")
	print("GAME_ECONOMY: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
