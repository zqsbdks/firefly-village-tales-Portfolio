extends SceneTree
const Trade=preload("res://tests/support/game_test_trade.gd")
const Session=preload("res://runtime/game_session.gd")
const Config=preload("res://runtime/game_config.gd")
var failures=0
var checks=0
var serial=0
var temp_root="user://gg_farm_life_%d_%s" % [OS.get_process_id(),Crypto.new().generate_random_bytes(8).hex_encode()]
func check(value: bool,label: String):
	checks+=1
	if not value: failures+=1; push_error(label)
func run(s,action,args={}):
	var r=Trade.command(s,action,args)
	check(r.get("ok",false),action+": "+str(r))
	return r
func new_session():
	serial+=1
	var s=Session.new(); s.autosave_path=temp_root+"/auto_%d.json" % serial
	check(s.new_game().ok,"new farm life")
	return s
func identified(s,args: Dictionary,label: String) -> Dictionary:
	var out=args.duplicate(true)
	out.operation_id=label; out.request_seq=s.view().next_request_seq; out.save_id=s.view().save_id
	return out
func reject(s,action,args,label):
	var before=s.ledger.to_json()
	check(not s.command(action,args).ok,label+" rejected")
	check(s.ledger.to_json()==before,label+" atomic")
func set_fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json()); patch.call(doc)
	var next=s._ledger(); check(next.load_json(JSON.stringify(doc)).ok,"valid fixture ledger")
	s.ledger=next
func pack(s):
	set_fixture(s,func(doc):
		doc.state.slots=[]
		for i in 48: doc.state.slots.append({"id":"turnip_seed","quantity":99,"quality":0}))
func write_doc(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
func mutate_save(source: String,target: String,mutation: Callable):
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(source))
	var payload=JSON.parse_string(envelope.payload)
	mutation.call(payload.state.domains.game)
	envelope.payload=JSON.stringify(payload); envelope.checksum=envelope.payload.sha256_text()
	write_doc(target,envelope)
func _initialize():
	DirAccess.make_dir_recursive_absolute(temp_root)
	var s=new_session()
	check(s.view().orchard_plots.size()==6 and s.view().trees.is_empty(),"six empty orchard sites")
	check(s.view().livestock.animals.is_empty() and s.view().livestock.capacity==8,"empty eight-animal barn")
	check(s._quantity("peach_sapling")==1 and s._quantity("hay")==4,"explicit provisional starting supplies")
	var request=identified(s,{"plot_id":"orchard_01","species":"peach"},"plant")
	var planted=run(s,"tree_plant",request)
	check(planted.tree_id=="tree:1" and s._quantity("peach_sapling")==0,"real tree uid and sapling cost")
	check(s.view().trees[0].growth==0 and s.view().orchard_plots[0].occupied,"plant view")
	var before=s.ledger.to_json()
	check(s.command("tree_plant",request).get("replayed",false) and s.ledger.to_json()==before,"tree plant replay")
	reject(s,"tree_plant",{"plot_id":"plot_01","species":"peach"},"crop site cannot host tree")
	reject(s,"tree_plant",{"plot_id":"orchard_01","species":"peach"},"occupied orchard site")
	reject(s,"tree_plant",{"plot_id":"orchard_02","species":"peach"},"missing sapling")
	reject(s,"tree_plant",{"plot_id":"orchard_02","species":"peach","spacing_clear":true},"forged placement")
	reject(s,"tree_harvest",{"tree_id":"tree:1"},"immature tree")
	for i in 27: run(s,"sleep")
	check(s.view().day==28 and s.view().trees[0].growth==27 and s.view().trees[0].fruit==0,"source 28 day maturity not accelerated")
	var sleep_request=identified(s,{"expected_day":28},"maturing_sleep")
	run(s,"sleep",sleep_request)
	check(s.view().day==29 and s.view().season=="summer" and s.view().trees[0].growth==28 and s.view().trees[0].fruit==1,"summer maturity produces real peach")
	before=s.ledger.to_json()
	check(s.command("sleep",sleep_request).get("replayed",false) and before==s.ledger.to_json(),"new domains settle once")
	for i in 4: run(s,"sleep")
	check(s.view().trees[0].fruit==3,"fruit cap three")
	request=identified(s,{"tree_id":"tree:1"},"harvest")
	var harvest=run(s,"tree_harvest",request)
	check(s._quantity("peach")==3 and s.view().trees[0].fruit==0 and harvest.result.items.size()==3,"fruit harvest bundle")
	before=s.ledger.to_json()
	check(s.command("tree_harvest",request).get("replayed",false) and s.ledger.to_json()==before,"fruit harvest replay")
	var money=s.view().money
	run(s,"sell",{"item_id":"peach","quantity":3})
	check(s.view().money==money+3*(int(Config.commerce().items.peach.base_price)/2),"three peaches sold at half the shipping price")
	run(s,"sleep")
	pack(s)
	reject(s,"tree_harvest",{"tree_id":"tree:1"},"full bag keeps hanging fruit")
	check(s.view().trees[0].fruit==1,"harvest rollback preserves fruit")
	run(s,"ship",{"item_id":"turnip_seed","quantity":99})
	run(s,"tree_harvest",{"tree_id":"tree:1"})
	check(s._quantity("peach")==1,"harvest retry after fullbag")
	for i in 23: run(s,"sleep")
	check(s.view().season=="autumn" and s.view().trees[0].fruit==3,"ripe fruit remains in offseason")
	run(s,"ship",{"item_id":"turnip_seed","quantity":99})
	run(s,"tree_harvest",{"tree_id":"tree:1"})
	run(s,"sleep")
	check(s.view().trees[0].fruit==0,"no fresh peaches outside summer")
	# A natural source-price purchase: optional starter sapling can be sold, no money grant.
	var animals=new_session()
	check(Trade.prepare(animals,"animal_buy",{}).ok,"approach real source ranch at9")
	reject(animals,"animal_buy",{"species":"chicken"},"insufficient animal money")
	run(animals,"ship",{"item_id":"peach_sapling"}); run(animals,"sleep")
	run(animals,"animal_grazing",{"enabled":false}) # Arrange an indoor-fed animal before its daytime ranch arrival.
	request=identified(animals,{"species":"chicken"},"buy_chicken")
	var bought=run(animals,"animal_buy",request)
	var uid=bought.animal_id
	check(uid=="animal_1" and animals.view().money==500+int(Config.commerce().items.peach_sapling.base_price)-800,"chicken costs 800 and gets the first uid")
	before=animals.ledger.to_json()
	check(animals.command("animal_buy",request).get("replayed",false) and animals.ledger.to_json()==before,"animal purchase replay")
	reject(animals,"animal_buy",{"species":"sheep"},"source sheep lock")
	reject(animals,"animal_buy",{"species":"dragon"},"unknown animal")
	reject(animals,"animal_buy",{"species":"cow","price":0},"forged animal price")
	reject(animals,"animal_collect",{"animal_id":uid},"animal not ready")
	reject(animals,"animal_grazing",{"enabled":"false"},"strict grazing boolean")
	run(animals,"animal_grazing",{"enabled":false})
	run(animals,"animal_care",{"animal_id":uid})
	check(animals.view().livestock.animals[0].affection==15,"care affection")
	reject(animals,"animal_care",{"animal_id":uid},"care once a day")
	request=identified(animals,{"quantity":3},"hay_deposit")
	run(animals,"animal_feed",request)
	check(animals._quantity("hay")==1 and animals.view().livestock.hay==3,"hay deposit paid once")
	before=animals.ledger.to_json()
	check(animals.command("animal_feed",request).get("replayed",false) and animals.ledger.to_json()==before,"feed replay")
	for quantity in [0,-1,1.5,true,"1",10001]: reject(animals,"animal_feed",{"quantity":quantity},"invalid feed quantity")
	reject(animals,"animal_feed",{"quantity":2},"hay inventory insufficiency")
	var nightly=run(animals,"sleep")
	check(nightly.result.hay_consumed==1 and animals.view().livestock.hay==2 and animals._quantity("hay")==1,"prepaid trough avoids double hay charge")
	check(animals.view().livestock.animals[0].ready and animals.view().livestock.animals[0].affection==20,"fed hen ready")
	run(animals,"animal_care",{"animal_id":uid})
	check(animals._quantity("egg")==0 and animals.view().livestock.animals[0].ready,"care does not collect")
	request=identified(animals,{"animal_id":uid},"egg_collect")
	run(animals,"animal_collect",request)
	check(animals._quantity("egg")==1 and not animals.view().livestock.animals[0].ready,"egg collection")
	before=animals.ledger.to_json()
	check(animals.command("animal_collect",request).get("replayed",false) and animals.ledger.to_json()==before,"animal collection replay")
	reject(animals,"animal_collect",{"animal_id":uid},"second collection")
	money=animals.view().money
	run(animals,"sell",{"item_id":"egg"})
	check(animals.view().money==money+25,"source egg shipping50/store25")
	run(animals,"sleep")
	pack(animals)
	reject(animals,"animal_collect",{"animal_id":uid},"fullbag preserves ready animal")
	check(animals.view().livestock.animals[0].ready,"fullbag ready remains")
	run(animals,"ship",{"item_id":"turnip_seed","quantity":99})
	run(animals,"animal_collect",{"animal_id":uid})
	# Disk rollback includes tree growth, animal readiness/care, trough, money and sequences.
	var path=temp_root+"/roundtrip.json"
	check(animals.save_game(path).ok,"save farm life")
	var reloaded=Session.new(); check(reloaded.load_game(path).ok,"load farm life")
	check(Session.Ledger._encode(reloaded._snapshot())==Session.Ledger._encode(animals._snapshot()),"complete domain roundtrip")
	before=animals.ledger.to_json(); var last_disk=FileAccess.get_file_as_string(path)
	animals.autosave_path=temp_root+"/missing/auto.json"
	check(not animals.command("sleep").ok and animals.ledger.to_json()==before,"failed autosave rolls all farm life back")
	check(FileAccess.get_file_as_string(path)==last_disk,"old save untouched")
	# Reject old envelopes and malformed new-domain state without partial publication.
	var bad=temp_root+"/bad.json"
	var envelope=JSON.parse_string(last_disk); envelope.version=2; write_doc(bad,envelope)
	check(animals.load_game(bad).get("error")=="unsupported_save_version" and animals.ledger.to_json()==before,"v2 explicit version rejection")
	for mutate in [func(g): g.erase("orchard"),func(g): g.erase("livestock"),func(g): g.hay_store=-1,func(g): g.livestock.day+=1,func(g): g.orchard.season="winter",func(g): g.livestock.animals.animal_1.ready="yes"]:
		mutate_save(path,bad,mutate)
		check(not animals.load_game(bad).ok and animals.ledger.to_json()==before,"malformed farm life snapshot atomic rejection")
	# Valid core records with unknown authored orchard site must still be rejected by host.
	check(s.save_game(temp_root+"/tree.json").ok,"tree save")
	mutate_save(temp_root+"/tree.json",bad,func(g): g.orchard.trees["tree:1"].plot="plot_01")
	check(not animals.load_game(bad).ok and animals.ledger.to_json()==before,"restore rejects tree on crop land")
	# Tool requirement and capacity use explicit test economy fixtures only here.
	var cows=new_session()
	set_fixture(cows,func(doc): doc.state.money=20000)
	var cow=run(cows,"animal_buy",{"species":"cow"}).animal_id
	run(cows,"animal_grazing",{"enabled":false}); run(cows,"animal_feed",{"quantity":1}); run(cows,"sleep")
	reject(cows,"animal_collect",{"animal_id":cow},"milker required")
	run(cows,"buy",{"item_id":"milker"})
	run(cows,"animal_care",{"animal_id":cow}); run(cows,"animal_collect",{"animal_id":cow})
	check(cows._quantity("milk")==1 and cows._quantity("milker")==1,"milk collected without consuming tool")
	for i in 7: run(cows,"animal_buy",{"species":"chicken"})
	reject(cows,"animal_buy",{"species":"chicken"},"barn capacity8")
	check(cows.view().livestock.animals.size()==8,"capacity view")
	# Natural time integration: find a safe day, then skip across grazing window.
	var pasture=new_session(); run(pasture,"ship",{"item_id":"peach_sapling"}); run(pasture,"sleep")
	var hen=run(pasture,"animal_buy",{"species":"chicken"}).animal_id
	run(pasture,"sleep") # Ranch purchase is daytime; start the grazing jump from a real next morning.
	while pasture.view().weather in ["rain","storm","snow","hail"]: run(pasture,"sleep")
	run(pasture,"animal_feed",{"quantity":1})
	check(pasture.advance_time(float(1200-int(pasture.view().minute))).ok,"clock step across pasture interval")
	check(pasture.view().minute==1200 and pasture.view().livestock.animals[0].grazed and not pasture.view().livestock.animals[0].outdoors,"9am grazing observed even after18h")
	run(pasture,"sleep")
	check(pasture.view().livestock.hay==1 and pasture.view().livestock.animals[0].ready,"grazing saves trough feed")
	# Advance to 26h must settle at core-compatible 23:59, never skipped or rejected.
	var previous_day=pasture.view().day
	check(pasture.advance_time(1200).ok and pasture.view().day==previous_day+1,"26h shared settlement with animals")
	check(pasture._snapshot().livestock.day==pasture.view().day and pasture._snapshot().orchard.day==pasture.view().day,"all domain calendars match")
	# Fractional buffered save spanning 09:00 observes grazing after load.
	while pasture.view().weather in ["rain","storm","snow","hail"]: run(pasture,"sleep")
	check(pasture.advance_time(175).ok and pasture.advance_time(5).ok,"buffered advance")
	check(pasture.save_game(temp_root+"/buffer.json").ok,"buffered pasture save")
	var buffered=Session.new(); check(buffered.load_game(temp_root+"/buffer.json").ok,"buffered pasture load")
	check(buffered.view().minute==540 and buffered.view().livestock.animals[0].grazed,"buffered save grazing coherent")
	print("GAME_FARM_LIFE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
