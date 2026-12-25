extends "res://tests/clear_farm/test_clear_farm_mine.gd"
## Talent choice through real play (own suite: about three minutes of mining).

## Real play to mining level 5: strike floor-1 nodes and go down new floors, sleeping each night.
func test_talent_choice() -> void:
	var s=_roster_session("talent_choice")
	ingredients(s,{"wood":20,"stone":15,"fiber":5},1000)
	at_temple(s); run(s,"temple_repair",{"id":"ruin_01"}); grass_altar(s)
	var days=0; var xp=0
	while xp<1000 and days<40:
		at_temple(s)
		var entered=s.command("mine_enter",{"floor":1})
		check(entered.get("ok",false),"采矿专项进入矿洞："+str(entered))
		if not entered.get("ok",false): return
		# Strikes cost 2 stamina; keep a margin and read the view only once a day.
		var budget=(int(s.view().stamina)-6)/2
		var nodes=s.mine_status().nodes.size()
		for i in nodes:
			var broken=false
			while not broken and budget>0:
				var hit=s.command("mine_hit",{"node":i}); budget-=1
				check(hit.get("ok",false),"采矿专项第 %d 天击打节点 %d：%s" % [days+1,i,str(hit)])
				if not hit.get("ok",false): return
				broken=hit.result.mine.broken
			if budget<=0: break
		var left=s.command("mine_leave",{})
		check(left.get("ok",false),"采矿专项离开矿洞："+str(left))
		if not left.get("ok",false): return
		home(s)
		var slept=s.command("sleep",{})
		check(slept.get("ok",false),"采矿专项日结："+str(slept))
		if not slept.get("ok",false): return
		days+=1
		xp=int(skill(s,"mining").xp)
		print("采矿专项：天数=%d；经验=%d；存档=%s" % [days,xp,s._save_id])
	check(int(skill(s,"mining").level)==5,"real mining reaches level 5")
	if int(skill(s,"mining").level)<5: return
	reject(s,"choose_talent",{"skill":"mining","tier":"10","choice":"iron_arm"},"level-10 talent stays locked at level 5")
	reject(s,"choose_talent",{"skill":"mining","tier":"5","choice":"archaeologist"},"only the two level-5 talents can be chosen")
	run(s,"choose_talent",{"skill":"mining","tier":"5","choice":"prospector"})
	check(skill(s,"mining").talents=={"5":"prospector","10":""} and s._has_talent(s._domains(s._snapshot()),"prospector"),"the chosen talent is recorded and active")
	reject(s,"choose_talent",{"skill":"mining","tier":"5","choice":"gem_hunter"},"a chosen talent cannot be changed")
	var file=temp_root+"/talent.json"
	check(s.save_game(file).ok,"save with a chosen talent")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and skill(loaded,"mining").talents["5"]=="prospector","the talent re-validates on load")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_talent_choice()
	print("Clear farm talent choice: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
