extends "res://tests/clear_farm/clear_farm_world_base.gd"
## Real fish sessions establish the catalog; only stamina/capacity fixtures are synthetic.
const FishHands = preload("res://tools/qa/year_bot/fish_hands.gd")

func endurance(s) -> void:
	var doc=JSON.parse_string(s.ledger.to_json())
	var clock=Session.Clock.new()
	clock.load_json(doc.state.domains.game.clock)
	var state=JSON.parse_string(clock.to_json())
	state.state.stamina=100; state.state.exhausted=false
	check(clock.load_json(JSON.stringify(state)).ok,"test endurance clock fixture")
	doc.state.domains.game.clock=clock.to_json();doc.state.stamina=100
	var candidate=s._ledger();check(candidate.load_json(JSON.stringify(doc)).ok,"test endurance ledger fixture");s.ledger=candidate

func collect(s, target:int) -> void:
	# 2026-11-05 农场以外的钓场随地图删了，只在农场池塘钓。
	var site="pond"
	for attempt in 200:
		if s.fish_book_status().count>=target:return
		if s.view().stamina<10:endurance(s)
		goto(s,"farm",water_position())
		var start=run(s,"fish_start",{"site_id":site,"bait":false})
		if not start.ok:return
		var id=s._snapshot().fishing_state.active.encounter.species_id
		if s.view().progression.catalog.any(func(entry):return entry.id==id):
			run(s,"activity_discard",{"session_id":start.session_id});continue
		# 2026-11-17：钓鱼 bite 9 以后老拉法（张力低于 0.6 就跟着鱼拉）拉不住部分鱼（fish_22_1 等断线），
		# 这里照 outdoor_view 换成整年试玩器里不出错的那版拉法，固定随机种子；钓鱼数值不动。
		var hands:={};var rng:=RandomNumberGenerator.new();rng.seed=5
		for step in 12000:
			var f=s.fishing_session.snapshot()
			if f.state=="TERMINAL":break
			if f.state=="BITE":s.fishing_session.pull_hook();continue
			var keys:Array=FishHands.ideal_keys(f,hands,rng)
			s.fishing_session.advance(.01,keys[0],keys[1])
		check(s.fishing_session.snapshot().result.get("caught",false),"real fish fight succeeds")
		run(s,"fish_finish",{"session_id":start.session_id})
	check(false,"enough distinct spring fish found")

func test_rewards() -> void:
	var s=new_session();endurance(s)
	check(s.fish_book_status().count==0 and s.fish_book_status().total==s._fish_total() and s._fish_total()>=9,"book total follows the fish actually in the game")
	var rows=s.fish_book_status().rows
	check(rows.size()==5 and rows[3].id=="all" and int(rows[3].species)==s._fish_total() and not rows[3].ready,"full-book prize listed with the live total")
	# 2026-11-12：第一次钓到惊蛰鲤以后在渔具摊领稀罕龙神鳞（竿饰）。
	check(rows[4].id=="jingzhe" and not rows[4].ready,"dragon scale row waits for the first spring-thunder carp")
	reject(s,"fish_book_claim",{"milestone":"all"},"full-book prize needs every species")
	at_site(s,"laozhou_fishing")
	reject(s,"fish_book_claim",{"milestone":"3"},"empty book")
	reject(s,"fish_book_claim",{"milestone":"32"},"underground completion not invented")
	reject(s,"fish_book_claim",{"milestone":"3","species":3},"client cannot supply progress")
	collect(s,3)
	home(s);reject(s,"fish_book_claim",{"milestone":"3"},"claim requires old Zhou")
	at_site(s,"laozhou_fishing")
	# 2026-11-12 村民生活改造起最早 6:00 才从家里出门：等滨野庄吉走到摊上再领
	for wait in 90:
		if s._keeper_here("laozhou_fishing"): break
		s.advance_time(15.0,false)
	check(s._keeper_here("laozhou_fishing"),"Hamano is at the stall (minute %d)" % int(s.view().minute))
	var bait=s._quantity("bait");var money=int(s.view().money)
	var request=identified(s,{"milestone":"3"},"fish_book_first")
	run(s,"fish_book_claim",request);run(s,"fish_book_claim",request)
	check(s._quantity("bait")==bait+20 and int(s.view().money)==money,"three species pays twenty bait exactly once")
	reject(s,"fish_book_claim",{"milestone":"3"},"already claimed tier")
	check(s.save_game(temp_root+"/fish_book_three.json").ok,"save first milestone and catches")
	var restored=Session.new();restored.configure_map("clear_farm")
	check(restored.load_game(temp_root+"/fish_book_three.json").ok,"reload first milestone with acquisition receipts")
	at_site(restored,"laozhou_fishing")
	reject(restored,"fish_book_claim",{"milestone":"3"},"reload cannot duplicate reward")
	# 6 种、9 种两档：农场池塘全年只有五六种鱼凑不出来（2026-11-05 别的钓场随地图删了），等新地图的钓场接上再恢复。

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_hint_and_notes()
	test_legendary_preview()
	test_rewards()
	print("Clear farm fish book: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)


func test_hint_and_notes() -> void:
	var s = new_session()
	var before: String = s.ledger.to_json()
	var sample: Dictionary = s.daily_fish_hint()
	check(not sample.is_empty() and sample == s.daily_fish_hint(), "the sample repeats under the same fishing conditions")
	check(s.ledger.to_json() == before, "reading the fish hint leaves the ledger unchanged")
	var source: Dictionary = s.FarmFishing.ecology()
	var rules: Dictionary = source.species.get(sample.get("species_id", ""), {}).get("ecology", {})
	check("pond" in rules.get("locations_any", []) and "spring" in rules.get("seasons_any", []), "the hint is for a fish in the live farm pond")
	var f = s.FarmFishing
	check(f.book_note_level(0, 0, [25, 60]) == 0 and f.book_note_level(1, 25, [25, 60]) == 1, "base note begins after first catch")
	check(f.book_note_level(2, 49, [25, 60]) == 1 and f.book_note_level(3, 49, [25, 60]) == 2, "habit sample unlocks on three catches")
	check(f.book_note_level(9, 49, [25, 60]) == 2 and f.book_note_level(10, 49, [25, 60]) == 3, "veteran note unlocks on ten catches")
	check(f.book_note_level(1, 50, [25, 60]) == 3, "a large recorded catch opens the veteran note early")


func test_legendary_preview() -> void:
	var f = Session.FarmFishing
	var legendary: String = f.Ecology.species_id("惊蛰鲤")
	var host := {"runtime_map_id": "functional_farm", "site_id": "river", "day": 6, "season": "spring",
		"minute": 600, "weather": "storm", "player_position": [0, 0], "area": "farm", "verified_gates": {"bridge_repaired": false}}
	var identity := "save:jingzhe-preview"
	var cast := {}
	var seq := 0
	for i in range(2, 300):
		cast = f.prepare_context(host, identity, i, false, 0.0, 5, 3, 10, false, true, false, false, false,
			f.TREASURE_POOL_VERSION, f.TUNING_VERSION, 0, [], {}, f.FISH_POOL_VERSION, f.BITE_VERSION)
		if cast.get("ok", false) and cast.context.encounter.species_id == legendary:
			seq = i
			break
	check(seq > 0, "the spring storm can produce Jingzhe carp through the current fish pool")
	if seq == 0: return
	check(f.validate_context(cast.context, identity, seq), "the current cast replays with its existing context")
	var engine = f.Session.new()
	check(engine.configure(cast.engine_config, f.seed_for(identity, seq), cast.context.session_id).is_empty(), "the live legendary configuration starts")
	for i in 4000:
		if engine.snapshot().state == "BITE": break
		engine.advance(0.01)
	check(engine.pull_hook(), "the legendary fish hooks normally")
	var state := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var saw_leap := false
	for i in 3000:
		var snap: Dictionary = engine.snapshot()
		if snap.get("signature", {}).get("action", "") == "leap":
			saw_leap = true
			break
		if snap.state == "TERMINAL": break
		var keys: Array = FishHands.ideal_keys(snap, state, rng)
		engine.advance(0.01, keys[0], keys[1])
	check(saw_leap, "the existing bout shows the Jingzhe carp's leap")
