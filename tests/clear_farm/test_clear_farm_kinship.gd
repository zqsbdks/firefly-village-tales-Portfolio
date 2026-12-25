extends "res://tests/clear_farm/test_clear_farm_village_duels.gd"
## 风物志「乡情篇」（档案 §19，条件暂定）：56 名村民都认识到 1 星后在村长藤野宗平处全数达成，自今各家铺面全打九折。

func test_kinship() -> void:
	var s=new_session()
	ingredients(s,{"turnip":120,"potato":30},1000)
	check(not s._village_discount() and not s.chronicle_status().kinship.missing.is_empty(),"no discount before the chapter")
	# 2026-11-07 起村民是名册上的 56 人：傍晚 19:30 大家都在家还没睡，挨家去说话送礼，三天认识全村。
	for day in 3:
		while int(s.view().minute)<1170: check(s.advance_time(30.0,false).ok,"wait for the evening")
		for c in s.view().characters:
			var id=str(c.id)
			if meet(s,id):
				# 2026-11-07 起各人有礼物喜好（暂定），讨厌萝卜的送土豆。
				var item="potato" if s.Village.gift_tier(id,"turnip") in ["dislike","hate"] else "turnip"
				s.command("talk",{"npc_id":id}); s.command("gift",{"npc_id":id,"item_id":item,"quality":0})
		home(s); run(s,"sleep")
	check(s.chronicle_status().kinship.missing.is_empty(),"everyone is a friend now "+str(s.chronicle_status().kinship.missing))
	var price=func(): return int(s.view().get("merchants",[]).filter(func(m): return m.id=="mira_grocery")[0].offers[0].price) if s.view().has("merchants") else 0
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
	meet(s,"npc.fujino_sohei")
	run(s,"chronicle_claim",{"chapter":"kinship"})
	check(s._village_discount(),"the whole village gives ten percent off")
	reject(s,"chronicle_claim",{"chapter":"kinship"},"claimed once")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_kinship()
	print("Clear farm kinship: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
