extends "res://tests/clear_farm/test_clear_farm_forage.gd"

func chapter(s, id: String) -> Dictionary:
	for row in s.naturalist_status().chapters:
		if row.id==id: return row
	return {}

func test_naturalist() -> void:
	var s=new_session()
	var all={}
	for id in Config.NATURALIST_CHAPTERS:
		for item in Config.NATURALIST_CHAPTERS[id].items: all[item]=2
	ingredients(s,all,1000)
	check(s.naturalist_status().chapters.size()==5,"five source chapters")
	goto(s,Map.forage_area("forage_forest_1"),Map.forage_spot("forage_forest_1"))
	reject(s,"naturalist_donate",{"item_id":"turnip"},"donation requires the museum desk")
	museum_desk(s)
	reject(s,"naturalist_donate",{"item_id":"wood"},"only listed specimens")
	reject(s,"naturalist_claim",{"chapter":"spring"},"claim needs every specimen")
	var request=identified(s,{"item_id":"turnip"},"donate_turnip")
	run(s,"naturalist_donate",request)
	check(s._quantity("turnip")==1 and chapter(s,"spring").items[0].donated,"one turnip becomes a specimen")
	var before=s.ledger.to_json()
	check(s.command("naturalist_donate",request).get("replayed",false) and s.ledger.to_json()==before,"donation replay is idempotent")
	reject(s,"naturalist_donate",{"item_id":"turnip"},"each specimen once")
	for item in Config.NATURALIST_CHAPTERS.spring.items.slice(1): run(s,"naturalist_donate",{"item_id":item})
	check(chapter(s,"spring").ready,"spring chapter ready")
	run(s,"naturalist_claim",{"chapter":"spring"})
	check(s._quantity("sprinkler")==4 and chapter(s,"spring").claimed,"spring gives four sprinklers")
	reject(s,"naturalist_claim",{"chapter":"spring"},"chapter once")
	check(not s._economy_context(s._domains(s._snapshot()).clock).unlocks.has("winter_seeds"),"winter seeds still locked")
	for item in Config.NATURALIST_CHAPTERS.autumn.items: run(s,"naturalist_donate",{"item_id":item})
	run(s,"naturalist_claim",{"chapter":"autumn"})
	check(s._quantity("cabbage_seed")==5 and s._quantity("spinach_seed")==5,"autumn gives cabbage and spinach seeds")
	check(s.naturalist_status().unlocks==["winter_seeds"],"autumn unlocks winter seeds")
	var money=int(s.view().money)
	# 2026-11-13 博物馆：交进博物笔记的同时算捐进博物馆，捐满总数的博物馆谢礼另算。
	var museum_money=0
	for item in Config.NATURALIST_CHAPTERS.winter.items: museum_money+=int(run(s,"naturalist_donate",{"item_id":item}).result.get("museum",{}).get("reward",{}).get("money",0))
	run(s,"naturalist_claim",{"chapter":"winter"})
	check(int(s.view().money)==money+5000+museum_money,"winter gives 5000G (museum thanks %d on top)" % museum_money)
	for item in Config.NATURALIST_CHAPTERS.wild.items: run(s,"naturalist_donate",{"item_id":item})
	run(s,"naturalist_claim",{"chapter":"wild"})
	check(s.naturalist_status().unlocks==["greenhouse_key","winter_seeds"],"wild chapter records the greenhouse key")
	check(not s._snapshot().get("achievements",{}).has("notes_done"),"four chapters do not finish the notes")
	for item in Config.NATURALIST_CHAPTERS.summer.items: run(s,"naturalist_donate",{"item_id":item})
	run(s,"naturalist_claim",{"chapter":"summer"})
	check(s._quantity("advanced_sprinkler")==2 and s._snapshot().get("achievements",{}).has("notes_done"),"summer gives two advanced sprinklers and all five chapters unlock the notes achievement")
	var save=temp_root+"/naturalist.json"
	check(s.save_game(save).ok,"save naturalist progress")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and chapter(loaded,"wild").claimed and chapter(loaded,"summer").claimed,"naturalist progress survives load")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_naturalist()
	print("Clear farm naturalist: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
