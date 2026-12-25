extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 八场节日的小游戏（2026-11-07，简单版，runtime/festival_games.gd）：一个存档从春 8 过到冬 28，每场按规则交成绩、
## 不合规则的被拒、每年一次、只记成绩不给金币；最后存读档核对。
const FestivalGames = preload("res://runtime/festival_games.gd")
const FestivalYears = preload("res://runtime/festival_years.gd")
const Loc = preload("res://runtime/localization.gd")
const FestivalDecor = preload("res://runtime/festival_decor.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	create_timer(300.0).timeout.connect(func(): quit(124))
	test_festival_parameters()
	test_festival_games_year()
	await test_festival_games_ui()
	print("Clear farm festival games: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_festival_parameters() -> void:
	check(FestivalGames.stamp_npc_times(0.0).is_empty(), "未走查路线时不编造盖章 NPC 秒数")
	check(FestivalGames.stamp_npc_times(100.0) == [90.0, 100.0, 120.0], "盖章 NPC 按同路线实测基准分三档")
	var tied := FestivalGames.stamp_ranking(90.0,100.0)
	check(tied.size()==6 and tied[1].place==1 and tied[2].place==3 and tied[-1].place==4, "五位候选与玩家按百分之一秒排序，同秒并列")
	check(is_equal_approx(FestivalGames.fishing_elapsed({"started":540}, 640),150.0), "旧钓鱼比赛保留已用的标准流速时长")
	var entry = {"item_id":"baked_potato","quality":2,"material":0,"purpose":1}
	var facts = {"inventory":{"baked_potato":{2:1}},"categories":{"baked_potato":"food"}}
	var bought = FestivalGames.finish("craft",entry,facts)
	check(bought.ok and int(bought.record.score)==60 and int(bought.record.place)==2, "无制作记录的商品仅得品质与填表分")
	facts.crafted = true
	var made = FestivalGames.finish("craft",entry,facts)
	check(made.ok and int(made.record.score)==80 and int(made.record.place)==1, "真实制作记录增加20分，同分并列")
	check(not FestivalGames.valid_record("festival.autumn_fishing:1",{"elapsed_seconds":481.0}), "读档拒绝越界活动秒数")

## 按当前地图的公开出口和实际跑速走参考路线。切图不计时，交卡前不停表。
func _walk_stamp_route(s) -> float:
	var course := FestivalGames.stamp_reference_course()
	var feel: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/control_feel.json"))
	var speed := float(feel.run_speed)
	var seconds := 0.0
	var pieces := {}
	for target in course.slice(1):
		var id: String = target[0]
		var route := Routes.route(s.current_area(),s.player_position,target[1],target[2])
		if not route.ok:
			check(false, "盖章基准路线缺段：" + id)
			return -1.0
		var legs: Array = route.legs
		for i in legs.size():
			var leg: Dictionary = legs[i]
			if not pieces.has(leg.area):
				pieces[leg.area]=FestivalDecor.pieces(FestivalGames.STAMP_RALLY,leg.area).filter(func(p): return p.blocks and FestivalDecor.texture(p.kind)!="")
			var path: PackedVector2Array = leg.points
			for j in range(1,path.size()):
				var length := path[j-1].distance_to(path[j])
				var steps := maxi(1,ceili(length/4.0))
				for step in range(1,steps+1):
					var to := path[j-1].lerp(path[j],float(step)/steps)
					s.set_player_position(to)
					if not s.player_position.is_equal_approx(to) or pieces[leg.area].any(func(p): return p.rect.has_point(to)):
						check(false, "盖章基准路线遇到不可走格：%s %s" % [leg.area,to])
						return -1.0
				var duration := length/speed
				s.advance_festival_activity(duration)
				seconds+=duration
			if i==legs.size()-1: continue
			var moved := false
			for exit in TileMaps.facts(str(leg.area)).exits:
				var target_map: Dictionary = s.World.tile_target(exit)
				if str(target_map.get("area",""))!=legs[i+1].area: continue
				if not TileMaps.exit_rect(exit).grow(12).has_point(s.player_position): continue
				if s.travel_tile(str(exit.name)).ok:
					moved=true
					break
			if not moved:
				check(false, "盖章基准路线切图走不通：%s → %s" % [leg.area,legs[i+1].area])
				return -1.0
		if id!="":
			if not s.command("festival_point",{"point":id,"choice":0}).ok:
				check(false, "盖章基准路线到台但无法盖章：" + id)
				return -1.0
	return seconds


## 界面：马戏团那天在会场开节日窗口，用画面把三项九轮玩满，交上 90 分。
func test_festival_games_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/festival_games_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	farm._close_modal()
	var s = farm.session
	to_day(s, 8)
	to_minute(s, 600)
	at_venue(s)
	farm._sync_view()
	farm._apply_area()
	farm.show_festival()
	check(farm.modal_kind == "festival" and farm.modal_body.get_child_count() >= 3, "the circus menu offers practice and the formal try")
	farm._play_festival("circus", true)
	var view = farm.festival_view
	check(is_instance_valid(view) and farm.is_paused(), "the circus screen opens and pauses time")
	var guard := 0
	while is_instance_valid(view) and not view.is_queued_for_deletion() and guard < 200:
		guard += 1
		match str(view.phase):
			"ring":
				view.pointer = 0.0
				view.press()
			"catch_wait", "flower_show", "flower_swap", "pause":
				view._process(0.6)
			"catch":
				view.press()
			"flower_pick":
				view.press(view.cups.find(view.flower))
			"done":
				view.press()
	check(guard < 200 and s.festival_status().joined and int(s.festival_status().record.get("total", 0)) == 90, "nine perfect rounds hand in 90 points")
	# 其余七场的窗口：照假的节日状态搭菜单，一路点第一个能点的按钮（今天不是那场节日，交成绩会被会话拒绝，界面不能出错）
	fixture_resources(s, int(s.view().money), [{"id": "baked_sweet_potato", "quantity": 1, "quality": 1}])
	farm._sync_view()
	for game in ["stamps", "fireworks", "boat", "fishing", "lanterns", "craft", "prayer"]:
		var fid := ""
		for k in FestivalGames.GAMES:
			if FestivalGames.GAMES[k] == game: fid = k
		farm._new_modal("测试", "", "festival", farm._close_modal)
		farm._festival_game_menu({"festival_id": fid, "record": {}, "restored": true}, game)
		var presses := 0
		while is_instance_valid(farm.modal) and presses < 4:
			var pressed := false
			for child in farm.modal_body.get_children():
				if child is Button and not child.disabled:
					child.pressed.emit()
					pressed = true
					break
			if not pressed: break
			presses += 1
		check(presses >= 1 or game in ["stamps", "lanterns"], game + " menu has something to press")
		farm._close_modal()
	# 丰收祭空手来的提示（2026-11-11 检查）：窗口里已经有主持的话，也要说明要带什么来。
	farm._new_modal("测试", "", "festival", farm._close_modal)
	farm.modal_body.add_child(farm._label("主持的话"))
	var has_crop: bool = farm.state.get("inventory", []).any(func(i): return farm.GameConfig.crops().has(str(i.id)))
	farm._harvest_exhibit_menu()
	var hint: bool = farm.modal_body.get_children().any(func(c): return c is PanelContainer and c.tooltip_text == Loc.t("ui.festival.harvest_empty_hint"))
	check(not has_crop and hint, "空手来丰收祭也说明要带什么（背包里有作物：%s）" % str(has_crop))
	farm._close_modal()
	# 看看展台、看演示（2026-11-11）：没看过是按钮，看过是一句话。
	farm._new_modal("测试", "", "festival", farm._close_modal)
	farm._festival_look_row({"looked": false}, "harvest")
	farm._festival_look_row({"looked": true}, "craft")
	var rows: Array = farm.modal_body.get_children()
	check(rows.size() == 2 and rows[0] is Button and rows[0].icon != null and rows[0].tooltip_text == Loc.t("ui.festival.look_harvest") and rows[1] is PanelContainer and rows[1].tooltip_text == Loc.t("ui.festival.looked_craft"), "丰收祭有“看看展台”按钮，冬展看过显示完成标记")
	farm._close_modal()
	farm._festival_point_action("lanterns", "A")
	check(farm.modal_body.get_child_count() == 3, "three patterns to pick for a lantern")
	farm._close_modal()
	await process_frame  # 等马戏团画面真正释放，花火才能通过正式入口打开。
	var audio = root.get_node("Audio")
	var sound_enabled: bool = audio.enabled
	audio.enabled = true
	audio.last_sfx = ""
	farm._play_festival("fireworks", false)
	var show = farm.festival_view
	check(show.mode == "fireworks" and show.bursts.size() == 1 and audio.last_sfx.begins_with("firework_launch"), "打开花火画面时，第一发花火升空并播放发射音效")
	audio.enabled = sound_enabled
	show._process(2.5)
	show.press()
	check(not is_instance_valid(show) or show.is_queued_for_deletion(), "the fireworks show ends with a click")
	# 展台和图样卡（2026-11-10）：登记了图就在会场画展台、在小节目窗口排图样卡（借一张现成的图当登记，测完还原）。
	var real := "res://assets/minigames/festival/cup.png"
	var kept_art: Dictionary = FestivalYears._art
	var kept_read: bool = FestivalYears._art_read
	FestivalYears._art = {"booths": {"festival.spring_circus": {"B": {"texture": real}}}, "cards": {"festival.spring_circus.annual.B.ring": real}}
	FestivalYears._art_read = true
	var fake := {"festival_id": "festival.spring_circus", "variant": "B", "open": true, "annual": {"title": "纸环与影子", "label": "看看今年的小节目", "intro": "", "steps": ["演出说明不给玩家看"], "prompt": "规则说明不给玩家看",
		"options": ["纸环", "留白／不选了"], "option_ids": ["ring", "leave_blank"], "chosen": "", "open": true, "display": {"area": farm.area, "rect": [41, 20, 2, 1], "name": "展台"}}}
	var marks_before: int = farm.festival_marks.size()
	farm._festival_booth_mark(fake)
	check(farm.festival_marks.size() == marks_before + 1 and farm.festival_marks[-1].position == Vector2(672, 336), "登记了图：展台画在占地下沿中点")
	farm._festival_annual_show(fake)
	var card_rows = farm.modal_body.get_children().filter(func(c): return c is HBoxContainer and c.get_child_count() > 0 and c.get_child(0) is TextureRect)
	check(card_rows.size() == 1 and card_rows[0].get_child_count() == 1, "小节目窗口排出画好的图样卡")
	# 2026-11-11 文本检查：原件的演出说明（steps）、规则说明（choice_prompt）不显示，换成一句提问。
	check(not farm.modal_text.text.contains("不给玩家看") and farm.modal_text.text.contains(Loc.t("ui.festival.annual_prompt")), "小节目窗口不显示演出说明和规则说明，只有一句提问")
	farm._close_modal()
	FestivalYears._art = {}
	farm._festival_booth_mark(fake)
	check(farm.festival_marks.size() == marks_before + 1, "没登记图就不画展台")
	FestivalYears._art = kept_art
	FestivalYears._art_read = kept_read
	# 节日会场布置（2026-11-11）：登记了图就在会场摆出来、挡路，没登记的不画；散场后撤下（先清空登记、再只登记一张，测完还原）。
	var draft_rect: Rect2 = FestivalDecor.pieces("festival.spring_circus", "bus_stop").filter(func(p): return p.kind == "circus_tent")[0].rect
	check(draft_rect == Rect2(45 * 16, 21 * 16, 9 * 16, 7 * 16) and s.festival_status().get("decor", false) and "bus_stop" in s.festival_status().get("decor_areas", []), "马戏团大帐篷照分布草图摆在终点站（底边对齐草图，占地深 7 格、和图一样高）")
	var tent_rect := Rect2()
	for rect in farm.festival_decor_blocks:
		if is_equal_approx(rect.end.y,draft_rect.end.y) and is_equal_approx(rect.get_center().x,draft_rect.get_center().x): tent_rect = rect
	var tex: Texture2D = load(FestivalDecor.texture("circus_tent"))
	var used := Vector2(farm.Ruler.bounds(tex).size)
	var drawn := used * (tent_rect.size.x/used.x)
	check(tent_rect.has_area() and absf(maxf(drawn.x,drawn.y)/48.0-1.0)<=float(farm.Ruler.TABLE.data.tolerance),"大帐篷可见长边三格，脚底与缩放后的画面同宽")
	check(live_decor(farm, "circus_tent").size() == 1 and live_decor(farm, "bench").size() == 14 and not farm._walkable(tent_rect.get_center()), "2026-11-12 正式图接入：进会场就摆着大帐篷和 14 条长凳（11-21 长凳改 3 格宽），帐篷走不进去")
	var kept_decor: Dictionary = FestivalDecor._art
	var kept_decor_read: bool = FestivalDecor._art_read
	FestivalDecor._art = {}
	FestivalDecor._art_read = true
	farm._update_festival_marks()
	var open_ground: bool = live_decor(farm, "").is_empty() and farm._walkable(tent_rect.get_center())
	FestivalDecor._art = {"circus_tent": real}
	farm._update_festival_marks()
	check(open_ground and live_decor(farm, "circus_tent").size() == 1 and not farm._walkable(tent_rect.get_center()), "没登记图不画也不挡；有图的大帐篷摆出来，走不进去")
	check(live_decor(farm, "bench").is_empty(), "没登记图的长凳不画")
	to_minute(s, 1090)
	farm._sync_view()
	check(farm._festival_decor_key() != farm.festival_decor_key, "散场后要重摆")
	farm._update_festival_marks()
	check(live_decor(farm, "").is_empty() and farm._walkable(tent_rect.get_center()), "散场后布置撤下、又能走了")
	FestivalDecor._art = kept_decor
	FestivalDecor._art_read = kept_decor_read
	farm.queue_free()
	await process_frame


func to_day(s, day: int) -> void:
	while int(s.view().day) < day:
		check(s.advance_time(1200.0, false).ok, "advance to day %d" % day)


func to_minute(s, minute: int) -> void:
	while int(s.view().minute) < minute:
		check(s.advance_time(10.0, false).ok, "advance clock")


func at_venue(s) -> void:
	var f = s.festival_status()
	goto(s, str(f.area), Vector2(float(f.center[0]), float(f.center[1])))


func game_now(s) -> String:
	return FestivalGames.game_of(str(s.festival_status().get("festival_id", "")))


func submit(s, result: Dictionary) -> Dictionary:
	return run(s, "festival_game", {"result": result})


func test_festival_games_year() -> void:
	var s = new_session()
	var money := int(s.view().money)
	# 制作来源是成功事务的永久记录；没有记录的旧库存不补造。
	check(s._snapshot().get("festival_crafted",{}).is_empty(), "新局没有伪造的制作来源")
	fixture_resources(s,money,[{"id":"sweet_potato","quantity":2,"quality":0}])
	home(s)
	patch_game(s,func(g): g.first_harvest_day=1)
	run(s,"sleep")
	var cooking_request = identified(s,{"recipe_id":"baked_sweet_potato"},"festival_cook")
	run(s,"cook",cooking_request)
	run(s,"cook",cooking_request)
	check(s._quantity("baked_sweet_potato")==1 and s._snapshot().festival_crafted.get("baked_sweet_potato",{}).get("0",false), "成功制作记录同品质来源，事务重放不重复制品")
	reject(s,"cook",{"recipe_id":"miso_soup"},"缺材料的失败制作")
	check(not s._snapshot().festival_crafted.has("miso_soup"), "失败制作不记录来源")
	# 春巡回马戏团（春 8）
	to_day(s, 8)
	to_minute(s, 600)
	at_venue(s)
	check(game_now(s) == "circus", "spring 8 is the circus")
	reject(s, "festival_game", {"result": {"scores": [10, 10, 10, 10, 10, 10, 10, 10]}}, "eight scores")
	reject(s, "festival_game", {"result": {"scores": [7, 10, 10, 10, 10, 10, 10, 10, 10]}}, "ring toss scores 0, 5 or 10")
	reject(s, "festival_game", {"result": {"scores": [10, 10, 10, 5, 10, 10, 10, 10, 10]}}, "catch scores 0 or 10")
	reject(s, "festival_point", {"point": "s1", "choice": 0}, "no stamp points at the circus")
	money = int(s.view().money)
	var circus = submit(s, {"scores": [10, 5, 0, 10, 10, 0, 10, 0, 10]})
	check(int(circus.result.festival.record.total) == 55 and s.festival_status().joined and int(s.view().money) == money, "circus scored 55, no gold")
	reject(s, "festival_game", {"result": {"scores": [10, 10, 10, 10, 10, 10, 10, 10, 10]}}, "one formal try a year")
	# 春山巡游盖章赛（春 19）
	to_day(s, 19)
	to_minute(s, 540)
	at_venue(s)
	check(game_now(s) == "stamps", "spring 19 is the stamp rally")
	reject(s, "festival_game", {"result": {}}, "no stamps yet")
	# SPR01～SPR15 沿用原编号与时机，文字从配置表取。
	var stamp_host: Dictionary = FestivalYears.data().extra_host_lines["festival.spring_stamp_rally"]
	check(stamp_host.host == "npc.fujino_sohei" and stamp_host.ids.welcome == ["SPR01", "SPR02"] and stamp_host.ids.decline == ["SPR15"] and not FestivalYears.host_line("festival.spring_stamp_rally", "welcome").strip_edges().is_empty() and not FestivalYears.host_line("festival.spring_stamp_rally", "decline").strip_edges().is_empty(), "盖章赛主持与时机编号对应，台词非空")
	reject(s, "festival_point", {"point": "start", "choice": 0}, "未报名不能出发")
	run(s, "festival_point", {"point": "practice", "choice": 0})
	var used := _walk_stamp_route(s)
	print("STAMP_BASELINE_SECONDS=", used)
	check(used>0.0 and is_equal_approx(used,FestivalGames.stamp_baseline()), "公开出口可走完五点并回会场，秒表与 NPC 基准同路")
	if used>0.0:
		var trial: Dictionary = run(s,"festival_game",{"result":{}}).result.festival
		check(trial.practice and is_equal_approx(float(trial.record.elapsed_seconds),used) and not s.festival_status().joined and s.festival_status().album.is_empty(), "练习计真秒并可交卡，不写正式成绩或发奖")
	else:
		at_venue(s)
		run(s,"festival_point",{"point":"abandon","choice":0})
	run(s, "festival_point", {"point": "practice", "choice": 0})
	run(s, "festival_point", {"point": "abandon", "choice": 0})
	run(s, "festival_point", {"point": "register", "choice": 0})
	check(s.festival_status().record.registered and not s.festival_status().record.has("started"), "报名阶段不计时")
	run(s, "festival_point", {"point": "start", "choice": 0})
	check(s._snapshot().festival_games.values().any(func(r): return r is Dictionary and r.has("started") and not r.has("stamps")), "出发就开始计时")
	reject(s, "festival_point", {"point": "start", "choice": 0}, "不能重复出发")
	check(FestivalGames.duration_text(25) == "25 分" and FestivalGames.duration_text(60) == "1 小时" and FestivalGames.duration_text(95) == "1 小时 35 分", "用时不说“0 小时”")
	var stamps := FestivalGames.points("stamps")
	check(stamps.size() == 5, "five stamp points on the maps")
	s.advance_festival_activity(11.25)
	s.advance_festival_activity(30.0,true)
	s.advance_time(100.0)
	check(is_equal_approx(float(s.festival_status().record.elapsed_seconds),11.25) and int(s.clock_day_minute()[1])==540, "暂停不计时，活动期间冻结普通时钟")
	var last := ""
	for id in stamps:
		goto(s, str(stamps[id][0]), stamps[id][1])
		run(s, "festival_point", {"point": id, "choice": 0})
		last = id
	reject(s, "festival_point", {"point": last, "choice": 0}, "the same stamp twice")
	at_venue(s)
	reject(s, "festival_point", {"point": last, "choice": 0}, "a stamp away from its point")
	var handed := str(submit(s, {}).result.festival.text)
	check(handed.contains(FestivalYears.host_line("festival.spring_stamp_rally", "submit")) and handed.contains("11.25"), "交卡停表，主持显示交卡台词与实际用时：" + handed)
	var ranked: Dictionary=s.festival_status().record
	check(int(ranked.place)==1 and ranked.standings.size()==6 and ranked.standings[0].id=="player" and float(ranked.standings[1].centis)>0.0, "正式完赛记六人榜、玩家名次及 NPC 用时")
	check(s.festival_status().album.marks.has_all(["stamp_finish","stamp_gold"]), "冠军授予首次收藏纪念章及金牌印记")
	reject(s,"festival_game",{"result":{}},"正式成绩同年不能重复提交")
	run(s,"festival_point",{"point":"practice","choice":0})
	run(s,"festival_point",{"point":"abandon","choice":0})
	check(s.festival_status().record.standings == ranked.standings, "正式赛后仍能练习，正式榜单照存")
	# 泉水花火祭（夏 16）
	to_day(s, 28 + 16)
	to_minute(s, 1020)
	at_venue(s)
	check(game_now(s) == "fireworks", "summer 16 is the fireworks")
	reject(s, "festival_game", {"result": {"pattern": 5, "wish": 0}}, "unknown card pattern")
	check(int(submit(s, {"pattern": 1, "wish": 2}).result.festival.record.wish) == 2, "the wish is written")
	# 海上舟宴（夏 24）
	to_day(s, 28 + 24)
	to_minute(s, 900)
	at_venue(s)
	check(game_now(s) == "boat", "summer 24 is the boat banquet")
	reject(s, "festival_game", {"result": {"companion": "npc.matsubara_yota", "dish": 0, "talk": 0}}, "children do not come aboard as companions")
	var adult := ""
	for c in s.live_characters():
		if str(c.area) == s.current_area() and c.available and str(c.id) in FestivalGames.adults():
			adult = str(c.id)
			break
	check(adult != "", "an adult is at the banquet")
	var boat = submit(s, {"companion": adult, "dish": 2, "talk": 0})
	check(str(s.Village.name_of(adult)) in str(boat.result.festival.text), "the companion is named")
	# 秋钓鱼大会（秋 16）
	to_day(s, 56 + 16)
	to_minute(s, 540)
	at_venue(s)
	check(game_now(s) == "fishing", "autumn 16 is the fishing contest")
	reject(s, "festival_game", {"result": {}}, "the contest has not started")
	run(s, "festival_point", {"point": "start", "choice": 0})
	reject(s, "festival_point", {"point": "start", "choice": 0}, "started twice")
	var started_minute := int(s.view().minute)
	check(s.advance_time(120.0,false).ok and int(s.view().minute)==started_minute, "比赛中普通世界钟冻结")
	check(s.advance_festival_activity(100.0,true).ok and is_zero_approx(float(s.festival_status().record.elapsed_seconds)), "菜单等暂停不消耗活动秒")
	var before_fraction_id=s.ledger.get_instance_id()
	check(s.advance_festival_activity(0.25,false).ok and s.ledger.get_instance_id()==before_fraction_id and is_equal_approx(float(s.festival_status().record.elapsed_seconds),0.25),"小数活动秒可见且不逐帧替换账本")
	check(s.advance_festival_activity(479.25,false).ok and is_equal_approx(float(s.festival_status().record.elapsed_seconds),479.5), "活动时长独立于世界钟速")
	var contest_path := temp_root+"/festival_active.json"
	check(s.save_game(contest_path).ok,"保存未结束的钓鱼比赛")
	var active_loaded=Session.new()
	active_loaded.configure_map("clear_farm")
	check(active_loaded.load_game(contest_path).ok and is_equal_approx(float(active_loaded.festival_status().record.elapsed_seconds),479.5),"读档保留比赛活动秒")
	check(active_loaded.advance_festival_activity(0.125,false).ok and active_loaded.load_game(contest_path).ok and is_equal_approx(float(active_loaded.festival_status().record.elapsed_seconds),479.5),"重读档清除原会话尚未落账的小数")
	check(active_loaded.advance_festival_activity(0.125,false).ok,"准备命令前的小数活动秒")
	var finished_fraction=active_loaded.command("festival_game",{"result":{}})
	check(finished_fraction.ok and is_equal_approx(float(finished_fraction.result.festival.record.elapsed_seconds),479.625),"提交成绩前刷入全部小数活动秒")
	check(active_loaded.load_game(contest_path).ok and active_loaded.advance_festival_activity(0.125,false).ok and active_loaded.new_game().ok and is_zero_approx(active_loaded._festival_activity_pending),"新局清除旧比赛的小数余量")
	var before_deadline=s._snapshot()
	var contest_clock=s._domains_for_tick().clock
	s._festival_fish(before_deadline,contest_clock,70)
	var active_key := FestivalGames.key("festival.autumn_fishing",int(s.view().day))
	check(before_deadline.festival_games[active_key].fish.size()==1,"到时前的会场渔获计分")
	check(s.advance_festival_activity(0.5,false).ok,"比赛正好到480活动秒")
	var at_deadline=s._snapshot()
	s._festival_fish(at_deadline,contest_clock,70)
	check(at_deadline.festival_games[active_key].fish.is_empty(),"恰好到时的渔获不计分")
	check(s.advance_time(10.0,false).ok and int(s.view().minute)>started_minute,"到时后普通世界钟恢复")
	var key := FestivalGames.key("festival.autumn_fishing", int(s.view().day))
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.festival_games[key].fish = [90, 20, 70, 60]
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "four fish caught in the contest (fixture)")
	s.ledger = patched
	var fishing = submit(s, {})
	check(int(fishing.result.festival.record.score) == 220 and int(fishing.result.festival.record.place) == 1, "the best three size scores count: 220, first place")
	# 百鬼夜行祭（秋 24）
	to_day(s, 56 + 24)
	to_minute(s, 1080)
	check(game_now(s) == "lanterns", "autumn 24 is the night parade")
	var lanterns := FestivalGames.points("lanterns")
	goto(s, str(lanterns.A[0]), lanterns.A[1])
	var wrong: Dictionary = s.command("festival_point", {"point": "A", "choice": 2})
	check(str(wrong.get("error", "")) == "lantern_wrong" and str(wrong.get("hint", "")) != "", "a wrong pattern gives a hint, no penalty")
	run(s, "festival_point", {"point": "A", "choice": 0})
	to_minute(s, 1140)
	for id in ["B", "C"]:
		goto(s, str(lanterns[id][0]), lanterns[id][1])
		run(s, "festival_point", {"point": id, "choice": int(FestivalGames.LANTERNS[id][1])})
	at_venue(s)
	check(s.current_area() == "bamboo_grove", "the parade ends in 月影竹林")
	submit(s, {})
	# 冬物产与工艺展（冬 14）
	to_day(s, 84 + 14)
	to_minute(s, 600)
	at_venue(s)
	check(game_now(s) == "craft", "winter 14 is the craft exhibition")
	fixture_resources(s, int(s.view().money), [{"id": "baked_sweet_potato", "quantity": 1, "quality": 2}, {"id": "pumpkin", "quantity": 1, "quality": 0}])
	reject(s, "festival_game", {"result": {"item_id": "pumpkin", "quality": 0, "material": 0, "purpose": 0}}, "a raw crop is not a craft")
	reject(s, "festival_game", {"result": {"item_id": "baked_sweet_potato", "quality": 3, "material": 0, "purpose": 0}}, "the exhibit must be in the bag at that quality")
	# 看演示（2026-11-11 主管定，照原件冬展第 3 节第 6 条“观看三台任一演示即可纪念”）：记纪念页、算参加过、不评分；看过照样能参展。
	var look = run(s, "festival_point", {"point": "look", "choice": 0})
	check(str(look.result.festival_look.text).begins_with("木片与用途") and s.festival_status().looked and s.festival_status().joined, "第一年看的是木片与用途，算参加过")
	reject(s, "festival_point", {"point": "look", "choice": 0}, "看演示一年一次")
	var craft = submit(s, {"item_id": "baked_sweet_potato", "quality": 2, "material": 0, "purpose": 1})
	check(bool(craft.result.festival.record.get("looked", false)) and s._snapshot().festivals.filter(func(v): return int(v) == 84 + 14).size() == 1, "交了展品还记着看过演示，这天只算一次")
	check(int(craft.result.festival.record.score) == 60 and int(craft.result.festival.record.place) == 2 and s._quantity("baked_sweet_potato") == 1, "品质2无来源不借用品质0的制作记录，60分并列第二，原物返还")
	# 岁末祈福祭（冬 28）
	to_day(s, 84 + 28)
	to_minute(s, 1020)
	at_venue(s)
	check(game_now(s) == "prayer", "winter 28 is the year-end prayer")
	reject(s, "festival_game", {"result": {"shrine": "thunder", "wish": 0}}, "惊蛰宫 is not restored")
	var prayer = submit(s, {"shrine": "spring", "wish": 0})
	check(prayer.result.festival.record.has("fortune") and str(prayer.result.festival.text).contains("年签"), "a fortune for the year")
	reject(s, "festival_game", {"result": {"shrine": "spring", "wish": 1}}, "one prayer per shrine")
	var path: String = temp_root + "/festival_games.json"
	check(s.save_game(path).ok, "save after a year of festivals")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded._snapshot().festival_games.size() == 8, "eight festival records survive a reload")
	check(loaded._snapshot().festival_crafted.get("baked_sweet_potato",{}).get("0",false), "一年后的读档仍保留成功制作记录")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.festival_games["festival.nowhere:1"] = {"done": true}
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad: String = temp_root + "/festival_games_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	check(not loaded.load_game(bad).ok, "an unknown festival record is rejected")


## 会场上还在的节日布置节点（图种以 kind 开头、没在删的；kind 为空是全部）。同名节点引擎会改名，所以认 farm 打的 festival_decor 标记。
func live_decor(farm, kind: String) -> Array:
	var out := []
	for m in farm.festival_marks:
		if is_instance_valid(m) and not m.is_queued_for_deletion() and m.has_meta("festival_decor") and str(m.get_meta("festival_decor")).begins_with(kind): out.append(m)
	return out
