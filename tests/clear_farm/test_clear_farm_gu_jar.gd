extends "res://tests/clear_farm/test_clear_farm_feeding.gd"
## 养蛊瓮（用户 2026-11-02）：同体型、同类、都是 1 级的 3～6 只成虫封 3 天；开瓮时真实斗虫到只剩一只，输的死去；
## 活下来的那只成长加速 15%、得「蛊王」；一只虫一生只能进一次瓮；回放与开瓮结果一致。

## 抓成虫，直到有 3 只同体型的普通虫。
func trio(s) -> Array:
	for attempt in 12:
		var groups={}
		for row in s.view().insects:
			if not row.adult or int(row.level)!=1: continue
			var size=s.Config.insect_size(str(row.name))
			if not groups.has(size): groups[size]=[]
			groups[size].append(str(row.id))
		for size in groups:
			if groups[size].size()>=3: return groups[size].slice(0,3)
		adult(s)
	return []

func test_core() -> void:
	var D=load("res://core/insect_domain.gd")
	var b={"stats":{},"growth":{},"fed":{},"level":10}
	for attr in D.ATTRS: b.stats[attr]=10; b.growth[attr]=1.0; b.fed[attr]=0
	var plain=D.stats_of(b)["攻击"]
	b["gu"]=1
	var king=D.stats_of(b)["攻击"]
	check(absf(plain-19.0)<0.001 and absf(king-(10.0+9.0*1.15))<0.001,"a gu king grows 15% faster per level")

func test_jar() -> void:
	var s=new_session()
	var bugs=trio(s)
	check(bugs.size()==3,"three level-1 adults of one size")
	if bugs.size()<3: return
	ingredients(s,{"stone":20,"wood":10,"amber":1},0)
	home(s); reject(s,"craft",{"recipe_id":"gu_jar"},"the gu jar waits for the worship hall repair")
	Session.unlock_all=true
	run(s,"craft",{"recipe_id":"gu_jar"})
	check(s._quantity("gu_jar")==1,"a gu jar is crafted at home")
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"gu_jar"})
	reject(s,"gu_seal",{"plot_id":plot,"insects":bugs.slice(0,2)},"at least three insects")
	# 取名字（2026-11-16）：封进瓮里名字先留着；开瓮后活下来的带着名字回来，死掉的名字清掉。
	run(s,"insect_name_many",{"names":{bugs[0]:"甲",bugs[1]:"乙",bugs[2]:"丙"}})
	run(s,"gu_seal",{"plot_id":plot,"insects":bugs})
	check(bugs.all(func(id): return not s._snapshot().insects.bugs.has(id)),"sealed insects leave the box")
	check(s._snapshot().get("insect_names",{}).size()==3,"封在瓮里的虫名字还留着")
	reject(s,"machine_take",{"plot_id":plot},"a sealed jar cannot be picked up")
	reject(s,"gu_open",{"plot_id":plot},"the jar opens after three days")
	var file=temp_root+"/gu.json"
	check(s.save_game(file).ok,"save with a sealed jar")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok,"a sealed jar loads")
	for i in 3:
		home(s); run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	var opened=run(s,"gu_open",{"plot_id":plot})
	if not opened.get("ok",false): return
	var gu=opened.result.gu; var winner=str(gu.winner)
	var left=s._snapshot().insects.bugs.keys().filter(func(id): return id in bugs)
	check(left==[winner] and int(gu.eaten)==2 and gu.matches.size()==2,"one insect comes out, the other two are gone")
	check(gu.get("nicks",{}).size()==3 and str(gu.nicks.get(bugs[0],""))=="甲","开瓮结果带上瓮里每只取的名字（过了三天还在）")
	check(s._snapshot().get("insect_names",{}).keys()==[winner] and str(s.view().insects.filter(func(x): return x.id==winner)[0].nickname)==str(gu.nicks[winner]),"活下来的带着名字回来，死掉的名字清掉")
	var king=s.view().insects.filter(func(x): return x.id==winner)[0]
	check(int(king.gu)==1 and "蛊王" in king.mark_names and int(king.level)==1,"the survivor keeps level 1, carries its feast and the gu king mark")
	# 回放：同样的双方与种子重打，胜者相同。
	var m=gu.matches[0]; var replay=s.Arena.new(); replay.configure(m.left,m.right,s.Config.battle_options(),int(m.seed)) # 和开瓮一样的场地参数（2026-11-12 起开赛用 battle_options）
	for step in 2000:
		if not replay.snapshot().result.is_empty(): break
		replay.advance(0.5)
	var again=str(replay.snapshot().result.get("winner",""))
	# 两只同一刻倒下（双倒）核心判平局，开瓮照规则让剩血比例高的活下来（一样高时左边那只）；回放按同一条规则对。
	if again=="draw":
		var ratios: Array=replay.snapshot().result.get("remaining_ratios",[0.0,0.0])
		again=str(m.a) if float(ratios[0])>=float(ratios[1]) else str(m.b)
	check(again==m.winner,"a replay repeats the jar fight")
	var reloaded=Session.new(); reloaded.configure_map("clear_farm")
	check(s.save_game(file).ok and reloaded.load_game(file).ok,"the gu king survives a reload")
	# 一只虫一生只能进一次瓮。
	reject(s,"gu_seal",{"plot_id":plot,"insects":[winner,winner,winner]},"no repeat feasts")
	test_replay_ui(s, gu)

func test_replay_ui(s, gu: Dictionary) -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	root.add_child(farm)
	farm.set_process(false)
	farm.session = s
	farm.focused = true
	farm.gu_matches = gu.matches
	farm.gu_names = gu.names
	farm.gu_nicks = gu.nicks
	farm.show_gu_result(str(gu.winner), int(gu.eaten), bool(gu.king))
	var buttons: Array[Button] = []
	for child in farm.modal_body.get_children():
		if child is Button: buttons.append(child)
	check(buttons.size() == gu.matches.size(), "每一场养蛊对局都有回放按钮")
	if not buttons.is_empty():
		var initial: String = s.ledger.to_json()
		var match_data: Dictionary = gu.matches[0]
		# 2026-11-19 弹窗图形化：按钮只显示场次号，双方名字在悬停提示里。
		var replay_tip := buttons[0].text + buttons[0].tooltip_text
		check(str(gu.nicks[match_data.a]) in replay_tip and str(gu.nicks[match_data.b]) in replay_tip, "回放按钮保留双方名字")
		buttons[0].pressed.emit()
		check(farm.battle_id == "replay" and farm.replay_arena != null and s.battle_arena == null, "按钮打开独立回放的斗盆")
		var show = farm.battle_canvas
		if show != null and farm.replay_arena != null:
			check(show.content_visuals.nicks == {match_data.a: gu.nicks[match_data.a], match_data.b: gu.nicks[match_data.b]}, "回放名牌使用开瓮时的双方昵称")
			for frame in 4000:
				farm._advance_battle(0.1)
				show._process(0.1)
				if show.phase == "report": break
			check(show.phase == "report", "回放能播放至战报")
			if show.phase == "report":
				show._on_button("continue")
				check(farm.battle_id.is_empty() and farm.replay_arena == null and str(gu.nicks[match_data.winner]) in farm.message, "继续后退出回放，结果显示开瓮记下的赢家")
			check(s.ledger.to_json() == initial, "回放全程不重复结算")
	farm.queue_free()

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	call_deferred("_run_gu_jar")

func _run_gu_jar() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_core()
	test_jar()
	await process_frame
	print("Clear farm gu jar: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
