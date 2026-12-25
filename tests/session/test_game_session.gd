extends SceneTree
const Trade=preload("res://tests/support/game_test_trade.gd")
const Session=preload("res://runtime/game_session.gd")
## 固定存档号的会话：鱼的随机种子由存档号决定，背包满钓鱼那段用它让结果固定（2026-11-11）。
class FixedIdSession extends "res://runtime/game_session.gd":
	var fixed_id:=""
	func _new_save_id() -> String:
		return fixed_id if fixed_id!="" else super._new_save_id()
var failures=0
var checks=0
var temp_root="user://gg_game_session_%d_%s" % [OS.get_process_id(),Crypto.new().generate_random_bytes(8).hex_encode()]
func temp_path(name: String) -> String: return temp_root+"/"+name
func check(value: bool, label: String):
	checks+=1
	if not value: failures+=1; push_error(label)
func run(s,action,args={}):
	var r=Trade.command(s,action,args)
	check(r.get("ok",false),action+": "+str(r))
	return r
func _initialize():
	DirAccess.make_dir_recursive_absolute(temp_root)
	var s=Session.new(); s.autosave_path=temp_path("gg_game_session_auto.json")
	check(s.new_game().ok,"new")
	# Fixed test fixture only; production seeds derive from each unique save identity.
	var seeded_doc=JSON.parse_string(s.ledger.to_json()); seeded_doc.state.domains.game.farm.seed="71"
	var seeded_ledger=s._ledger(); check(seeded_ledger.load_json(JSON.stringify(seeded_doc)).ok,"deterministic farming fixture")
	s.ledger=seeded_ledger
	check(s.view().plots.size()==24,"24 plots")
	check(s.view().money==500,"initial money")
	var before=s.ledger.to_json()
	check(not s.command("buy",{"item_id":"turnip_seed","quantity":9999}).ok,"failed buy")
	check(before==s.ledger.to_json(),"failed buy atomic")
	for id in ["plot_01","plot_02"]:
		run(s,"till",{"plot_id":id}); run(s,"sow",{"plot_id":id,"crop_id":"turnip"})
	for day in 4:
		for id in ["plot_01","plot_02"]: run(s,"water",{"plot_id":id})
		var op={"expected_day":day+1,"operation_id":"sleep_test:%d" % day,"request_seq":s.view().next_request_seq,"save_id":s.view().save_id}
		run(s,"sleep",op)
		check(s.view().day==day+2,"calendar")
		check(s.command("sleep",op).get("replayed",false),"sleep one shot")
	check(s.view().plots[0].stage=="harvest","four day maturity")
	for id in ["plot_01","plot_02"]: run(s,"harvest",{"plot_id":id})
	# 2026-11-09 默认料理味噌汤要味噌（杂货店买）加芜菁。
	run(s,"buy",{"item_id":Trade.Config.item_id_by_name("味噌"),"quantity":1})
	run(s,"cook")
	var mayor=s.view().characters[0]
	s.set_player_position(Vector2(mayor.position[0],mayor.position[1]))
	# 2026-11-07 起村民是名册上的 56 人，交谈、送礼要写明对谁。
	run(s,"talk",{"npc_id":mayor.id})
	run(s,"gift",{"npc_id":mayor.id,"item_id":"miso_soup"})
	run(s,"buy",{"item_id":"turnip_seed","quantity":2})
	run(s,"ship",{"item_id":"turnip_seed","quantity":1})
	var cap=run(s,"capture"); var uid=cap.get("insect_id","")
	check(uid!="","capture uid")
	run(s,"feed",{"insect_id":uid})
	var battle=run(s,"battle_start",{"insect_id":uid})
	for i in 200:
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena.advance(1.0)
	check(not s.battle_arena.snapshot().result.is_empty(),"full battle terminal")
	var battle_args={"session_id":battle.session_id,"operation_id":"battle_result","request_seq":s.view().next_request_seq,"save_id":s.view().save_id}
	run(s,"battle_finish",battle_args)
	check(s.command("battle_finish",battle_args).get("replayed",false),"battle receipt duplicate")
	var cast=run(s,"fish_start",{"bait":true})
	while s.fishing_session.snapshot().state!="BITE": s.fishing_session.advance(.01)
	s.fishing_session.pull_hook()
	for i in 2000:
		var fs=s.fishing_session.snapshot()
		if fs.state=="TERMINAL": break
		var pull=fs.tension<.60
		s.fishing_session.advance(.01,pull and fs.swim_direction>=0,pull and fs.swim_direction<0)
	check(s.fishing_session.snapshot().result.get("caught",false),"fish caught")
	var fish_args={"session_id":cast.session_id,"operation_id":"fish_result","request_seq":s.view().next_request_seq,"save_id":s.view().save_id}
	run(s,"fish_finish",fish_args)
	before=s.ledger.to_json()
	check(s.command("fish_finish",fish_args).get("replayed",false),"fish receipt duplicate")
	check(s.ledger.to_json()==before,"duplicate no reward")
	check(not s.command("fish_finish",{"session_id":"fake","caught":true}).ok,"forged result rejected")
	s.set_player_position(Vector2(700,450))
	check(s.save_game(temp_path("gg_game_session_manual.json")).ok,"save")
	var loaded=Session.new()
	check(loaded.load_game(temp_path("gg_game_session_manual.json")).ok,"load")
	check(loaded.view().day==s.view().day and loaded.view().money==s.view().money,"restore resources")
	check(loaded.player_position==Vector2(700,450),"restore position")
	before=s.ledger.to_json()
	var f=FileAccess.open(temp_path("gg_game_session_bad.json"),FileAccess.WRITE); f.store_string("{}"); f.close()
	check(not s.load_game(temp_path("gg_game_session_bad.json")).ok and s.ledger.to_json()==before,"bad save preserves state")
	s.autosave_path=temp_path("nonexistent_gg_directory/save.json")
	check(not s.command("sleep").ok and s.ledger.to_json()==before,"autosave fail rolls back day")
	check(not s.save_game(temp_path("nonexistent_gg_directory/save.json")).ok,"save write fail")
	var clock_game=Session.new(); clock_game.new_game(); clock_game.autosave_path=temp_path("gg_clock_auto.json")
	var rev=clock_game.ledger.snapshot().revision
	clock_game.advance_time(50,true)
	check(clock_game.view().minute==360,"pause no time")
	clock_game.advance_time(10)
	check(clock_game.view().minute==370 and clock_game.ledger.snapshot().revision==rev,"clock no receipts")
	clock_game.advance_time(1190)
	check(clock_game.view().day==2,"26h unified day end")
	check(clock_game.view().stamina==150,"timeout recovery")
	var corrupt=JSON.parse_string(FileAccess.get_file_as_string(temp_path("gg_game_session_manual.json")))
	corrupt.config_hash="wrong"
	f=FileAccess.open(temp_path("gg_game_session_bad.json"),FileAccess.WRITE); f.store_string(JSON.stringify(corrupt)); f.close()
	check(not s.load_game(temp_path("gg_game_session_bad.json")).ok and s.ledger.to_json()==before,"config mismatch preserves state")
	# Natural rolling windows: commerce and day-end/production metadata also bounded.
	var long_game=Session.new(); long_game.new_game(); long_game.autosave_path=temp_path("gg_long_auto.json")
	var old_request={"item_id":"bait","quantity":1,"operation_id":"old_buy","request_seq":long_game.view().next_request_seq,"save_id":long_game.view().save_id}
	run(long_game,"buy",old_request)
	# 2026-11-09 鱼饵 10G 一个：开局 500G 买 41 个，所以买卖各 40 次。
	for i in 80:
		run(long_game,"buy" if i%2==0 else "ship",{"item_id":"bait","quantity":1})
	for i in 70: run(long_game,"sleep")
	check(long_game.ledger.snapshot().recent_receipts.size()==64,"bounded ledger receipt window")
	check(long_game._snapshot().commands.size()==64,"bounded command window")
	check(long_game._snapshot().production.operations.size()<=64 and long_game._snapshot().commerce.operations.size()<=64,"domain histories retired together")
	before=long_game.ledger.to_json()
	check(long_game.command("buy",old_request).get("error")=="request_retired" and long_game.ledger.to_json()==before,"retired seq never replays")
	check(not long_game.command("buy",{"operation_id":"old_buy","item_id":"bait","quantity":1}).ok,"legacy ID cannot become new sequence")
	check(long_game.save_game(temp_path("gg_long_manual.json")).ok,"long save")
	var reopened=Session.new(); check(reopened.load_game(temp_path("gg_long_manual.json")).ok,"long restore")
	check(reopened.command("buy",old_request).get("error")=="request_retired","retired after restart")
	# Withered fields can be cleared; season restriction remains honest.
	var fields=Session.new(); fields.new_game(); fields.autosave_path=temp_path("gg_field_auto.json")
	run(fields,"till",{"plot_id":"plot_01"}); run(fields,"sow",{"plot_id":"plot_01"})
	for i in 28: run(fields,"sleep")
	check(fields.view().plots[0].stage=="withered","overseason withered")
	run(fields,"clear_withered",{"plot_id":"plot_01"})
	check(fields.view().plots[0].crop=="" and not fields.view().plots[0].withered,"clear releases field")
	# Strict flags and result types, without losing current live session.
	before=fields.ledger.to_json()
	check(not fields.command("fish_start",{"bait":"false"}).ok and fields.ledger.to_json()==before,"bait type rejected")
	# 存档号决定鱼的随机种子：依次试固定存档号，直到自动收线钓上为止，结果固定、不再看运气（2026-11-11）。
	var blocked=null; var full_cast={}; var full_caught=false
	for attempt in 12:
		blocked=FixedIdSession.new(); blocked.fixed_id="save:"+("full_bag_fixture_%d"%attempt).md5_text(); blocked.new_game()
		var packed=JSON.parse_string(blocked.ledger.to_json()); packed.state.slots=[]
		for i in 48: packed.state.slots.append({"id":"turnip_seed","quantity":99,"quality":0})
		packed.state.slots[0]={"id":"rod","quantity":1,"quality":0} # Real required tool, still48 occupied slots.
		var full_ledger=blocked._ledger(); check(full_ledger.load_json(JSON.stringify(packed)).ok,"valid full inventory fixture")
		blocked.ledger=full_ledger
		full_cast=run(blocked,"fish_start")
		while blocked.fishing_session.snapshot().state!="BITE": blocked.fishing_session.advance(.01)
		blocked.fishing_session.pull_hook()
		for i in 2000:
			var fs=blocked.fishing_session.snapshot()
			if fs.state=="TERMINAL": break
			var pull=fs.tension<.60
			blocked.fishing_session.advance(.01,pull and fs.swim_direction>=0,pull and fs.swim_direction<0)
		full_caught=blocked.fishing_session.snapshot().result.get("caught",false)
		if full_caught: break
	check(full_caught,"full bag cast caught")
	check(blocked.command("fish_finish",{"session_id":full_cast.session_id}).get("error")=="inventory_full","full bag rejects reward atomically")
	var discard={"session_id":full_cast.session_id,"operation_id":"discard","request_seq":blocked.view().next_request_seq,"save_id":blocked.view().save_id}
	run(blocked,"activity_discard",discard)
	check(blocked.command("activity_discard",discard).get("replayed",false),"discard replay no award")
	check(blocked.fishing_session==null and blocked._quantity("fish")==0,"discard clears terminal without fish")
	check(not blocked.command("fish_finish",{"session_id":full_cast.session_id}).ok,"discarded catch cannot claim")
	run(blocked,"ship",{"item_id":"turnip_seed","quantity":1})
	check(blocked.save_game(temp_path("gg_discard_save.json")).ok,"discard unlocks save")
	corrupt=JSON.parse_string(FileAccess.get_file_as_string(temp_path("gg_game_session_manual.json")))
	var bad_payload=JSON.parse_string(corrupt.payload); bad_payload.state.domains.game.last_fish="bad"
	corrupt.payload=JSON.stringify(bad_payload); corrupt.checksum=corrupt.payload.sha256_text()
	f=FileAccess.open(temp_path("gg_game_session_bad.json"),FileAccess.WRITE); f.store_string(JSON.stringify(corrupt)); f.close()
	var active=run(blocked,"fish_start")
	var live=blocked.fishing_session; before=blocked.ledger.to_json()
	check(not blocked.load_game(temp_path("gg_game_session_bad.json")).ok and blocked.ledger.to_json()==before and blocked.fishing_session==live,"bad result leaves live session unchanged")
	run(blocked,"activity_discard",{"session_id":active.session_id})
	print("GAME_SESSION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
