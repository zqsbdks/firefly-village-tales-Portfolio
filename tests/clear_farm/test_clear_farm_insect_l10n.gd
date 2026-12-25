extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 同一份存档切换语言。-- evidence=<目录> 时同时从渲染窗口取五张原图。
const Loc = preload("res://runtime/localization.gd")
var farm
var evidence := ""
var banned := PackedStringArray()
var scanned := 0


func _run_all() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("evidence="): evidence = arg.trim_prefix("evidence=")
	old_start_kit = false
	var session = new_session()
	home(session)
	run(session,"sleep")
	at_site(session,"ahu_insect_shop")
	session.advance_time(300.0,false)
	run(session,"npc_gift",{"gift_id":"ahu_welcome"})
	prepare_hall(session)
	var pair := prepare_parents(session)
	if session.InsectLife.metadata(session._snapshot().insects.bugs[pair[0]].species).name!="独角仙":
		pair.reverse()
	patch(session,func(game):
		game.insects.bugs[pair[0]].shiny = true
		game.insects.bugs[pair[1]].erase("shiny")
		var ancient: String = session.InsectLife.ancient_id("巨脉蜻蜓")
		game.amber_pieces = {session.InsectLife.amber_set(ancient)[0]:2},"固定异色亲本与可出售碎块")
	run(session,"insect_name_many",{"names":{pair[0]:"小黑",pair[1]:""}})
	goto(session,"temple_honden",ALTAR)
	var file := temp_root + "/parents.json"
	check(session.save_game(file).ok,"保存两只满级亲本")
	for lang in ["zh","en","ja"]:
		farm = load("res://clear_farm.tscn").instantiate()
		farm.save_root = temp_root + "/"
		root.add_child(farm)
		farm.set_process(false)
		farm.set_language(lang)
		var loaded: Dictionary = farm._load_save(file)
		check(loaded.ok,"读入相同亲本 "+str(loaded.get("error","")))
		if not loaded.ok: break
		farm.focused = true
		farm.guide.enabled = false
		farm.insect_look_due = false
		farm.key_help_until = 0
		farm._close_modal()
		for i in (35 if not evidence.is_empty() else 1):
			farm.focused=true
			await process_frame
		await pages(pair,lang)
		farm.set_process(false)
		var audio = root.get_node_or_null("Audio")
		if audio!=null: audio.stop_all()
		for frame in 10: await process_frame
		farm.free()
		await process_frame
	for frame in 6: await process_frame
	print("Insect localization: %d checks, %d failures, %d visible strings" % [checks,failures,scanned])
	quit(1 if failures else 0)


func catalogue(lang: String) -> void:
	banned.clear()
	var habits := {}
	for species in farm.session.InsectLife.species():
		var meta: Dictionary = farm.session.InsectLife.metadata(species)
		var raw := str(meta.name)
		var key := "battle.insect.u"+raw.to_utf8_buffer().hex_encode()
		check(Loc.translated(key,lang) and Loc.insect(raw)==Loc.t(key),lang+" "+raw)
		if lang!="zh" and not raw in Loc.insect(raw): banned.append(raw)
		var cap: Dictionary = farm.session.BattlePassive.resolve(species)
		habits[cap.passive_name] = true
		habits[cap.passive_source_name] = true
	for raw in habits:
		var term := Loc.habit(raw)
		check(term!="" and not term.begins_with("【"),"习性 "+str(raw)+" "+term)
		if lang!="zh" and not raw in term: banned.append(raw)
	for spec in farm.session.InsectLife.ANCIENT_PIECES.values():
		for part in spec.parts:
			var key := "insect.part.u"+str(part).to_utf8_buffer().hex_encode()
			check(Loc.translated(key,lang) and Loc.amber_part(part)==Loc.t(key),"碎块 "+part)


func scan_text(value: String, where: String) -> void:
	if value.is_empty(): return
	scanned += 1
	check(not "【insect." in value,where+" "+value)
	for raw in banned:
		if raw in value: check(false,"%s %s 漏译 %s：%s" % [Loc.language,where,raw,value])


func page(panel: Control, tag: String, expected: Array, capture := false) -> void:
	for frame in (18 if not evidence.is_empty() else 3):
		farm.focused = true
		farm._fit_modal_panel()
		await process_frame
	var words := PackedStringArray()
	for node in farm.find_children("*","Control",true,false):
		if not node.is_visible_in_tree(): continue
		var fields := [node.tooltip_text,node.accessibility_name,node.accessibility_description]
		if node is Label or node is Button or node is RichTextLabel or node is LineEdit: fields.append(node.text)
		if node is LineEdit: fields.append(node.placeholder_text)
		for field in fields:
			if node == panel or panel.is_ancestor_of(node): words.append(str(field))
			scan_text(str(field),tag+"/"+str(node.name))
	for term in expected:
		check(str(term) in "\n".join(words),"%s %s 应显示 %s" % [Loc.language,tag,term])
	if capture and not evidence.is_empty():
		await process_frame
		var path := evidence.path_join("%s_%s.png" % [tag,Loc.language])
		check(root.get_texture().get_image().save_png(path)==OK,"写入 "+path)


func pages(pair: Array, lang: String) -> void:
	catalogue(lang)
	check(Loc.content(farm.World.area_name("temple_honden"))==Loc.t("content.insect_temple_honden"),"本殿地名")
	var stag: String = {"zh":"锹形虫","en":"Stag Beetle","ja":"クワガタムシ"}[lang]
	var rhino: String = {"zh":"独角仙","en":"Rhinoceros Beetle","ja":"カブトムシ"}[lang]
	var jaws: String = {"zh":"大颚","en":"Mandibles","ja":"大あご"}[lang]
	var nick: String = "小黑"
	check(farm._bug_shown({"name":"独角仙","nickname":"锹形虫"})=="锹形虫","重名昵称原样显示")
	check(farm._bug_title({"name":"锹形虫","nickname":"{species}"}).begins_with("{species}"),"昵称里的占位符保持原样")
	farm.show_insects()
	await page(farm.modal,"01_虫箱",[nick,stag,rhino,jaws],true)
	farm.show_insect_overview()
	await page(farm.modal,"虫子总览",[stag])
	farm.show_insect_rename(pair[1])
	await page(farm.modal,"改名",[stag])
	farm.show_learn(pair[1],"")
	await page(farm.modal,"学招",[stag])
	farm.show_feed(pair[1])
	await page(farm.modal,"喂食",[stag])
	farm.show_insect_box("home:11,11")
	await page(farm.insect_box_view,"新版箱内",[])
	farm.insect_box_view._close()
	await process_frame
	farm._book_codex_kind("insect")
	await page(farm.modal,"手账虫图鉴",[])
	farm.show_gu_jar("",{"gu":{"insects":["独角仙","锹形虫"],"ready":true}})
	await page(farm.modal,"养蛊瓮",[rhino,stag])
	farm.show_temple()
	await page(farm.modal,"神庙",[Loc.insect(farm.session.InsectLife.Catalog.GOLDEN)])
	farm.show_amber()
	await page(farm.modal,"含虫碎块",[Loc.insect("巨脉蜻蜓")])
	farm.MuseumView.show_hall(farm,"insect")
	await page(farm.modal,"虫类展厅",[Loc.insect("瓢虫")])
	farm.show_shop("ahu_insect_shop")
	farm.finish_rows()
	await page(farm.modal,"斗虫用品店",[Loc.content("耐力果冻")])
	farm._confirm_wager(1,farm._name_entry(pair[0]))
	await page(farm.modal,"商店押虫",[nick])
	var letter: Dictionary = farm.session.Letters._net_hint_letter(2)
	letter.body = "瓢虫" # 模拟换语言前缓存的旧字段
	farm._show_letter(letter)
	await page(farm.modal,"领虫来信",[Loc.t("mail.ahu_net.body")])
	farm._start_grass_pop({"name":"锹形虫"})
	scan_text(farm.message,"捕捉提示")
	check(stag in farm.message,"捕捉提示里的物种")
	farm._end_grass_pop()
	farm._show_dialogue("sakaki_reiji",{"text":"","trade_offer":{"want":farm._name_entry(pair[1]).species,"want_name":"锹形虫","give_name":"独角仙"}})
	await page(farm.modal,"换虫",[stag,rhino])
	farm.show_fusion("")
	await page(farm.modal,"亲本",[nick,stag])
	farm._pick_fusion("a",pair[0])
	pick_stag(pair[1])
	check(farm.modal.find_child("FusionPreview",true,false)!=null,"进入预览")
	for b in farm.modal.find_children("*","Button",true,false):
		check(b.text!=Loc.t("ui.fusion.reselect_btn") and b.tooltip_text!=Loc.t("ui.fusion.reselect_btn"),"预览没有重复的重选按钮")
	farm.modal.find_child("ModalLeave",true,false).pressed.emit()
	check(farm.modal_kind=="fusion" and farm.fusion.a=="" and farm.fusion.preview.is_empty(),"手账返回箭头重新选择亲本")
	farm._pick_fusion("a",pair[0])
	pick_stag(pair[1])
	farm._pick_fusion_passive("b")
	await page(farm.modal,"03_融合预览",[nick+" × "+stag],true)
	var next_lang := "ja" if lang=="en" else "en"
	farm.set_language(next_lang)
	var pair_label := nick+" × "+Loc.insect("锹形虫")
	check(farm.modal.find_child("FusionPreview",true,false)!=null and farm.fusion.passive=="b","切语言不丢选择")
	var headings: Array = farm.modal.find_children("*","Label",true,false)
	check(headings.any(func(label): return label.text==pair_label),"打开预览切语言后重绘亲本")
	farm.set_language(lang)
	farm._confirm_fusion()
	var fused: Array = farm.session.fusion_roster().filter(func(b): return b.fused)
	if fused.is_empty(): check(false,"融合成功"); return
	var uid: String = fused[0].id
	if farm.modal_kind=="insect_rename": farm._skip_insect_names([uid])
	await process_frame
	if not is_instance_valid(farm.insect_detail): farm._fusion_detail(uid)
	for button in farm.insect_detail.find_children("*","Button",true,false):
		if button.text==Loc.t("ui.fusion.sources"): button.pressed.emit()
	await page(farm.insect_detail,"02_虫详情",[jaws,nick,stag],true)
	farm.InsectDetail.close(farm)
	await process_frame
	farm._show_fusion_book()
	await page(farm.modal,"04_图鉴",[rhino,stag],true)
	farm._close_modal()
	var result: Dictionary = farm._command("insect_unfuse",{"insect_id":uid})
	check(result.get("ok",false),"返还原虫")
	var started: Dictionary = farm.start_battle(pair[0])
	if not started.get("ok",false): check(false,"练习斗虫 "+str(started)); return
	for i in 10: farm._process(0.05)
	var battle = farm.battle_canvas
	battle.cutscene.skip_silent()
	for i in 24:
		farm._process(1.0/30)
		await process_frame
	check(battle.shown_name(0)==nick,"绘制名牌保留昵称")
	for side in 2:
		scan_text(battle.shown_name(side),"斗虫称呼")
		scan_text(farm.BattleText.insect(battle.names[side]),"斗虫名牌物种")
	await page(battle,"05_斗虫",[],true)
	var limb: String = battle.BattleLog.part_label({"part":"legs","key":"L0"})
	check(limb=={"zh":"左前腿","en":"Left Front Leg","ja":"左前脚"}[lang],"断肢部件三语")
	battle.battle_log.sides[0].severed.append(limb)
	var report := "\n".join(battle.talk.report(battle.battle_log,["{n}",stag]))
	check("{n}" in report and limb in report,"赛后解说保留昵称和部件名")
	scan_text(report,"赛后战报")
	farm._abandon_battle()
	farm._close_modal()
	farm._save_insect_name(pair[0],"{walk}")
	check("{walk}" in farm.message,"改名提示保留与输入动作同名的昵称")

## 用可复现的预览挑到确实装有大颚的一例，三种语言在相同的部件和协调度上比较。
func pick_stag(uid: String) -> void:
	for draw_seed in range(1,65):
		seed(draw_seed)
		farm._pick_fusion("b",uid)
		if farm.fusion.preview.passives.has("b"): return
	check(false,"亲本锹形虫的大颚可选")
