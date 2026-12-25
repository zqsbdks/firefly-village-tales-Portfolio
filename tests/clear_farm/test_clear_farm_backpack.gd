extends "res://tests/clear_farm/test_clear_farm_cooking.gd"
## 档案 §1 背包: 12/24/36/48 slots; 2026-11-11 起新档开局 24 格（主管定），在杂货店升到 36、48；格位固定，工具也占格。

func cell(s, i: int):
	return s.view().bag.slots[i]

func test_slots() -> void:
	var s=new_session()
	var bag=s.view().bag
	check(bag.capacity==24 and bag.row==12 and bag.rows==2 and bag.slots.size()==24,"24 carried slots on a new farm (2026-11-11)")
	# 2026-11-12 开局只有镰刀、锄头、镐子、斧头、水壶（种子在家里种子袋），这组测真开局，不补老开局的网和竿。
	check(bag.slots.filter(func(c): return c==null).size()==19,"开局五样工具，留出 19 格")
	check(cell(s,0).id=="tool_05_1" and cell(s,1).id=="hoe" and cell(s,2).id=="pickaxe" and cell(s,3).id=="axe" and cell(s,0).tool,"镰刀、锄头、镐子、斧头排在快捷栏最前面")
	check(bag.slots.filter(func(c): return c!=null and c.id=="water").is_empty(),"water in the can takes no slot")
	run(s,"slot_move",{"from":0,"to":11})
	check(cell(s,0)==null and cell(s,11).id=="tool_05_1","move into an empty slot")
	run(s,"slot_move",{"from":11,"to":2})
	check(cell(s,2).id=="tool_05_1" and cell(s,11).id=="pickaxe","moving onto a taken slot swaps")
	reject(s,"slot_move",{"from":0,"to":5},"an empty slot cannot move")
	reject(s,"slot_move",{"from":2,"to":24},"no slot beyond the backpack")
	ingredients(s,{"miso_soup":1},s.view().money)
	check(cell(s,0).id=="miso_soup","a new stack takes the lowest free slot")
	run(s,"slot_move",{"from":0,"to":10})
	run(s,"till",{"plot_id":at(s,Vector2i(66,20))})
	run(s,"eat",{"item_id":"miso_soup","quality":0})
	check(cell(s,10)==null and cell(s,0)==null and cell(s,2).id=="tool_05_1","eating the meal empties its slot; others stay put")
	check(s.save_game(temp_root+"/bag.json").ok,"save the arranged bag")
	var again=Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root+"/bag.json").ok and cell(again,2).id=="tool_05_1" and cell(again,11).id=="pickaxe","slots persist")

func test_capacity() -> void:
	var s=new_session()
	var full=[]
	for i in 24: full.append({"id":"turnip_seed" if i==0 else ["fiber","stone","wood"][i%3],"quantity":99,"quality":0})
	full[1]={"id":"hoe","quantity":1,"quality":0}
	fixture_resources(s,50000,[])
	fixture_slots(s,full)
	check(s.view().bag.slots.filter(func(c): return c==null).is_empty(),"every carried slot taken")
	until(s,540); at_site(s,"mira_grocery")
	var offer=""
	for merchant in s.view().merchants:
		if merchant.id=="mira_grocery":
			for entry in merchant.offers:
				if offer=="" and s._quantity(str(entry.item_id))==0 and str(entry.get("locked_reason",""))=="": offer=entry.offer_id
	check(offer!="","the grocery sells something new")
	reject(s,"buy",{"offer_id":offer,"quantity":1},"a 25th stack does not fit")
	check(s.view().bag.upgrade.price==8000 and s.view().bag.upgrade.slots==36,"first upgrade from the 24-slot start offered")
	var money=int(s.view().money)
	run(s,"backpack_upgrade")
	check(s.view().bag.capacity==36 and s.view().bag.rows==3 and int(s.view().money)==money-8000,"36-slot backpack for 8000G (provisional)")
	run(s,"buy",{"offer_id":offer,"quantity":1})
	check(cell(s,24)!=null and cell(s,24).quantity==1,"the new stack lands in the first new slot")
	run(s,"backpack_upgrade")
	check(s.view().bag.capacity==48 and s.view().bag.rows==4 and s.view().bag.upgrade.is_empty(),"48 slots is the largest backpack")
	reject(s,"backpack_upgrade",{},"no third upgrade")
	home(s)
	reject(s,"backpack_upgrade",{},"upgrades are sold at the grocery")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	roomy_bag = false
	old_start_kit = false
	test_slots()
	test_capacity()
	print("Clear farm backpack: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
