extends "res://tests/clear_farm/test_clear_farm_animal_tools.gd"

func adopt(s, kind: String = "cat") -> void:
	home(s);run(s,"sleep");until(s,540);at_site(s,"suhe_ranch")
	run(s,"pet_adopt",{"kind":kind});home(s)

func ranching(s) -> int:
	for skill in s.view().progression.skills:
		if skill.id=="ranching": return int(skill.xp)
	return -1

func test_pet() -> void:
	var s=new_session();until(s,540);at_site(s,"suhe_ranch")
	reject(s,"pet_adopt",{"kind":"cat"},"cannot adopt on day one")
	home(s);run(s,"sleep");at_site(s,"suhe_ranch")
	reject(s,"pet_adopt",{"kind":"cat"},"ranch closed before nine")
	until(s,540);home(s)
	reject(s,"pet_adopt",{"kind":"cat"},"adoption requires ranch")
	at_site(s,"suhe_ranch");reject(s,"pet_adopt",{"kind":"rabbit"},"unsupported pet")
	var money=int(s.view().money)
	run(s,"pet_adopt",{"kind":"cat"})
	check(s.view().money==money and s.view().livestock.pet.name=="小花","free cat with source default name")
	reject(s,"pet_adopt",{"kind":"dog"},"only one companion")
	reject(s,"pet_care",{"care":"touch"},"care requires home")
	reject(s,"pet_rename",{"name":"花花"},"rename requires home")
	buy_tool(s,"pet_food",40);buy_tool(s,"pet_toy",200)
	home(s)
	reject(s,"pet_care",{"care":"magic"},"unsupported care")
	var stamina=int(s.view().stamina);var water=s._quantity("water")
	var request=identified(s,{"care":"touch"},"pet_touch_once")
	run(s,"pet_care",request)
	var before=s.ledger.to_json()
	check(s.command("pet_care",request).get("replayed",false) and s.ledger.to_json()==before,"care receipt replay is idempotent")
	check(s.view().livestock.pet.affection==15 and ranching(s)==3,"touch adds fifteen affection and source three XP")
	run(s,"pet_care",{"care":"touch"})
	check(s.view().livestock.pet.affection==15 and ranching(s)==3,"repeat touch adds no affection or XP")
	for care in ["food","water","train"]:
		run(s,"pet_care",{"care":care})
		reject(s,"pet_care",{"care":care},"once daily "+care)
	var pet=s.view().livestock.pet
	check(pet.affection==50 and pet.training==10 and ranching(s)==12,"all four source care rewards")
	check(s._quantity("pet_food")==0 and s._quantity("pet_toy")==1 and s._quantity("watering_can")==1 and s._quantity("water")==water-1 and s.view().stamina==stamina-5,"exact consumables and stamina; reusable tools retained")
	for name in ["", "   ","字".repeat(33),42]:
		reject(s,"pet_rename",{"name":name},"invalid name")
	run(s,"pet_rename",{"name":"小团子"})
	check(s.save_game(temp_root+"/pet.json").ok,"save complete pet daily state")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/pet.json").ok and Inventory._encode(loaded._snapshot())==Inventory._encode(s._snapshot()),"all pet and existing state survives reload")
	run(s,"sleep")
	check(s.view().livestock.pet.affection==50 and not true in s.view().livestock.pet.care.values(),"cared day retains affection and resets every daily flag")
	run(s,"sleep")
	# 用户 2026-11-05：宠物好感不会掉（档案原写一天没照顾 -10）。
	check(s.view().livestock.pet.affection==50,"a neglected day keeps affection")
	var rainy=false
	for day in 10:
		run(s,"pet_care",{"care":"train"});run(s,"pet_care",{"care":"touch"});run(s,"sleep")
		var indoors=s.view().weather in ["rain","storm","snow","hail"]
		check(s.view().livestock.pet.indoors==indoors,"morning shelter follows actual new weather")
		rainy=rainy or indoors
	check(s.view().livestock.pet.training==100 and s._quantity("pet_toy")==1,"training caps at one hundred and never consumes toy")
	check(rainy,"natural weather includes indoor shelter coverage")
	var dog=new_session();adopt(dog,"dog")
	check(dog.view().livestock.pet.name=="阿黄","dog source default name")
	check(Config.survival_items().pet_toy.type=="animal_tool","pet toy uses protected tool survival category")

func test_shortages_and_migration() -> void:
	for missing in ["food","water","can","toy","stamina"]:
		var s=new_session();adopt(s)
		var slots=[]
		for row in [{"id":"watering_can","quantity":1,"quality":0},{"id":"water","quantity":1,"quality":0},{"id":"pet_toy","quantity":1,"quality":0}]:
			if (missing=="can" and row.id=="watering_can") or (missing=="water" and row.id=="water") or (missing=="toy" and row.id=="pet_toy"):continue
			slots.append(row)
		fixture_slots(s,slots)
		if missing=="stamina":
			var doc=JSON.parse_string(s.ledger.to_json());doc.state.stamina=4
			var ledger=s._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"low stamina fixture");s.ledger=ledger
		var care="food" if missing=="food" else ("water" if missing in ["water","can"] else "train")
		reject(s,"pet_care",{"care":care},"missing "+missing)
		check(not s.view().livestock.pet.care[care],"failure leaves daily allowance unused")
	var blocked=new_session();adopt(blocked);run(blocked,"pet_care",{"care":"touch"})
	write_text(temp_root+"/not_directory","block")
	blocked.autosave_path=temp_root+"/not_directory/auto.json"
	reject(blocked,"sleep",{},"failed autosave preserves pet care and affection")

## 档案 §5 巡园拾回好东西捎家来: from affection 300 the pet sometimes brings home wild fruit or a branch.
func test_pet_fetch() -> void:
	var s=new_session(); adopt(s)
	check(s.view().pet_fetch.is_empty(),"no fetching below 300 affection")
	reject(s,"pet_fetch",{},"nothing to take yet")
	var file=temp_root+"/pet_fetch.json"
	check(s.save_game(file).ok,"save with a new pet")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	root.state.domains.game.livestock.pet.affection=600
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	s=Session.new(); s.configure_map("clear_farm")
	check(s.load_game(file).ok,"an affectionate pet loads")
	var brought={}
	for day in 60:
		home(s)
		if not s.view().pet_fetch.is_empty(): brought=s.view().pet_fetch; break
		run(s,"pet_care",{"care":"touch"}); run(s,"sleep")
	check(not brought.is_empty() and brought.item in ["wild_berry","wood"],"the pet brings something home within sixty days")
	if brought.is_empty(): return
	var before=s._quantity(str(brought.item))
	run(s,"pet_fetch",{})
	check(s._quantity(str(brought.item))==before+1 and s.view().pet_fetch.is_empty(),"taken once a day")
	reject(s,"pet_fetch",{},"only one find a day")
	check(s.save_game(file).ok,"save after taking the find")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"the find record re-validates on load")

## 宠物能力第一步（用户 2026-11-02，数值暂定）：五种玩具分开训练、跟着出门、放牧、小背包、跑腿送礼。
func loving(s, love: int):
	var file=temp_root+"/pet_love.json"
	s.save_game(file)
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	root.state.domains.game.livestock.pet.affection=love
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"a pet with %d affection loads" % love)
	return again
func test_pet_abilities() -> void:
	var s=new_session(); adopt(s)
	home(s); reject(s,"pet_follow",{"on":true},"following needs 200 affection")
	ingredients(s,{"pet_whistle":1,"pet_harness":1,"pet_envelope":1,"pet_sniff_bag":1,"turnip":5},5000)
	s=loving(s,1000)
	home(s)
	run(s,"pet_care",{"care":"pet_whistle"}); run(s,"pet_care",{"care":"pet_harness"})
	reject(s,"pet_care",{"care":"pet_whistle"},"each toy once a day")
	var pet=s.view().livestock.pet
	check(int(pet.drills.herd)==10 and int(pet.drills.pack)==10 and int(pet.training)==0,"each toy trains its own skill")
	run(s,"pet_follow",{"on":true})
	check(s.view().livestock.pet.follow,"the pet follows")
	run(s,"pet_pack_put",{"item_id":"turnip","quality":0,"quantity":3})
	check(s._quantity("turnip")==2 and s.view().pet_pack.stacks.size()==1 and int(s.view().pet_pack.slots)==2,"the little pack holds things")
	goto(s,"farm",Vector2(200,900))
	run(s,"pet_pack_take",{"item_id":"turnip","quality":0,"quantity":1})
	check(s._quantity("turnip")==3,"a following pet's pack opens anywhere")
	home(s)
	run(s,"pet_gift",{"npc_id":"npc.fujino_sohei","item_id":"turnip","quality":0})
	reject(s,"pet_gift",{"npc_id":"npc.fujino_sohei","item_id":"turnip","quality":0},"one errand a day at first")
	check(int(s.view().social["npc.fujino_sohei"].npc.points)>0,"the pet's gift reaches the mayor")
	var file=temp_root+"/pet_skills.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().livestock.pet.follow,"pet skills survive a reload")
## 捡拾（好感 400）与寻宝（好感 1000），用户 2026-11-02。
func test_pet_pickup_treasure() -> void:
	var s=new_session(); adopt(s); s=loving(s,1000); home(s)
	check(s.view().pet_treasures.is_empty() and float(s.view().pet_reach)==0.0,"a pet at home neither fetches nor hunts")
	run(s,"pet_follow",{"on":true})
	check(float(s.view().pet_reach)==32.0,"untrained fetching reaches two tiles")
	goto(s,Map.forage_area("forage_forest_1"),Map.forage_spot("forage_forest_1")+Vector2(31,0))
	run(s,"forage_gather",{"spot_id":"forage_forest_1"})
	goto(s,Map.forage_area("forage_forest_2"),Map.forage_spot("forage_forest_2")+Vector2(40,0))
	reject(s,"forage_gather",{"spot_id":"forage_forest_2"},"beyond the pet's reach stays out of reach")
	var spots=s.view().pet_treasures
	# 2026-11-05 户外只剩农场和商店街两张图，当天不一定埋着东西：睡到有为止（好感不会掉；醒来再叫宠物跟着）。
	for i in 30:
		if not spots.is_empty(): break
		home(s); run(s,"sleep"); until(s,540); home(s); run(s,"pet_follow",{"on":true}); spots=s.view().pet_treasures
	check(not spots.is_empty() and spots.all(func(t): return not World.AREAS[t.area].get("interior",false) and World.walkable(t.area,Vector2(t.x,t.y),s._cleared(s._snapshot()))),"treasure lies on walkable outdoor ground")
	if spots.is_empty(): return
	var t=spots[0]
	goto(s,str(t.area),Vector2(t.x,t.y)+Vector2(40,0))
	reject(s,"pet_dig",{"treasure_id":t.id},"dig where the pet points")
	goto(s,str(t.area),Vector2(t.x,t.y))
	var before=s._quantity(str(t.item))
	run(s,"pet_dig",{"treasure_id":t.id})
	check(s._quantity(str(t.item))==before+1 and not s.view().pet_treasures.any(func(x): return x.id==t.id),"the dug treasure is gone for today")
	reject(s,"pet_dig",{"treasure_id":t.id},"one dig per spot a day")
	var file=temp_root+"/pet_treasure.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().pet_treasures.size()==spots.size()-1,"dug spots survive a reload")
func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_pet();test_shortages_and_migration();test_pet_fetch();test_pet_abilities();test_pet_pickup_treasure()
	print("Clear farm pet: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
