extends "res://tests/clear_farm/test_clear_farm_festival.gd"
const TileMaps = preload("res://runtime/tile_maps.gd")
## 档案 §21 achievements: counters from real commands, permanent unlocks, unavailable ones listed.

func done(s, id: String) -> int:
	for row in s.achievements_status():
		if row.id==id: return int(row.done_day)
	return -1

func test_achievements() -> void:
	var s=new_session()
	var rows=s.achievements_status()
	# 2026-11-09：流萤村的一员（56 人都到 4 星）、两本合一本（钓齐当前鱼谱）也接通了，26 项都能达成，每项一份谢礼。
	# 2026-11-11 主管定按原件加回“通往溪谷”（修好去青叶峡的断桥），放回原件的位置，共 27 项。
	check(rows.size()==29 and rows.filter(func(r): return not r.available).size()==0 and rows.all(func(r): return not r.reward.is_empty()),"29 achievements (2026-11-13 加“流萤村的博物学者”; 2026-11-12 加“爷爷的笔记”; 通往溪谷 back as the 青叶峡 bridge 2026-11-11; 如期修复 added 2026-11-07), all reachable, each with a reward")
	check(done(s,"first_harvest")==0,"nothing achieved on a new farm")
	# 主管 2026-11-11 定：“通过虫神的考验”按打赢第 100 层的考验者算，条件文字和代码一致。
	var trial_row=rows.filter(func(r): return r.id=="trial_100")
	check(trial_row.size()==1 and str(trial_row[0].condition).begins_with("打赢") and str(trial_row[0].condition).contains("试炼之窟第 100 层") and str(trial_row[0].condition).ends_with("考验者"),"通过虫神的考验的条件写打赢考验者")
	var facts=s._achievement_facts(s._snapshot(),s._domains(s._snapshot()))
	check(int(facts.insect_species)==0 and int(facts.battles_won)==0 and int(facts.minerals)==0,"insect, battle and mineral counters start at zero")
	check(int(facts.min_stars)==0 and int(facts.insects_all)==0 and int(facts.fish_all)==0,"village, insect book and fish book goals start unmet")
	# Grow one turnip with real commands.
	var tile=Vector2i(66,20)
	var id=at(s,tile)
	run(s,"till",{"plot_id":id})
	run(s,"sow",{"plot_id":id,"crop_id":"turnip"})
	for day in 5:
		goto(s,"farm",beside(s,tile))
		s.command("water",{"plot_id":id,"operation_id":"w%d" % day,"request_seq":s.ledger.resource_snapshot().committed_seq+1,"save_id":s._save_id})
		home(s)
		run(s,"sleep",{"expected_day":int(s.view().day)})
		if plot(s,id).get("stage","")=="harvest": break
	goto(s,"farm",beside(s,tile))
	var harvested=run(s,"harvest",{"plot_id":id})
	check(harvested.result.get("achievements",[]).has("first_harvest") and done(s,"first_harvest")==int(s.view().day),"first harvest unlocks 第一份收获")
	check(int(s._snapshot().stats.harvested)>=1,"harvest counter grows")
	# 成就谢礼（2026-11-09）：第二天早上村务所来信附上。
	home(s)
	run(s,"sleep",{"expected_day":int(s.view().day)})
	var letter={}
	for l in s.letters_status().letters:
		if str(l.id)=="achievement_first_harvest": letter=l
	check(not letter.is_empty() and str(letter.sender)=="村务所" and not letter.attachments.is_empty() and "第一份收获" in str(letter.title),"the village office writes the next morning with a reward: "+str(letter))
	if not letter.is_empty() and not letter.attachments.is_empty():
		var item=str(letter.attachments.keys()[0]); var had=s._quantity(item)
		run(s,"letter_read",{"letter_id":"achievement_first_harvest"})
		check(s._quantity(item)==had+int(letter.attachments[item]),"the reward comes with the letter")
	check(s.save_game(temp_root+"/achievements.json").ok,"save with achievements")
	var again=Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root+"/achievements.json").ok and done(again,"first_harvest")>0,"achievements persist")

func test_second_year() -> void:
	var s=new_session()
	to_day(s,113)
	home(s)
	run(s,"sleep",{"expected_day":int(s.view().day)})
	check(done(s,"second_year")>0,"一年过去了 after the first year")

## 2026-11-11 加回原件的“通往溪谷”：修好御岳去青叶峡的断桥（真命令）就达成。
func test_valley() -> void:
	var s=new_session()
	var spot:=Vector2.ZERO
	for dy in range(-3,5):
		for dx in range(-3,6):
			var p:=(Vector2(6+dx,37+dy)+Vector2(0.5,0.5))*16.0
			if spot==Vector2.ZERO and TileMaps.walkable("misake",p) and World.gate_near("misake",p)=="aoba_bridge": spot=p
	check(spot!=Vector2.ZERO,"somewhere to stand by the broken bridge")
	goto(s,"misake",spot)
	check(done(s,"valley")==0,"通往溪谷 not yet")
	fixture_resources(s,6000,[{"id":"wood","quantity":99,"quality":0},{"id":"wood","quantity":51,"quality":0},{"id":"stone","quantity":99,"quality":0},{"id":"stone","quantity":1,"quality":0},{"id":"iron_ore","quantity":10,"quality":0}])
	var mended=run(s,"gate_open",{"gate_id":"aoba_bridge"})
	check(mended.get("result",{}).get("achievements",[]).has("valley") and done(s,"valley")==int(s.view().day),"mending the 青叶峡 bridge unlocks 通往溪谷")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_achievements()
	test_second_year()
	test_valley()
	print("Clear farm achievements: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
