extends "res://tests/clear_farm/test_clear_farm_festival.gd"
## 风物志「天时篇」 (seven weathers) unlocks the 周六早市 at the village stall (档案 §10/§19).

func market_offer(item: String) -> String:
	for offer in Session.Economy.offers():
		if offer.shop=="saturday_market" and offer.item==item: return offer.reference_id
	return ""

func at_market(s) -> void:
	goto(s,Map.SITES.saturday_market.area,Vector2(Map.SITES.saturday_market.position[0],Map.SITES.saturday_market.position[1]))

func test_weather_chapter() -> void:
	var s=new_session()
	check(s.chronicle_status().weather.seen>=1 and s.chronicle_status().weather.missing.size()<7,"today's weather counts")
	at_mayor(s)
	reject(s,"chronicle_claim",{"chapter":"weather"},"weather chapter incomplete on day 1")
	var days=0
	while not s.chronicle_status().weather.missing.is_empty() and days<224:
		check(s.advance_time(1200.0,false).ok,"live another day")
		days+=1
	check(s.chronicle_status().weather.missing.is_empty(),"all seven weathers met within two years (%d days)" % days)
	at_mayor(s)
	var claimed=run(s,"chronicle_claim",{"chapter":"weather"})
	check(claimed.result.chronicle.unlock=="saturday_market","weather chapter unlocks market")
	reject(s,"chronicle_claim",{"chapter":"weather"},"weather chapter once")

func at_mayor(s) -> void:
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
	var npc=mayor(s)
	goto(s,npc.area,Vector2(npc.position[0],npc.position[1]))

func unlock_market(s) -> void:
	# Explicit chronicle fixture; the chapter itself is covered above.
	var doc=JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.chronicle={"weather":1}
	var candidate=s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok",false),"chronicle fixture valid")
	s.ledger=candidate

func test_market() -> void:
	var s=new_session()
	var offer=market_offer("turnip_seed")
	check(offer!="" and market_offer("insect_jelly")!="","market sells source seeds and insect jelly")
	to_day(s,6)
	to_minute(s,500)
	at_market(s)
	reject(s,"buy",{"offer_id":offer,"quantity":1},"market locked before 天时篇")
	unlock_market(s)
	fixture_resources(s,1000,[])
	var seeds=s._quantity("turnip_seed"); var money=int(s.view().money)
	run(s,"buy",{"offer_id":offer,"quantity":2})
	check(s._quantity("turnip_seed")==seeds+2 and int(s.view().money)==money-60,"Saturday market sells at source price 30")
	goto(s,"farm",Vector2(200,900))
	reject(s,"buy",{"offer_id":offer,"quantity":1},"must stand at the market stall")
	at_market(s)
	to_minute(s,850)
	reject(s,"buy",{"offer_id":offer,"quantity":1},"market closes at 14:00")
	to_day(s,7)
	to_minute(s,500)
	at_market(s)
	reject(s,"buy",{"offer_id":offer,"quantity":1},"market only on Saturdays")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_weather_chapter()
	test_market()
	print("Clear farm market: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
