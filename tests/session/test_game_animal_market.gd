extends SceneTree
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
var checks=0
var failures=0
var folder="user://gg_animal_market_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func near(s):
	var p=C.interaction_sites().suhe_ranch.position;s.set_player_position(Vector2(p[0],p[1]))
func reject(s,args: Dictionary,code: String,label: String):
	var before=s.ledger.to_json();var result=s.command("animal_buy",args)
	check(not result.ok and result.get("error")==code,label+" reject "+str(result))
	check(s.ledger.to_json()==before,label+" no money/entity/RNG/receipt changes")
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=S.new();check(s.new_game().ok,"new");s.autosave_path=folder+"/auto.json"
	reject(s,{"species":"chicken"},"shop_location_required","cannot remote order from home")
	near(s);reject(s,{"species":"chicken"},"shop_closed","ranch6am closed")
	check(s.advance_time(180).ok,"9am opening")
	var before=s.ledger.to_json();var quote=s.quote_trade("animal_buy",{"species":"chicken"})
	check(quote.ok and not quote.can_commit and quote.commit_error=="insufficient_money" and quote.total_price==800 and quote.cost.money==800,"real chicken price/ledger quote")
	check(s.ledger.to_json()==before,"animal quote creates no entity")
	reject(s,{"species":"chicken"},"insufficient_money","open but insufficient actual wallet")
	# Real source shipping finances the animal; no synthetic money grant in this path.
	var bin=C.interaction_sites().shipping_bin.position;s.set_player_position(Vector2(bin[0],bin[1]))
	check(s.command("ship",{"item_id":"peach_sapling"}).ok and s.command("sleep").ok,"source starter600 shipping income")
	check(s.view().money==500+int(C.commerce().items.peach_sapling.base_price),"natural animal purchase budget")
	near(s);check(s.advance_time(179).ok,"8:59 fractional context")
	check(s.quote_trade("animal_buy",{"species":"chicken"}).get("error")=="shop_closed","fractional before9 quote closed")
	check(s.advance_time(1).ok,"exact9 opens")
	var position=s.player_position;s.set_player_position(position+Vector2(104.01,0))
	reject(s,{"species":"chicken"},"shop_location_required","outside ranch reach")
	s.set_player_position(position+Vector2(104,0));quote=s.quote_trade("animal_buy",{"species":"chicken"})
	check(quote.ok and quote.can_commit and quote.unit_price==800,"exact reach inclusive and actual funds")
	var request={"species":"chicken","operation_id":"ranch_chicken","request_seq":s.view().next_request_seq,"save_id":s.view().save_id}
	var bought=s.command("animal_buy",request)
	check(bought.ok and bought.animal_id=="animal_1" and s.view().money==500+int(C.commerce().items.peach_sapling.base_price)-800 and s.view().livestock.animals.size()==1,"source ranch creates one real animal")
	check(s.advance_time(420).ok,"16:00 closing boundary")
	before=s.ledger.to_json();check(s.command("animal_buy",request).get("replayed",false) and s.ledger.to_json()==before,"past committed purchase replays after closing")
	reject(s,{"species":"chicken"},"shop_closed","stale purchase callback cannot buy at16")
	s.set_player_position(Vector2(295,330));before=s.ledger.to_json()
	check(s.command("animal_buy",request).get("replayed",false) and s.ledger.to_json()==before,"past purchase replays after leaving ranch")
	check(s.save_game(folder+"/bought.json").ok,"purchase persists")
	var loaded=S.new();loaded.autosave_path=folder+"/loaded-auto.json";check(loaded.load_game(folder+"/bought.json").ok,"load real animal")
	check(loaded.command("animal_buy",request).get("replayed",false) and loaded.view().livestock.animals.size()==1,"reload receipt never buys again")
	check(loaded.command("sleep").ok and loaded.view().livestock.animals.size()==1,"animal exists next day")
	while loaded.view().day<13:check(loaded.command("sleep").ok,"advance to source festival")
	near(loaded);check(loaded.advance_time(180).ok,"festival opening hour")
	reject(loaded,{"species":"chicken"},"shop_closed","festival overrides regular ranch hours")
	check(loaded.command("sleep").ok and loaded.advance_time(180).ok,"next ordinary9")
	near(loaded);check(loaded.quote_trade("animal_buy",{"species":"sheep"}).get("error")=="sheep_locked","source sheep remains locked")
	for value in [null,[],{},true,1]:
		before=loaded.ledger.to_json();var result=loaded.quote_trade("animal_buy",{"species":value})
		check(not result.ok and result.error=="invalid_species" and loaded.ledger.to_json()==before,"bad species quote clean")
		reject(loaded,{"species":value},"invalid_species","bad species clean")
	for args in [{"species":"chicken","price":0},{"species":"chicken","quantity":2},{"species":"chicken","nearby_shop":"suhe_ranch"},{"species":"chicken","festival":false}]:
		before=loaded.ledger.to_json();check(not loaded.command("animal_buy",args).ok and loaded.ledger.to_json()==before,"cannot supply animal price/context")
	print("GAME_ANIMAL_MARKET: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
