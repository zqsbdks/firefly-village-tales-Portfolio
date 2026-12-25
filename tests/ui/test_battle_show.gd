extends SceneTree
## 斗虫全屏近景（ui/battle/，2026-11-09）：每个特效都配音效且音效文件在清单里；新动作都能摆；镜头慢放会回到正常；
## 回放挑最精彩的一段；解说只在斗虫馆、大会出现；战报按对局记录生成；真实对局从开打走到最后一击、回放、战报。
const Fx = preload("res://ui/battle/battle_fx.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const Camera = preload("res://ui/battle/battle_camera.gd")
const Replay = preload("res://ui/battle/battle_replay.gd")
const Commentary = preload("res://ui/battle/battle_commentary.gd")
const BattleLog = preload("res://ui/battle/battle_log.gd")
const Venue = preload("res://ui/battle/battle_venue.gd")
const Show = preload("res://ui/battle/battle_show.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Arena = preload("res://core/battle_arena.gd")
var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: " + label)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): printerr("斗虫画面测试超时"); quit(1))
	call_deferred("run")


func run() -> void:
	sounds()
	moves()
	camera_and_replay()
	commentary()
	venues()
	alarm_levels()
	await skill_moves()
	unique_skill_fx()
	await real_battle()
	await match_flow()
	await probe_period()
	cutscene_fit()
	await readable()
	print("BATTLE_SHOW ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


## 试探期的周旋（2026-11-16 用户觉得开打后一开始两只虫动得慢）：只改表现。
## 同一个种子，带着画面跑和光跑核心，结果、统计、用时一模一样；试探期里闲着的虫会侧移、虚扑、威吓，过了试探期不再做；
## 核心一出招这点偏移就收回去；贴着的时候不往前扑。
func probe_period() -> void:
	var stats := {"血量": 90, "攻击": 13, "防御": 11, "速度": 18, "敏捷": 22, "耐久": 12}
	var left := {"id": "mine", "element": "甲", "stats": stats, "affection": 300, "passive": "none", "skills": []}
	var right := {"id": "theirs", "element": "刃", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}
	var opts: Dictionary = preload("res://runtime/game_config.gd").battle_options(true)
	var bare = Arena.new()
	check(bare.configure(left.duplicate(true), right.duplicate(true), opts, 23).ok, "光跑核心的对局配置成功")
	for k in 40000:
		bare.advance(0.05)
		if not bare.snapshot().result.is_empty(): break
	var arena = Arena.new()
	arena.configure(left.duplicate(true), right.duplicate(true), opts, 23)
	var show = Show.new(); show.size = Vector2(1280, 720); show.sound_enabled = false
	root.add_child(show)
	show.set_venue("hall")
	show.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "螳螂"}, "rigs": {}})
	show.probe_seconds = 8.0 # 试探期设短一点，后半场好核对“过了就不做”
	show.present("battle", arena.snapshot(), false, [])
	show.skip_intro()
	var kinds := {}
	var late := 0
	var shifted := 0.0
	for k in 40000:
		var res: Dictionary = arena.advance(0.05)
		show.present("battle", arena.snapshot(), false, res.events)
		show._process(0.05)
		for i in 2:
			var f: Dictionary = show._feints.get(i, {})
			if str(f.get("kind", "")) == "": continue
			if show._clock < show.probe_seconds: kinds[str(f.kind)] = true
			elif show.phase == "fight": late += 1
		if show._clock < show.probe_seconds and show.rigs.has(0): shifted = maxf(shifted, show.rigs[0].position.distance_to(show._pos(0)))
		if not arena.snapshot().result.is_empty(): break
	var a: Dictionary = bare.snapshot()
	var b: Dictionary = arena.snapshot()
	check(not a.result.is_empty() and a.result == b.result and int(a.ticks) == int(b.ticks) and a.tally == b.tally, "带着画面跑和光跑核心，胜负、用时、统计一模一样 " + str(b.result))
	check(float(b.ticks) * 0.01 > show.probe_seconds + 2.0, "这一场打过了试探期 %.1f 秒" % (float(b.ticks) * 0.01))
	check(kinds.has("side") and kinds.has("lunge") and kinds.has("threat"), "试探期里闲着的虫有侧移、虚扑、威吓 " + str(kinds.keys()))
	check(shifted > 4.0, "画面上的位置在核心位置上挪开过 %.1f 像素" % shifted)
	check(late == 0, "过了试探期不再做这些")
	# 花样本身：闲着时一个接一个做；不闲了马上作罢、偏移收回；贴着时不往前扑。
	var solo = Show.new(); solo.size = Vector2(1280, 720); solo.sound_enabled = false
	root.add_child(solo)
	var seen := {}
	var far := 0.0
	for k in 160:
		var f2: Dictionary = solo._feint_step(0, true, 3.0, 0.05)
		if str(f2.kind) != "": seen[str(f2.kind)] = true
		far = maxf(far, maxf(absf(float(f2.fwd)), absf(float(f2.side))))
	check(seen.size() == 3 and far > 0.3 and far <= Show.PROBE_LUNGE + 0.001, "八秒里三种花样都做到，最多挪开不到半个身长 %.2f" % far)
	var cut: Dictionary = {}
	for k in 6: cut = solo._feint_step(0, false, 3.0, 0.05)
	check(str(cut.kind) == "" and is_zero_approx(float(cut.fwd)) and is_zero_approx(float(cut.side)), "核心一出招，花样作罢、偏移收回")
	var close := {}
	for k in 300:
		var f3: Dictionary = solo._feint_step(1, true, 1.0, 0.05)
		if str(f3.kind) != "": close[str(f3.kind)] = true
	check(not close.has("lunge") and close.has("side"), "已经贴着时不往前扑，改成绕 " + str(close.keys()))
	show.queue_free(); solo.queue_free()
	await process_frame


## 虫身上的状态效果（中毒、减速、减益、定身、强化、护壳、闪躲、累了）单独在 tests/ui/test_battle_status_fx.gd 里查。


## 2026-11-11：开场、胜利画面按整只外框（含腿）限制大小——盲蛛的长腿原来伸过中线压到对手身上、胜利画面出画；
## 蜘蛛威吓（胜利动作也用它）只举第一对足、往两侧撇，第二对不动——原来前两对一起往前转 38°，放大后像头上长角。
func cutscene_fit() -> void:
	var cut = preload("res://ui/battle/battle_cutscene.gd").new()
	cut.sound_enabled = false
	root.add_child(cut)
	# 第三版名单（2026-11-11）：骨架路径登记在物品表的 rig 字段（和 farm.gd 的 _own_rig 一样找）。
	var rid := str(preload("res://runtime/insect_ecology_catalog.gd").species_id("盲蛛"))
	var rel := str(preload("res://runtime/game_config.gd").Catalog.doc().get("items", {}).get(rid, {}).get("rig", ""))
	var spider_rig := "res://" + rel
	check(rel != "" and FileAccess.file_exists(spider_rig), "盲蛛有第三版骨架 " + spider_rig)
	if not FileAccess.file_exists(spider_rig): spider_rig = "res://assets/minigames/battle/rigs/jumping_spider_rig.json"
	cut.start_duel([{"name": "盲蛛", "element": "毒", "level": 5, "rig": spider_rig}, {"name": "独角仙", "element": "甲", "level": 5, "rig": Show.DEFAULT_RIG}], Vector2(1280, 720))
	for f in 48: cut.advance(1.0 / 30.0)
	var spider = cut._rigs[0]
	var reach: float = cut._measure(spider) * spider.scale.x
	check(spider.position.x + reach <= cut._split_x(spider.position.y) + 1.0, "开场画面盲蛛整只（含腿）不越过中线 %.0f+%.0f / %.0f" % [spider.position.x, reach, cut._split_x(spider.position.y)])
	for leg in spider.legs.values():
		var swing: float = rad_to_deg(leg.rotation) * float(leg.get_meta("s")) - spider._base(leg)
		if int(leg.get_meta("i")) == 0: check(swing > 0.0, "蜘蛛威吓第一对足往两侧撇，不往前伸 %.1f" % swing)
		elif int(leg.get_meta("i")) == 1: check(absf(swing) < 1.0, "蜘蛛威吓第二对足不动 %.1f" % swing)
	cut.skip_silent()
	cut.start_victory({"name": "盲蛛", "element": "毒", "level": 5, "rig": spider_rig}, Vector2(1280, 720))
	for f in 60: cut.advance(1.0 / 30.0)
	spider = cut._rigs[0]
	check(cut._measure(spider) * spider.scale.x <= 360.0, "胜利画面盲蛛整只（含腿）不出画")
	cut.skip_silent()
	cut.queue_free()


## 2026-11-11 用户看第三版录像后提的几条（主管定改法）：
## 大小按整只外框对齐体型档；镜头跟着两只虫拉近拉远；飘字最多两个、不互相压住、“开打”章在时不飘；
## 名牌写等级、体型、标记，本性和打法挪到对决画面；同一种提示一对里只出一次。
func readable() -> void:
	var Fit = preload("res://ui/components/insect_fit.gd")
	var Badges = preload("res://ui/components/insect_badges.gd")
	# 出好的图标（2026-11-12）：37 件都在；贴图要一直被图标脚本拿着（画完就放掉的话渲染时已被回收，画出来是白块）。
	var Icons = preload("res://ui/battle/battle_icons.gd")
	var icon_names := ["heart", "bolt", "level", "crown", "el_shell", "el_blade", "el_wing", "el_venom", "el_none", "btn_speed", "btn_skip", "btn_grass", "btn_switch", "btn_recall", "btn_concede", "btn_fight", "btn_next",
		"emblem_duel", "emblem_start", "emblem_win", "sign_crit", "sign_edge", "sign_dodge", "sign_counter", "sign_recall", "sign_replay"]
	var missing := []
	for icon_name in icon_names:
		if Icons.texture(icon_name) == null or Icons._textures.get(icon_name) == null: missing.append(icon_name)
	for badge_name in ["legendary", "ancient", "fused", "shiny", "gu_king", "well_fed", "size_1", "size_2", "size_3", "size_4", "size_5"]:
		if Badges._icon(badge_name) == null or Badges._textures.get(badge_name) == null: missing.append(badge_name)
	check(missing.is_empty(), "battle icons are present and kept alive by their cache: %s" % str(missing))
	# 16 类招牌招的出图特效（2026-11-12 接入）：每条都有图、帧数据和登记，每个招牌招都对得上一条；招牌招有镜头特写。
	var BSk = preload("res://runtime/battle_skills.gd")
	var no_fx := []
	for sign in BSk.SIGNATURE.values():
		var fx_name := str(BSk.CLASS_FX.get(sign, ""))
		if fx_name == "" or not Fx.DUR.has(fx_name) or not Fx.SPRITES.has(fx_name) or Fx.sprite_tex(fx_name) == null or Fx.sprite_meta(fx_name).is_empty(): no_fx.append(sign)
	check(no_fx.is_empty() and BSk.CLASS_FX.size() == 18, "every signature move has its class effect art: %s" % str(no_fx))
	check(Camera.MOMENTS.has("signature") and float(Camera.MOMENTS.signature.hold) > float(Camera.MOMENTS.crit.hold), "signature moves get a close-up a little longer than a crit")
	var Catalog = preload("res://runtime/insect_ecology_catalog.gd")
	var items: Dictionary = preload("res://runtime/game_config.gd").Catalog.doc().get("items", {})
	# 一、整只外框：同一个体长像素下，各种虫整只外框都在普通虫的 0.98～1.8 倍之间（盲蛛原来是 6 倍）；身体不小于六成，除非外框已经到 1.8 倍。
	var standard: float = 100.0 * Fit.OUTLINE_REF
	for name in ["盲蛛", "蚰蜒", "鞭蛛", "骆驼蜘蛛", "大蚊", "长臂天牛", "竹节虫", "独角仙", "瓢虫", "凤蝶"]:
		var rel := str(items.get(str(Catalog.species_id(name)), {}).get("rig", ""))
		if rel == "" or not FileAccess.file_exists("res://" + rel):
			check(false, "有第三版骨架：" + name); continue
		var rig = InsectRig.new(); root.add_child(rig)
		rig.setup({"rig": "res://" + rel})
		var outline: float = Fit.outline_px(rig, 100.0)
		var body: float = rig.body_length() * Fit.scale_for(rig, 100.0)
		check(outline <= standard * Fit.OUTLINE_CAP * 1.01, "%s 整只外框不超过普通虫的 1.8 倍（%.0f / %.0f）" % [name, outline, standard])
		check(body >= 100.0 * Fit.BODY_FLOOR * 0.99 or outline >= standard * Fit.OUTLINE_CAP * 0.99, "%s 身体不小于六成，除非整只已经到上限（身体 %.0f）" % [name, body])
		check(body <= 100.0 * Fit.BODY_CEIL * 1.01, "%s 身体不超过 1.3 倍（%.0f）" % [name, body])
		rig.queue_free()
	# 二、标记和体型字样。
	check(Badges.of({"ancient": true, "shiny": true, "marks": ["gu_king", "well_fed"], "parts": ["a", "b"], "legendary": true}) == ["legendary", "ancient", "fused", "shiny", "gu_king", "well_fed"], "六种标记按固定顺序")
	check(Badges.of({}) == [] and Badges.size_level(0.55) == 1 and Badges.size_level(1.0) == 3 and Badges.size_level(1.5) == 5 and Badges.size_name(1.25) == "大", "没有标记是空的；体型分五档，叫法走文本表")
	var chip_row = Badges.chips(["ancient", "shiny"])
	check(chip_row.get_child_count() == 2 and str(chip_row.get_child(0).tooltip_text).begins_with("远古虫"), "控件版一排两个图标，鼠标提示走文本表")
	chip_row.free()
	# 三、飘字：同一处连着两个，后来的排在上面不压住；第三个来了撤掉最早的；“开打”章在时飘字不计时。
	var fx = Fx.new(); fx.sound_enabled = false; root.add_child(fx); fx.unit = 100.0
	fx.say("挑角", Vector2(600, 300)); fx.say("翅击", Vector2(604, 302))
	var labels: Array = fx.effects.filter(func(e): return e.name == "label")
	check(labels.size() == 2 and labels[1].get("still", false) and labels[1].at.y < labels[0].at.y - fx._label_rise(labels[0]), "第二个飘字排到第一个飘完以后的上面")
	check(not fx._label_box(labels[1]).intersects(fx._label_box(labels[0])), "两个飘字不互相压住")
	fx.say("硬化", Vector2(900, 300))
	check(fx.effects.filter(func(e): return e.name == "label").size() == Fx.LABEL_MAX, "同一时间最多两个飘字")
	fx.play("gong", Vector2(640, 200))
	var age0: float = fx.effects.filter(func(e): return e.name == "label")[0].age
	fx.advance(0.3)
	# 2026-11-16 用户：开打时的“开打”字样不要了。锣照响，但不再盖字牌，飘字也不用等它。
	check(not fx.sealing() and not Fx.SPRITES.has("gong") and fx.counts.has("gong") and fx.effects.filter(func(e): return e.name == "label")[0].age > age0, "开打只响锣、不盖字牌，飘字照常飘")
	fx.advance(2.0); fx.advance(0.1)
	fx.view_zoom = 2.0
	check(is_equal_approx(fx._label_px({"k": 1.0}), 100.0 * 0.42 / 2.0), "镜头拉近两倍时飘字在屏幕上一样大")
	fx.queue_free()
	# 四、镜头跟拍：给目标后平滑拉到那个倍数、把看的点放到指定位置；不跟了回到 1 倍（整个场地）。
	var cam = Camera.new()
	cam.follow(2.0, Vector2(400, 300), Vector2(640, 400))
	for k in 200: cam.step(0.05)
	var tf: Transform2D = cam.transform(Vector2(640, 360))
	check(absf(cam.total_zoom() - 2.0) < 0.01 and (tf * Vector2(400, 300)).distance_to(Vector2(640, 400)) < 2.0, "跟拍：拉到两倍，看的点落在指定位置")
	cam.unfollow()
	for k in 200: cam.step(0.05)
	check(absf(cam.total_zoom() - 1.0) < 0.01 and cam.transform(Vector2(640, 360)).origin.length() < 1.0, "不跟了回到全景")
	# 五、真实对局：名牌的等级、体型、标记从接入方来；对决画面带本性和打法（对方打法写“？”）；两只贴近时镜头拉近、小的那只有描边副本；
	# 同一种提示只出一次。
	var stats := {"血量": 400, "攻击": 10, "防御": 14, "速度": 20, "敏捷": 30, "耐久": 30}
	var left := {"id": "mine", "element": "甲", "stats": stats, "affection": 0, "passive": "none", "skills": [], "size": 1.5, "style": "brawler"}
	var right := {"id": "theirs", "element": "刃", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": [], "size": 0.55, "style": "scrapper"}
	var arena = Arena.new()
	check(arena.configure(left, right, preload("res://runtime/game_config.gd").arena(), 5).ok, "一大一小的对局配置成功")
	var show = Show.new(); show.size = Vector2(1280, 720); show.sound_enabled = false
	root.add_child(show)
	show.set_venue("hall")
	show.set_content_visuals({"names": {"mine": "长戟大兜虫", "theirs": "蚂蚁"}, "rigs": {}, "levels": {"mine": 7, "theirs": 5},
		"sizes": {"mine": 1.5, "theirs": 0.55}, "badges": {"mine": ["ancient", "shiny"], "theirs": []}})
	var res: Dictionary = arena.advance(0.0)
	show.present("battle", arena.snapshot(), false, res.events)
	var tag: Dictionary = show._tag_of("mine")
	check(int(tag.level) == 7 and int(tag.size) == 5 and tag.badges == ["ancient", "shiny"], "名牌拿到等级、体型（第 5 档特大）、标记 " + str(tag))
	check(show.cutscene.kind == "duel" and str(show.cutscene._info[0].get("style", "")) != "" and str(show.cutscene._info[1].get("tactic", "")) == "？" and int(show.cutscene._info[0].get("size", 0)) == 5, "对决画面带本性、打法（对方写问号）和体型 " + str(show.cutscene._info))
	show.skip_intro()
	var zoomed := 1.0; var haloed := false
	for k in 400:
		res = arena.advance(0.1 * show.sim_scale())
		show.present("battle", arena.snapshot(), false, res.events)
		show._process(0.1)
		zoomed = maxf(zoomed, show.camera.total_zoom())
		if show._halo.has(1) and show._halo[1].any(func(h): return h.visible): haloed = true
		if show.phase != "fight": break
	check(zoomed > 1.3, "两只虫贴近时镜头拉近（最大 %.2f 倍）" % zoomed)
	check(haloed, "屏幕上体长不到画面高度十二分之一的小虫有白描边")
	var seen: int = show._callout_seen.size()
	show._callouts.clear(); show._callout_seen.clear()
	show._callout({"attacker": 0, "target": 1, "critical": true, "damage": 5.0})
	check(show._callouts.size() == 1, "提示条出一次")
	show._callouts.clear()
	show._callout({"attacker": 0, "target": 1, "critical": true, "damage": 5.0})
	check(show._callouts.is_empty(), "同一对里同一种提示不再出第二次（之前这一对出过 %d 种）" % seen)
	# 六、画面里不写字（用户 2026-11-11：以后出多语言版）：倍速、跳过是图标按钮；招名飘字带系别图标、字走文本表；
	# 提示条的句子走文本表（切到英文时不再是写死的中文键名）；三个印章图形能画。
	check(str(show._buttons.speed.text).strip_edges().begins_with("×") and str(show._buttons.skip.text).strip_edges() == "" and str(show._buttons.skip.tooltip_text) != "", "倍速、跳过按钮上没有字，只有图形和数字")
	var BattleText = preload("res://ui/battle/battle_text.gd")
	var Loc = preload("res://runtime/localization.gd")
	check(BattleText.skill("挑角") == "挑角" and BattleText.skill("basic") == "" and BattleText.insect("独角仙") == "独角仙", "招名、虫名简中用原名")
	check(Loc.has("battle.skill.u" + "挑角".to_utf8_buffer().hex_encode()) and Loc.has("battle.insect.u" + "独角仙".to_utf8_buffer().hex_encode()), "招名、虫名在文本表里有键")
	var langs: Array = Loc.language_ids()
	var Life = preload("res://runtime/game_insect_life.gd")
	var missing_skill_trans := []
	var all_skills := {}
	for sk in BSk.SKILLS.keys() + Life.SKILLS.keys() + ["长腿断足"]: all_skills[str(sk)] = true
	for sk in all_skills:
		var k := "battle.skill.u" + str(sk).to_utf8_buffer().hex_encode()
		for lang in langs:
			if not Loc.translated(k, str(lang)): missing_skill_trans.append("%s(%s:%s)" % [sk, k, lang])
	for body_or_sp in BattleText.BODY_NAMES:
		var own: Dictionary = BattleText.BODY_NAMES[body_or_sp]
		for sk in own:
			var k: String = BattleText.skill_body_key(str(body_or_sp), str(sk))
			if str(Loc._entries.get(k, {}).get("zh", "")) != str(own[sk]): missing_skill_trans.append("%s.%s(zh)" % [body_or_sp, sk])
			for lang in langs:
				if not Loc.translated(k, str(lang)): missing_skill_trans.append("%s.%s(%s:%s)" % [body_or_sp, sk, k, lang])
	check(missing_skill_trans.is_empty(), "每个招名（含按体形、按虫名的招名）在每种语言都有译文：" + str(missing_skill_trans))
	check(BattleText.skill_as("啃咬", "锹形虫") == "颚咬" and BattleText.skill_as("剧毒针", "晶石蝎") == "弓尾蛰" and BattleText.skill_as("挑角", "独角仙") == "挑角", "按体形和虫名的招名：简中显示改名表里的中文")
	Loc.set_language("en")
	check(BattleText.skill_as("啃咬", "锹形虫") == "Jaw Bite" and BattleText.skill_as("剧毒针", "晶石蝎") == "Arched-Tail Sting" and BattleText.skill_as("挑角", "独角仙") == "Horn Flick", "按体形和虫名的招名：英文走文本表")
	Loc.set_language("ja")
	check(BattleText.skill_as("啃咬", "锹形虫") == "あご噛み" and BattleText.skill_as("剧毒针", "晶石蝎") == "反り尾刺し" and BattleText.skill_as("挑角", "独角仙") == "角すくい", "按体形和虫名的招名：日文走文本表")
	Loc.set_language("zh")
	var tip: Dictionary = BattleText.callout({"attacker": 0, "target": 1, "flip": true, "overpower": true})
	check(str(tip.get("text", "")) == "块头压着打！对手被一把掀翻，受击加三成伤" and tip.good, "提示条的句子从文本表来 " + str(tip))
	for event in [{"passive_trigger": "song", "owner": 1}, {"fatigue": true, "target": 0}, {"attacker": 1, "sever": {"part": "legs"}}, {"attacker": 0, "evade": "scales"}, {"attacker": 0, "critical": true}]:
		check(not str(BattleText.callout(event).get("text", "")).contains("【"), "提示条没有查不到的键 " + str(event))
	check(Loc.missing.keys().filter(func(k): return str(k).begins_with("battle.")).is_empty(), "斗虫的文本键都在表里 " + str(Loc.missing.keys()))
	show.fx.say(BattleText.skill("挑角"), Vector2(600, 300), Color.WHITE, 1.0, "甲")
	check(str(show.fx.effects[-1].get("el", "")) == "甲", "招名飘字带系别图标")
	show.queue_free()
	await process_frame


## 用户要求每个特效都配音效：特效表里每一项都有音效编号，编号都在音效清单里、文件在。
func sounds() -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json"))
	var sfx: Dictionary = manifest.get("sfx", {})
	for name in Fx.DUR:
		var id: String = Fx.sound_id(name)
		check(not id.is_empty(), "特效 %s 配了音效" % name)
		# 换成真实录音的音效没有原编号，只有 id_0、id_1…（audio_manager 的 _variant 轮着挑），有哪个都算在
		var found := ""
		for cand in [id] + range(6).map(func(k): return "%s_%d" % [id, k]):
			if sfx.has(cand): found = cand; break
		check(found != "" and ResourceLoader.exists(str(sfx.get(found, {}).get("path", ""))), "音效 %s 在清单里、文件在" % id)
	for move in Fx.MOVE_FX: check(Fx.DUR.has(Fx.MOVE_FX[move]), "手法 %s 有招式特效" % move)
	# 声音会话的专门音效（2026-11-12）：18 个类特效都有新编号；清单里有就用新的，没有就用借的。
	# 专属招特效（cls_u_*，2026-11-19）借现成音效，不算在 18 个类特效里；只查都有图。
	var cls_names: Array = Fx.DUR.keys().filter(func(k): return str(k).begins_with("cls_") and not str(k).begins_with("cls_u_"))
	check(preload("res://runtime/battle_skills.gd").UNIQUE_FX.values().all(func(k): return Fx.DUR.has(k) and Fx.has_sprite(str(k)) and not Fx.sound_id(str(k)).is_empty()), "every unique-move effect has art and a sound")
	check(cls_names.size() == 18 and cls_names.all(func(k): return Fx.NEW_SOUNDS.has(k)), "all 18 class effects have their own sound id")
	check(cls_names.all(func(k): return Fx.sound_id(k) == (str(Fx.NEW_SOUNDS[k]) if sfx.has(str(Fx.NEW_SOUNDS[k])) else str(Fx.SOUNDS[k]))), "class effects use the new sound when it is in the manifest, the borrowed one otherwise")
	var fx = Fx.new(); fx.sound_enabled = false
	root.add_child(fx)
	for name in Fx.DUR:
		fx.played.clear()
		fx.play(name, Vector2(100, 100), {"to": Vector2(200, 100)})
		check(fx.played.size() == 1 and fx.played[0] == Fx.sound_id(name), "特效 %s 放出来的同一刻放音效" % name)
	fx.played.clear()
	fx.play("spray", Vector2.ZERO, {"to": Vector2(100, 0)})
	for k in 10: fx.advance(0.05)
	check(fx.played.has("battle_splash"), "喷液飞到目标溅开时再响一声")
	fx.played.clear(); fx.gore = false
	fx.play("gore", Vector2.ZERO)
	check(fx.played.is_empty(), "设置里关掉体液后体液飞溅不放、不响")
	fx.played.clear()
	fx.play("hit", Vector2.ZERO, {"delay": 0.2})
	check(fx.played.is_empty(), "延后的命中还没响")
	for k in 5: fx.advance(0.05)
	check(fx.played.size() == 1 and fx.played[0] == "battle_hit", "延后的命中到时候和特效一起响")
	fx.play("crit", Vector2.ZERO)
	check(fx.freeze > 0.0 and fx.shake > 0.0, "暴击定格、震屏")
	fx.queue_free()


func moves() -> void:
	var rig = InsectRig.new(); root.add_child(rig)
	rig.setup({"rig": "res://assets/minigames/battle/rigs/stag_beetle_rig.json"})
	for action in RigMoves.LENGTHS.keys() + ["dash", "tired", "pose"]:
		rig.pose("idle", 0.0)
		var before := _signature(rig)
		var changed := false
		for k in 6:
			rig.pose(action, RigMoves.length(action) * k / 5.0)
			if _signature(rig) != before: changed = true
		check(changed, "动作 %s 会动" % action)
	for move in RigMoves.MOVE_ACTIONS:
		var action: String = RigMoves.MOVE_ACTIONS[move]
		check(RigMoves.handles(action) or action in ["harden", "power", "rest"], "手法 %s 有动作" % move)
	rig.queue_free()


func _signature(rig) -> String:
	var parts := [rig.body.position, rig.body.rotation, rig.body.scale, rig.head.position, rig.abdomen.scale]
	for s in rig.horns: parts.append(rig.horns[s].rotation)
	for k in rig.legs: parts.append(rig.legs[k].rotation)
	for s in rig.wings: parts.append(rig.wings[s].rotation); parts.append(rig.wings[s].scale)
	return str(parts)


func camera_and_replay() -> void:
	var cam = Camera.new()
	check(cam.trigger("crit", Vector2(300, 200)), "暴击开始慢放")
	for k in 10: cam.step(0.03)
	check(cam.speed < 0.6 and cam.zoom > 1.1, "慢放并推近")
	for k in 60: cam.step(0.03)
	check(is_equal_approx(cam.speed, 1.0) and cam.zoom < 1.02, "慢放结束回到正常速度和全景")
	var xf: Transform2D = cam.transform(Vector2(640, 360))
	check(xf.origin.x <= 0.01 and xf.origin.y <= 0.01, "推近时舞台盖满画面")
	var replay = Replay.new()
	for k in 200:
		var t := k * 0.05
		if k == 40: replay.mark(t, "crit", 3.0)
		if k == 120: replay.mark(t, "final", 5.0)
		replay.record(t, {"ticks": k}, [])
	replay.finish()
	var best: Dictionary = replay.best()
	check(best.get("kind", "") == "final" and not best.frames.is_empty(), "回放挑分最高的最后一击")
	check(float(best.frames[0].t) >= 6.0 - Replay.BEFORE - 0.06 and float(best.frames[-1].t) <= 6.0 + Replay.AFTER + 0.06, "回放片段是关键时刻前后")


func commentary() -> void:
	var hall = Commentary.new("hall", 3)
	check(not hall.shout("crit", 10.0).is_empty(), "斗虫馆有片山文的解说")
	check(hall.shout("crit", 10.5).is_empty(), "解说不刷屏")
	var spar = Commentary.new("spar", 3)
	check(spar.shout("crit", 10.0, {}, true).is_empty(), "村民切磋没有片山文")
	check(not spar.rival_line("before").is_empty(), "村民切磋由对手村民说话")
	var record = BattleLog.new()
	var state := {"actors": [{"id": "a", "element": "甲", "hp": 30.0, "energy": 30.0, "stats": {"血量": 100.0}, "skills": [{"id": "挑角", "element": "甲"}]},
		{"id": "b", "element": "刃", "hp": 0.0, "energy": 10.0, "stats": {"血量": 100.0}, "skills": []}], "result": {}}
	record.consume([{"attacker": 0, "target": 1, "skill": "挑角", "kind": "physical", "damage": 40.0, "critical": true, "flip": true, "sever": {"part": "legs", "key": "L0"}},
		{"attacker": 1, "target": 0, "skill": "basic", "kind": "physical", "miss": true}], state, 1.0)
	check(record.winner == 0 and record.sides[0].crits == 1 and record.sides[0].adv_hits == 1 and record.sides[0].dodges == 1, "对局记录记下会心、克制、闪躲、胜负")
	check(record.sides[1].severed == ["左前腿"], "断肢读成中文部位")
	var lines: Array[String] = hall.report(record, ["锹形虫", "螳螂"])
	var text := "\n".join(lines)
	check(lines.size() >= 6 and text.contains("40") and text.contains("左前腿") and text.contains("甲克刃"), "榊怜司的战报按对局记录写")


func alarm_levels() -> void:
	var show := Show.new()
	root.add_child(show)
	show.sound_enabled = false
	show.set_venue("practice")
	check(show.alarm_id() == "al_prac", "练习场用 al_prac")
	var shot := {"ticks": 0, "actors": [{"id": "a", "hp": 100, "stats": {"血量": 100}},
		{"id": "b", "hp": 100, "stats": {"血量": 100}}], "result": {}}
	# 黄血不响；0.3 以下响；回到 0.34 以上才停；大口回血直接停。
	for row in [[50,100,false],[49,90,false],[100,30,false],[100,29,true],[100,31,true],[100,34,true],[100,35,false],[19,49,true],[85,80,false]]:
		shot.actors[0].hp = row[0]
		shot.actors[1].hp = row[1]
		show.present("battle", shot.duplicate(true), false)
		check(show.alarm_on() == row[2] and show.music_track() == "battle_prac", "血量 %s/%s 警报 %s" % row)
	shot.actors[0].hp = 10
	show.present("battle", shot.duplicate(true), false)
	show.begin_pair({}, false)
	shot.actors[0].hp = 52
	show.present("battle", shot.duplicate(true), false)
	check(not show.alarm_on(), "换虫后重新判定，旧迟滞不带入下一对")
	shot.actors[0].hp = 20
	show.present("battle", shot.duplicate(true), false)
	check(show.alarm_on(), "红血又响")
	shot.result = {"reason": "withdrawn", "winner": "b"}
	show.present("battle", shot.duplicate(true), false)
	check(not show.alarm_on(), "收虫或结果出现就撤掉警报")
	for row in [["hall", "al_hall"], ["festival", "al_fest"], ["trial", "al_cave"], ["tower_lacquer", "al_lacquer"], ["tower_stone", "al_stone"], ["tower_master", "al_master"]]:
		show.set_venue(row[0])
		check(show.alarm_id() == row[1], "%s 用 %s" % row)
	show.music_tier = "boss"
	check(show.alarm_id() == "al_boss", "强敌用 al_boss")
	show.queue_free()


func venues() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json"))
	var tunes := {}
	for kind in Venue.KINDS:
		var tune := str(Venue.MUSIC.get(kind, ""))
		if not str(kind).begins_with("tower_"): tunes[tune] = true # 斗虫塔的几层（2026-11-13）沿用斗虫馆的曲子、名人战用决赛曲
		check(manifest.get("music", {}).has(tune) and ResourceLoader.exists(str(manifest.music[tune].path)), "场地 %s 的曲子 %s 在清单里、文件在" % [kind, tune])
	check(tunes.size() == Venue.KINDS.filter(func(k): return not str(k).begins_with("tower_")).size(), "五种场地各有一首曲子")
	# 斗虫曲按场合分（2026-11-11）：切磋按地面分田园、水边、林地；大会决赛、远古虫和强敌有自己的；每首都有危急版。
	var all_tunes := {}
	for g in Venue.SPAR_MUSIC: all_tunes[str(Venue.SPAR_MUSIC[g])] = true
	for t in ["bt_hall", "bt_fest", "bt_final", "bt_cave", "bt_boss"]: all_tunes[t] = true
	check(all_tunes.size() == 8, "斗虫曲 8 首（田园、水边、林地、洞窟、斗虫馆、大会、决赛、强敌）")
	for t in all_tunes:
		check(manifest.get("music", {}).has(t) and manifest.get("music", {}).has(t + "_hot"), "斗虫曲 %s 和它的危急版都在清单里" % t)
	for j in ["bt_finish", "bt_win", "bt_lose"]:
		check(manifest.get("jingle", {}).has(j), "斗虫短乐句 %s 在清单里" % j)
	var fv = Venue.new(); root.add_child(fv)
	fv.setup("festival", "", Vector2(1280, 720), Vector2(640, 380), 260)
	check(fv.music() == "bt_fest" and fv.music("final") == "bt_final" and fv.music("boss") == "bt_boss", "大会、决赛、强敌各放各的曲子")
	fv.setup("spar", "river", Vector2(1280, 720), Vector2(640, 380), 260)
	check(fv.music() == "bt_water", "河边切磋放水边的曲子")
	fv.queue_free()
	for kind in Venue.KINDS:
		var v = Venue.new(); root.add_child(v)
		v.setup(kind, "river", Vector2(1280, 720), Vector2(640, 380), 260)
		check(v.kind == kind and not v.music().is_empty(), "场地 %s 能摆、有曲子" % kind)
		check(not v.has_crowd(), "场地 %s 不要观众（用户 2026-11-11）" % kind)
		v.queue_free()


## 真实对局：用核心的战术 AI 打一场，画面每帧收快照和事件，走到最后一击、回放、战报。
## 招表（2026-11-10）：核心的每种手法、每种特殊招在画面上都有对应的特效和动作；带着新招真打几场，
## 新特效（甩、缩壳、吸取、结网、暴风、后腿蹬等）确实放出来了。
func skill_moves() -> void:
	var Tactics = preload("res://core/battle_tactics.gd")
	var Skills = preload("res://runtime/battle_skills.gd")
	for move in Tactics.MOVES:
		check(Fx.MOVE_FX.has(move) and Fx.DUR.has(Fx.MOVE_FX.get(move, "")), "手法 %s 有特效" % move)
		check(RigMoves.MOVE_ACTIONS.has(move), "手法 %s 有动作" % move)
	for special in Arena.SPECIALS:
		if special in Tactics.REACTIVE: continue # 回马枪、借力不用出手，反击时放“反击”特效
		check(Fx.DUR.has(Fx.SPECIAL_FX.get(special, "")), "特殊招 %s 有特效" % special)
		var action: String = RigMoves.SPECIAL_ACTIONS.get(special, "")
		check(RigMoves.handles(action) or action in ["dead"], "特殊招 %s 有动作" % special)
	check(Fx.DUR.has("counter") and Fx.DUR.has("drain"), "反击、吸取有特效")
	var stats := {"血量": 90, "攻击": 14, "防御": 12, "速度": 20, "敏捷": 24, "耐久": 18}
	var seen := {}
	var sets := [[["夹摔", "缩壳", "刺吸"], ["织网", "暴风翼", "后腿蹬"]], [["挑角", "角推", "假眼纹"], ["空中扑击", "闪光", "刨土扬沙"]],
		[["疾驰咬", "双镰锁", "静伏"], ["拍翅", "卷球", "毒螫"]]]
	for i in sets.size():
		var left := {"id": "mine", "element": "甲", "stats": stats, "affection": 300, "passive": "none", "skills": sets[i][0].map(func(n): return Skills.entry(n))}
		var right := {"id": "theirs", "element": "翅", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": sets[i][1].map(func(n): return Skills.entry(n))}
		var arena = Arena.new()
		check(arena.configure(left, right, preload("res://runtime/game_config.gd").arena(), 61 + i).ok, "带新招的对局 %d 配置成功" % (i + 1))
		var show = Show.new(); show.size = Vector2(1280, 720)
		show.sound_enabled = false
		root.add_child(show)
		show.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "枯叶蝶"}, "rigs": {}})
		for k in 3000:
			var res: Dictionary = arena.advance(0.1 * show.sim_scale())
			show.present("battle", arena.snapshot(), false, res.events)
			show._process(0.1)
			if show.phase != "fight" and k > 20: break
		for name in show.fx.counts: seen[name] = true
		show.queue_free()
		await process_frame
	# 2026-11-17 招式按体形分套：按体形出招的动作改放自己的命中特效（hit_*），不再放旧的手法特效，所以两边都算。
	var fresh := ["toss", "grip", "lift", "shove", "streak", "kick", "dive", "wingslap", "gale", "flare", "sand", "shell", "hush", "eyespot", "web", "drain",
		"hit_sting", "hit_sting_poison", "hit_clamp", "hit_lift", "hit_ram", "hit_bite", "hit_spray", "hit_dust", "hit_wrap"].filter(func(n): return seen.has(n))
	print("新特效放出来的：", fresh)
	check(fresh.size() >= 8, "带新招真打三场，新特效放出来至少 8 种（实际 %d 种）" % fresh.size())


func unique_skill_fx() -> void:
	const Skills = preload("res://runtime/battle_skills.gd")
	const Catalog = preload("res://runtime/insect_ecology_catalog.gd")
	var items: Dictionary = preload("res://runtime/game_config.gd").Catalog.doc().items
	var expected := {"长足套索": "cls_u_lasso", "婚飞乱舞": "cls_u_swarmdance", "薄翅臭雾": "cls_u_thinmist",
		"蚁卫蜜露": "cls_u_honeydew", "寒夜振翅": "cls_u_frostwing", "踏波擒抱": "cls_u_ripple",
		"竖刺撞": "cls_u_spikeram", "千里迁飞": "cls_u_migrate", "水底伏刺": "cls_u_bubblestab", "冰隙伏咬": "cls_u_icebite"}
	for skill in expected:
		var species := str(Skills.UNIQUE.find_key(skill))
		var rig := "res://" + str(items[Catalog.species_id(species)].rig)
		var entry: Dictionary = Skills.entry(skill)
		var actor := {"id": "mine", "hp": 100, "stats": {"血量": 100}, "position": [-1, 0], "skills": [entry]}
		var rival := {"id": "theirs", "hp": 100, "stats": {"血量": 100}, "position": [1, 0]}
		var snapshot := {"actors": [actor, rival], "ticks": 0}
		var show := Show.new()
		show.size = Vector2(1280, 720)
		show.sound_enabled = false
		root.add_child(show)
		show.set_content_visuals({"names": {"mine": species}, "rigs": {"mine": rig}})
		show.present("battle", snapshot, false)
		show.skip_intro()
		var event := {"attacker": 0, "target": 0 if entry.kind == "buff" else 1, "skill": skill,
			"kind": entry.kind, "move": entry.move, "damage": 5 if entry.kind == "physical" else 0}
		for critical in ([false, true] if entry.kind == "physical" else [false]):
			event.critical = critical
			show.fx.played_fx.clear()
			show.present("battle", snapshot, false, [event])
			show.fx.advance(Fx.TRAVEL + 0.1)
			var played := show.fx.played_fx
			check(not played.is_empty() and played[0] == expected[skill]
				and played.filter(func(n): return n.begins_with("cls_")) == [expected[skill]]
				and not played.any(func(n): return n.begins_with("hit_") or n in ["hit", "heavy", "crit"]),
				"%s 使用 %s（会心 %s）的专属贴图，实际播放 %s" % [species, skill, critical, played])
		if entry.kind == "physical":
			show.fx.played_fx.clear()
			event.merge({"miss": true, "damage": 0, "critical": false}, true)
			show.present("battle", snapshot, false, [event])
			show.fx.advance(Fx.TRAVEL + 0.1)
			check(show.fx.played_fx.has("dodge") and not show.fx.played_fx.has(expected[skill]), "%s 落空时播放闪避" % skill)
		show.free()


func real_battle() -> void:
	var stats := {"血量": 60, "攻击": 14, "防御": 10, "速度": 20, "敏捷": 30, "耐久": 10}
	var left := {"id": "mine", "element": "甲", "stats": stats, "affection": 600, "passive": "none", "skills": []}
	var right := {"id": "theirs", "element": "刃", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}
	var opts: Dictionary = preload("res://runtime/game_config.gd").arena()
	var arena = Arena.new()
	check(arena.configure(left, right, opts, 11).ok, "对局配置成功")
	var show = Show.new(); show.size = Vector2(1280, 720)
	show.sound_enabled = false
	root.add_child(show)
	show.set_venue("festival")
	show.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "螳螂"}, "rigs": {}})
	var finished := [false]
	show.finished.connect(func(): finished[0] = true)
	for k in 6000:
		var res: Dictionary = arena.advance(0.1 * show.sim_scale())
		show.present("battle", arena.snapshot(), false, res.events)
		show._process(0.1)
		if finished[0]: break
	check(show.battle_log.duration > 0.0 and show.battle_log.sides[0].hits + show.battle_log.sides[1].hits > 0, "画面边播边记下对局")
	check(show.fx.counts.has("gong") and show.fx.counts.has("final") and show.fx.counts.has("pose"), "开打锣声、最后一击、胜者亮相都放了")
	check(finished[0] and show.phase == "report", "最后一击后回放，再出战报")
	check(not show._report.is_empty(), "斗虫大会有榊怜司的战报")
	show.queue_free()
	await process_frame
	# 双倒（2026-11-12）：两只同一刻倒下时，开瓮回放给了 draw_winner，画面按它收尾，赢的那只不摆倒地。
	var twin = Show.new(); twin.size = Vector2(1280, 720); twin.sound_enabled = false
	root.add_child(twin)
	twin.set_venue("practice")
	twin.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "螳螂"}, "rigs": {}})
	var duo = Arena.new(); duo.configure(left.duplicate(true), right.duplicate(true), opts, 11)
	twin.present("battle", duo.snapshot(), false, [])
	twin.draw_winner = 0
	var both_down: Dictionary = duo.snapshot()
	for side in 2: both_down.actors[side].hp = 0.0
	both_down.result = {"reason": "knockout", "winner": "draw", "seconds": 5.0, "remaining_ratios": [0.0, 0.0]}
	twin.present("battle", both_down, false, [])
	check(twin._winner == 0 and twin.phase == "ending", "double knockout ends with the given survivor as the winner")
	twin.queue_free()
	await process_frame


## 对战流程接进画面（2026-11-10）：派虫画面看得到先派上台的对手、能选虫和暗选打法；开打前对局不动、可以提斗志且开打后不重放；
## 赢的留台带血开打前写明；换打法、收虫有特效（音效同一刻响）；收虫不回放、直接战报，战报最上面写这一对的结果。
func match_flow() -> void:
	var show = Show.new(); show.size = Vector2(1280, 720)
	show.sound_enabled = false
	root.add_child(show)
	show.set_venue("hall"); show.match_mode = true
	var sent := []
	var grass := []
	var went_on := [false]
	show.dispatch_pressed.connect(func(id, style): sent.append([id, style]))
	show.grass_pressed.connect(func(k): grass.append(k))
	show.continue_pressed.connect(func(): went_on[0] = true)
	show.show_dispatch({"caption": "对方已经派虫上台", "left": [2, 3],
		"stage": [{}, {"id": "r0", "name": "螳螂", "rig": "", "hp": 0.6, "element": "刃", "size": 1.0, "label": "中·刃系"}],
		"cards": [{"id": "a", "name": "锹形虫", "level": 3, "hp": 0.7, "styles": [{"id": "assault", "name": "猛攻", "level": 2}]},
			{"id": "b", "name": "跳蛛", "level": 2, "hp": 1.0, "injured": true, "styles": []}]})
	show.announce_first(1)
	check(show.phase == "dispatch" and show.sim_scale() == 0.0 and show._stage_rigs.has(1) and not show._stage_rigs.has(0), "派虫：对方先派的虫站在台上，我方还空着，对局不动")
	check(show.fx.counts.has("lots") and show.fx.counts.has("enter"), "抽签、上台都放特效")
	check(show.lots.active() and not show._buttons.send.visible and show._cards.is_empty(), "抽签的小演出放着时，虫卡和按钮先不出来")
	show.lots.skip()
	check(show._buttons.send.visible and show._buttons.send.disabled and show._buttons.concede.visible and show._cards.size() == 2, "抽完签出虫卡；没选虫时派不了，可以认输")
	show._on_pick("a"); show._on_pick_style("assault"); show._on_button("send")
	check(sent == [["a", "assault"]], "选虫、暗选打法后派上场")
	var stats := {"血量": 60, "攻击": 14, "防御": 10, "速度": 20, "敏捷": 30, "耐久": 10}
	var left := {"id": "a", "element": "甲", "stats": stats, "affection": 60, "passive": "none", "skills": [], "hp_ratio": 0.7, "tactic": {"id": "assault", "skill": 0.4}}
	var right := {"id": "r0", "element": "刃", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}
	var arena = Arena.new()
	check(arena.configure(left, right, preload("res://runtime/game_config.gd").arena(), 7).ok, "带血开场的对局配置成功")
	show.begin_pair({"names": {"a": "锹形虫", "r0": "螳螂"}, "rigs": {}}, true, [{"id": "assault", "name": "猛攻", "level": 2}, {"id": "guard", "name": "稳守", "level": 1}])
	show.present("battle", arena.snapshot(), false, [])
	check(show.phase == "prefight" and show.sim_scale() == 0.0 and show._buttons.fight.visible and show._buttons.grass.visible, "开打前对局不动，有开打和引草")
	# 2026-11-16：状态栏上一直写着现在的打法；对方的开打一秒后才露出来，之前是问号。
	check(show._tactic_of(0, arena.snapshot().actors[0]) == {"id": "assault", "name": "猛攻"} and str(show._tactic_of(1, arena.snapshot().actors[1]).id) == "?", "状态栏：我方写着现在的打法，对方是问号")
	# 片山文的旁白解说去掉了（用户 2026-11-11）：留台带伤只在虫头上飘字，气泡里是操作提示。
	check(show.fx.effects.any(func(e): return str(e.get("text", "")).contains("留台续战")), "上一对留台带着伤，虫头上写明接着打")
	check(str(show._bubble.get("who", "")) != "片山文" and str(show._bubble.get("text", "")).contains("引草"), "开打前没有片山文解说，只有操作提示")
	show._on_button("grass")
	check(grass == ["rally"], "开打前引草是提斗志")
	check(arena.grass(0, "rally").ok, "核心接受开打前提斗志")
	show.grass_shown(0, "rally")
	# 2026-11-16 用户：引草后虫脚下一团火，像着火了。换成草伸进来撩和淡黄的气流，不放火苗。
	check(show.fx.counts.has("tease_grass") and not show.fx.counts.has("spirit") and not show.fx.counts.has("tease"), "引草提斗志：草从自己那一侧伸进来撩，不放火苗 " + str(show.fx.counts.keys()))
	# 2026-11-16 主管：草叶画得太大、盖住两只虫。草叶按这只虫在画面上的身长定长短（约 1.25 个身长），从虫外面伸进来。
	var blades: Array = show.fx.effects.filter(func(e): return str(e.name) == "tease_grass")
	check(blades.size() == 1 and float(blades[0].body) > 0.0 and is_equal_approx(float(show.fx.SPRITES.tease_grass[1]), 0.83), "引草的草叶带着虫的身长，按身长定大小")
	for k in 10: show._process(0.1) # 气流晚 0.7 秒出来
	check(show.fx.counts.has("spirit_aura") and not show.fx.counts.has("spirit"), "撩完是淡黄的气流，还是没有火苗")
	var teased: int = show.battle_log.sides[0].teases
	show._on_button("fight")
	check(show.phase == "fight" and show.fx.counts.has("gong") and show.sim_scale() > 0.0, "点开打才响锣、对局开始走")
	var res: Dictionary = arena.advance(0.05)
	show.present("battle", arena.snapshot(), false, res.events)
	check(res.events.any(func(e): return e.has("grass")) and show.battle_log.sides[0].teases == teased, "核心第一步报的提斗志不重放")
	show._process(0.05)
	check("猛攻" in str(show._buttons.switch.text) and not show._buttons.switch.disabled, "换打法按钮上写着现在的打法 " + str(show._buttons.switch.text))
	show._on_button("switch")
	var chips: Array = show._dyn.filter(func(b): return is_instance_valid(b) and b.has_meta("tactic"))
	var now_chip: Array = chips.filter(func(b): return str(b.get_meta("tactic")) == "assault")
	var other_chip: Array = chips.filter(func(b): return str(b.get_meta("tactic")) == "guard")
	check(chips.size() == 2 and now_chip.size() == 1 and now_chip[0].disabled and bool(now_chip[0].get_meta("row").now) and other_chip.size() == 1 and not other_chip[0].disabled,
		"点开的打法卡：现在那种也列着，标当前、点不了，别的能点")
	# 2026-11-16 用户：“切换模式的时候，这弹出来的选项都把另外的给遮住了”。打法卡横着一排在按钮列左边，不压任何按钮；每张有图标和一句说明。
	var shown_buttons: Array = show.BUTTON_KEYS.filter(func(k): return show._buttons[k].visible).map(func(k): return Rect2(show._buttons[k].position, show._buttons[k].size))
	var covers := false
	for c in chips:
		for r in shown_buttons:
			if Rect2(c.position, c.size).intersects(r): covers = true
	check(not covers, "打法卡不压任何按钮")
	check(is_equal_approx(chips[0].position.y, chips[1].position.y) and chips[1].position.x > chips[0].position.x + chips[0].size.x, "打法卡横着排成一排")
	check(Rect2(Vector2.ZERO, show.size).encloses(Rect2(chips[0].position, chips[0].size)) and Rect2(Vector2.ZERO, show.size).encloses(Rect2(chips[1].position, chips[1].size)), "打法卡都在画面里")
	check(not Rect2(chips[0].position, Vector2(chips[1].position.x + chips[1].size.x - chips[0].position.x, chips[0].size.y)).intersects(show.Plate.rect(show.size, 0)) and not Rect2(chips[0].position, Vector2(chips[1].position.x + chips[1].size.x - chips[0].position.x, chips[0].size.y)).intersects(show.Plate.rect(show.size, 1)), "打法卡不挡状态栏")
	check(show.Plate.tactic_texture("guard") != null and not show.BattleText.ui("tactic_desc_guard").begins_with("battle.") and not show.BattleText.ui("tactic_desc_nature").begins_with("battle."), "打法卡有图标和一句说明（文本表）")
	check(show.sim_scale() > 0.0, "展开打法卡时对局照走（不暂停）")
	# 收起：再点一次“换打法”、按取消键、点空白处。
	show._on_button("switch")
	check(not show._switch_open and show._switch_cards().is_empty() and show._dyn.filter(func(b): return is_instance_valid(b) and b.has_meta("tactic")).is_empty(), "再点一次换打法：那一排收起")
	show._on_button("switch")
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.physical_keycode = KEY_ESCAPE; esc.pressed = true
	show._input(esc)
	check(not show._switch_open, "按取消键：那一排收起")
	show._on_button("switch")
	check(not show._over_switch(Vector2(show.size.x * 0.5, show.size.y * 0.3)) and show._over_switch(show._switch_cards()[0].position + Vector2(10, 10)) and show._over_switch(show._buttons.switch.position + Vector2(4, 4)), "点在卡片、换打法按钮上不算点空白")
	show._close_switch()
	# 键盘、手柄：确认键打开，左右选，确认换。
	var chosen := []
	show.switch_pressed.connect(func(style): chosen.append(style))
	check(show.nav("confirm") and show._switch_open and show._switch_pick == 0, "打斗中按确认键打开那一排，停在第一张能换的")
	check(show.nav("move_right") and show._switch_pick == 0, "只有一张能换时左右还停在它上面")
	check(show.nav("confirm") and chosen == ["guard"] and not show._switch_open, "确认键换成停着的那种，那一排收起")
	# 点卡就换（接入方收到信号）。
	show._on_button("switch")
	show._switch_cards()[0].pressed.emit()
	check(chosen == ["guard", "guard"] and not show._switch_open, "点打法卡就换，那一排收起")
	check(arena.switch_tactic(0, {"id": "guard", "skill": 0.2}).ok, "开打后换一次打法")
	res = arena.advance(0.02)
	show.present("battle", arena.snapshot(), false, res.events)
	check(show.fx.counts.has("switch"), "换打法有特效")
	show._process(0.05)
	check(show._buttons.switch.disabled and show._buttons.switch.text == "已换成稳守", "换过打法后按钮写着换成了哪种 " + str(show._buttons.switch.text))
	check(show._tactic_of(0, arena.snapshot().actors[0]) == {"id": "guard", "name": "稳守"}, "状态栏上的打法跟着换")
	check(arena.withdraw(0).ok, "收虫")
	show.present("battle", arena.snapshot(), false, [])
	check(show.phase == "ending" and show.fx.counts.has("recall") and show._winner == 1, "收虫：一只手把虫收走，这一对算输")
	show.set_pair_report({"won": false, "draw": false, "headline": "收回来了", "why": "", "reasons": [], "tip": "先引草"}, ["吹哨喊退下来，这一小局算作让输。"], "派下一只")
	for k in 30: show._process(0.1)
	check(show.phase == "report" and not show.fx.counts.has("rewind") and show._buttons.continue.visible and show._buttons.continue.text == "派下一只", "收虫不回放，直接战报，按钮是派下一只")
	check(not show._report.is_empty() and show._report[0] == "吹哨喊退下来，这一小局算作让输。", "战报最上面写这一对的结果")
	show._on_button("continue")
	check(went_on[0], "点继续发信号")
	show.queue_free()
	await process_frame
