extends "res://tests/clear_farm/test_clear_farm_cooking.gd"

func pen(s) -> void:
	var rect=Map.pen_rect()
	# 2026-11-05 新农场的畜栏南边是一排篱笆（挡路），站在篱笆外面一格
	goto(s,"farm",Vector2(rect.get_center().x,rect.end.y+24))

func buy_tool(s,item:String,price:int) -> void:
	at_site(s,"suhe_ranch")
	var offer=""
	for merchant in s.view().merchants:
		if merchant.id=="suhe_ranch":
			for row in merchant.offers:
				if row.item_id==item:
					offer=row.offer_id;check(row.price==price,"source animal tool price")
	check(offer!="","animal tool actually listed")
	var money=int(s.view().money)
	run(s,"buy",{"offer_id":offer,"quantity":1})
	check(s._quantity(item)==1 and s.view().money==money-price,"real tool purchase")

func test_tools() -> void:
	var s=new_session();ingredients(s,{},5000)
	until(s,540);at_site(s,"suhe_ranch")
	var cow=run(s,"animal_buy",{"species":"cow"}).result.animal_id
	pen(s);run(s,"animal_grazing",{"enabled":false});run(s,"animal_feed",{"quantity":1})
	home(s);run(s,"sleep");pen(s)
	var animal=s.view().livestock.animals[0]
	check(animal.ready and animal.tool=="milker" and not animal.tool_owned,"ready cow reports missing milker")
	var before=s.ledger.to_json()
	check(s.command("animal_collect",{"animal_id":cow}).get("error")=="animal_tool_required" and s.ledger.to_json()==before,"missing tool has specific error and preserves ready milk")
	run(s,"animal_care",{"animal_id":cow})
	check(s.view().livestock.animals[0].ready and s.view().livestock.animals[0].touched,"empty-handed care still works without collecting milk")
	until(s,540)
	buy_tool(s,"milker",1000);buy_tool(s,"shears",1000)
	pen(s);check(s.view().livestock.animals[0].tool_owned,"purchased milker enables collection")
	run(s,"animal_collect",{"animal_id":cow})
	check(s._quantity("milk")==1 and s._quantity("milker")==1 and not s.view().livestock.animals[0].ready,"milk collected without consuming tool")
	reject(s,"animal_collect",{"animal_id":cow},"same milk cannot be collected twice")
	check(s.save_game(temp_root+"/animal_tools.json").ok,"save real purchases and milk")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/animal_tools.json").ok and loaded._quantity("milker")==1 and loaded._quantity("shears")==1 and loaded._quantity("milk")==1,"animal tools and milk survive reload")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_tools()
	print("Clear farm animal tools: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
