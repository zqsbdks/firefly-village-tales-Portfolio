extends "res://tests/clear_farm/test_clear_farm_naturalist.gd"
const WorldClock = preload("res://core/world_clock.gd")

func at_board(s) -> void:
	goto(s,Map.ORDER_BOARD.area,Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,10))

func test_orders() -> void:
	check(World.walkable(Map.ORDER_BOARD.area,Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,10)),"order board front is walkable")
	for season in Config.SEASON_ORDERS:
		check(Config.SEASON_ORDERS[season].size()==2,"two source orders for "+season)
		for order in Config.SEASON_ORDERS[season]:
			for item in order.items: check(Config.items().has(item),"ordered item registered: "+item)
			for item in order.reward: check(Config.items().has(item),"reward item registered: "+item)
	var s=new_session()
	var order=s.season_order_status()
	check(order.key=="1:spring" and order.id in ["spring_feast","jam_order"],"spring order is one of the two source orders")
	check(s._season_order("1:spring").id==s.season_order_status().id,"order is fixed for the save and season")
	var needs={}
	for item in order.items: needs[item.id]=int(item.required)+1
	ingredients(s,needs,0)
	reject(s,"order_deliver",{"item_id":order.items[0].id,"quantity":1},"delivery requires the board")
	at_board(s)
	reject(s,"order_deliver",{"item_id":"wood" if order.items[0].id!="wood" else "stone","quantity":1},"only ordered items")
	var first=order.items[0]
	var request=identified(s,{"item_id":first.id,"quantity":2},"order_part")
	run(s,"order_deliver",request)
	check(s.season_order_status().items[0].delivered==2 and s._quantity(first.id)==int(first.required)-1,"partial delivery counts and consumes")
	var before=s.ledger.to_json()
	check(s.command("order_deliver",request).get("replayed",false) and s.ledger.to_json()==before,"delivery replay is idempotent")
	var money=int(s.view().money)
	var last={}
	for item in s.season_order_status().items: last=run(s,"order_deliver",{"item_id":item.id,"quantity":999})
	var status=s.season_order_status()
	check(status.completed and last.result.season_order.completed,"order completes when every item is in")
	for item in status.items: check(s._quantity(item.id)==1,"only the remaining need was taken: "+item.id)
	check(int(s.view().money)==money+int(status.reward.money),"completion pays money")
	for item in status.reward.get("items",[]): check(s._quantity(item.id)>=int(item.quantity),"reward item "+item.id)
	reject(s,"order_deliver",{"item_id":first.id,"quantity":1},"completed order takes nothing more")
	var save=temp_root+"/orders.json"
	check(s.save_game(save).ok,"save season order")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	var reloaded=loaded.load_game(save)
	check(reloaded.ok and loaded.season_order_status().completed,"completed order survives load: "+str(reloaded))
	var d=s._domains(s._snapshot())
	check(not s._valid_season_orders({"1:winter":{"order":"winter_forging","delivered":{},"completed_day":0}},d.clock),"future season record rejected")
	check(not s._valid_season_orders({"1:spring":{"order":"cold_drinks","delivered":{},"completed_day":0}},d.clock),"order from another season rejected")
	var other="jam_order" if order.id=="spring_feast" else "spring_feast"
	check(not s._valid_season_orders({"1:spring":{"order":other,"delivered":{},"completed_day":0}},d.clock),"order other than the save's pick rejected")
	var clock=WorldClock.new(); clock.configure(WorldClock.defaults())
	check(clock.raise_max_stamina(30).ok and clock.snapshot().max_stamina==330 and clock.snapshot().stamina==300,"stamina cap reward raises only the cap")
	check(not clock.raise_max_stamina(-1).ok,"negative cap change rejected")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_orders()
	print("Clear farm season orders: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

## 体力上限成长（用户 2026-11-13）：开局 300，第一次吃到每道滋补料理 +10，同一道再吃不加，非滋补料理不加；技能、修庙按等级和处数算。
func _tire(s, spent: float) -> void:
	var doc=JSON.parse_string(s.ledger.to_json())
	var clock=WorldClock.new()
	clock.load_json(doc.state.domains.game.clock)
	clock.spend_stamina(spent)
	doc.state.domains.game.clock=clock.to_json()
	doc.state.stamina=int(clock.snapshot().stamina)
	var ledger=s._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"tired fixture valid")
	s.ledger=ledger

func test_stamina_cap_growth() -> void:
	var s=new_session()
	check(int(s.view().max_stamina)==300 and Config.TONIC_DISHES.size()==10,"start cap 300 and ten tonic dishes")
	for id in Config.TONIC_DISHES: check(Config.foods().has(id),"tonic dish is edible: "+id)
	var tonic=str(Config.TONIC_DISHES[0]); var other_tonic=str(Config.TONIC_DISHES[1])
	ingredients(s,{tonic:3,other_tonic:1},0)
	_tire(s,100.0)
	var first=s.command("eat",{"item_id":tonic,"quality":0})
	check(first.get("ok",false) and int(s.view().max_stamina)==310 and int(first.result.get("stamina_cap",{}).get("gain",0))==10,"first tonic dish adds 10")
	_tire(s,100.0)
	check(s.command("eat",{"item_id":tonic,"quality":0}).get("ok",false) and int(s.view().max_stamina)==310,"same dish again adds nothing")
	_tire(s,100.0)
	check(s.command("eat",{"item_id":other_tonic,"quality":0}).get("ok",false) and int(s.view().max_stamina)==320,"another tonic dish adds 10")
	check(s._stamina_cap_extra(s._snapshot(),s._domains(s._snapshot()))==20,"derived extra counts the two tonic dishes")

