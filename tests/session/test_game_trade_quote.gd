extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const Trade=preload("res://tests/support/game_test_trade.gd")
const Session=preload("res://runtime/game_session.gd")
const Config=preload("res://runtime/game_config.gd")
var checks=0
var failures=0
var folder="user://gg_quote_%s" % Crypto.new().generate_random_bytes(12).hex_encode()
func check(v: bool,label: String):
	checks+=1
	if not v: failures+=1; push_error(label)
func save_doc(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=Session.new(); check(s.new_game().ok,"new trade quote")
	var prepared=Trade.prepare(s,"buy",{"item_id":"turnip_seed"}); var offer_id=prepared.args.offer_id
	var before=s.ledger.to_json()
	for i in 3:
		var quote=s.quote_trade("buy",{"offer_id":offer_id,"quantity":5})
		check(quote.ok and quote.can_commit and quote.total_price==100 and quote.unit_price==20 and quote.cost.money==100,"actual source buy quote")
		check(s.ledger.to_json()==before,"quote publishes no resource/stock/sequence changes")
	var quote=s.quote_trade("buy",{"offer_id":offer_id,"quantity":999})
	check(quote.ok and not quote.can_commit and quote.commit_error=="insufficient_money" and quote.total_price==19980,"unaffordable quote still shows authoritative price")
	check(s.ledger.to_json()==before,"failed preview still read-only")
	Trade.prepare(s,"ship",{})
	quote=s.quote_trade("ship",{"item_id":"turnip_seed","quantity":2})
	check(quote.ok and quote.can_commit and quote.total_price==20 and quote.unit_price==10,"actual source seed deferred shipping quote")
	var money=s.view().money
	check(s.command("ship",{"item_id":"turnip_seed","quantity":2}).ok and s.view().money==money and s.view().shipping.pending==quote.total_price,"actual command reserves quoted deferred amount")
	for args in [{"item_id":"turnip_seed","quantity":"5"},{"item_id":"turnip_seed","quantity":0},{"item_id":"turnip_seed","quality":"0"},{"item_id":"turnip_seed","price":0},{"item_id":"missing"}]:
		before=s.ledger.to_json(); check(not s.quote_trade("buy",args).ok and s.ledger.to_json()==before,"bad quote typed args no effect")
	check(not s.quote_trade("withdraw",{"item_id":"turnip_seed"}).ok,"unsupported quote action")
	before=s.ledger.to_json()
	var start=FishSite.start(s)
	check(start.ok and s.quote_trade("buy",{"offer_id":Trade.offer("bait").reference_id}).get("error")=="session_active","quote respects active activity")
	check(s.command("activity_discard",{"session_id":start.session_id}).ok,"discard for save tests")
	var path=folder+"/good.json"; check(s.save_game(path).ok,"good slot")
	var base=JSON.parse_string(FileAccess.get_file_as_string(path)); var bad=folder+"/bad.json"
	for value in [str(Config.SAVE_VERSION),{},[],null,true,1.25]:
		var doc=base.duplicate(true); doc.version=value; save_doc(bad,doc); before=s.ledger.to_json()
		check(s.load_game(bad).get("error")=="unsupported_save_version" and s.ledger.to_json()==before,"wrong version type rejected without script error")
	for field in ["config_hash","checksum","payload"]:
		for value in [5,{},[],null,true]:
			var doc=base.duplicate(true); doc[field]=value; save_doc(bad,doc); before=s.ledger.to_json()
			check(not s.load_game(bad).ok and s.ledger.to_json()==before,"bad textual envelope field rejected")
	for field in ["active_fish","active_battle"]:
		for value in [5,{},[],null,true]:
			var doc=base.duplicate(true); var payload=JSON.parse_string(doc.payload); payload.state.domains.game[field]=value
			doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text(); save_doc(bad,doc); before=s.ledger.to_json()
			check(not s.load_game(bad).ok and s.ledger.to_json()==before,"bad active session scalar rejected")
	for pair in [["progression","config_hash"],["progression","save_id"],["village","config_fingerprint"]]:
		for value in [5,{},[],null,true]:
			var doc=base.duplicate(true); var payload=JSON.parse_string(doc.payload); payload.state.domains.game[pair[0]][pair[1]]=value
			doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text(); save_doc(bad,doc); before=s.ledger.to_json()
			check(not s.load_game(bad).ok and s.ledger.to_json()==before,"bad nested wrapper identity scalar rejected")
	# Fractional movement is authoritative for rendering and reach, without clock commits.
	var moving=Session.new(); moving.new_game(); moving.autosave_path=folder+"/auto.json"
	while moving.view().weather in ["rain","storm","snow","hail"]: check(moving.command("sleep").ok,"find safe schedule")
	# 2026-11-07 起村民是名册上的 56 人：7:40 找一个正在上学、上班路上的人。
	check(moving.advance_time(100).ok,"7:40 commute")
	var walker=""
	for c in moving.live_characters():
		if c.walking and walker=="": walker=str(c.id)
	check(walker!="","someone is on the way at 7:40")
	var first=walking_one(moving,walker); var state=moving.ledger.to_json()
	check(moving.advance_time(.5).ok,"partial moving time")
	var second=walking_one(moving,walker)
	check(Vector2(first.position[0],first.position[1]).distance_to(Vector2(second.position[0],second.position[1]))>0 and moving.ledger.to_json()==state,"NPC moves continuously without economic/clock commit")
	check(walking_one(moving,walker,true).position==second.position,"view and lightweight live projection agree")
	# Place one unit inside the live reach radius along the walking direction.
	var direction=(Vector2(second.position[0],second.position[1])-Vector2(first.position[0],first.position[1])).normalized()
	moving.set_player_position(Vector2(second.position[0],second.position[1])+direction*103.5)
	check(moving.command("talk",{"npc_id":walker}).ok,"reach checks continuous visible position")
	check(moving.save_game(folder+"/moving.json").ok,"fractional moving save")
	var restored=Session.new(); check(restored.load_game(folder+"/moving.json").ok,"fractional moving load")
	check(walking_one(restored,walker).position==walking_one(moving,walker).position,"fractional position save/load identical")
	print("GAME_TRADE_QUOTE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func walking_one(s, id: String, from_view: bool = false) -> Dictionary:
	for c in (s.view().characters if from_view else s.live_characters()):
		if str(c.id)==id: return c
	return {}
