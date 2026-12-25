extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 验收会话的本殿融合实机走查（2026-11-20）：临时复制到被测工程 res://tools/qa/fusion4/ 跑，跑完删掉。
## 窗口模式运行（要截图）：--position -6000,-6000 --resolution 1280x720 --fixed-fps 30 --script res://tools/qa/fusion4/walk_fusion.gd -- out=<目录>
## 流程：已修本殿存档 → 亲本列表（幼虫、9 级不出现）→ 小黑＋远古虫预览（专属招不在可选里）→ 小黑＋锹形虫预览、选招、融合 → 详情五项与来源
## → 列表里融合虫只在“解体”行 → 存档、新会话读回、长相一致 → 图鉴 → 解体拿回两只原虫。每个界面中、英、日各拍一张，并查文字截断与出框。
const Loc = preload("res://runtime/localization.gd")
## 多语言暂停（用户 2026-11-20 定只做中文）：只查中文；恢复时改回 ["zh", "en", "ja"]。
const LANGS := ["zh"]
var farm
var out := ""
var shot_no := 0
var report := []
var cut_total := 0

func _run_all() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): out = arg.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	await walk()
	var f := FileAccess.open(out + "/走查.txt", FileAccess.WRITE)
	f.store_string("\n".join(report))
	f.close()
	print("WALK %d checks, %d failures, 截断出框 %d 处" % [checks, failures, cut_total])
	quit(1 if failures else 0)

func note(s: String) -> void:
	report.append(s)
	print("WALK ", s)

func ok(v: bool, what: String) -> void:
	check(v, what)
	note(("通过 " if v else "不通过 ") + what)

func hold(n: int) -> void:
	for i in n:
		if is_instance_valid(farm):
			farm.focused = true
			farm._fit_modal_panel()
		await process_frame

func snap(tag: String) -> void:
	await hold(3)
	await RenderingServer.frame_post_draw
	shot_no += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shot_no, tag])

func _font_w(c: Control, text: String) -> float:
	var font: Font = c.get_theme_font("font")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x

## 某个界面里文字放不下（截断、省略号）或控件伸出面板外。
func cuts(box: Control) -> Array:
	var found := []
	if box == null or not is_instance_valid(box): return found
	var frame: Rect2 = box.get_global_rect().grow(1.5)
	for c in box.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.size.x <= 0: continue
		var r: Rect2 = c.get_global_rect()
		var scroll: Node = c.get_parent()
		while scroll != null and not scroll is ScrollContainer and scroll != box: scroll = scroll.get_parent()
		var limit: Rect2 = frame if not scroll is ScrollContainer else (scroll as Control).get_global_rect().grow(1.5)
		if scroll is ScrollContainer:
			if r.position.x < limit.position.x or r.end.x > limit.end.x: found.append("出框 %s「%s」" % [c.get_class(), str(c.get("text")).left(20)])
		elif not limit.encloses(r) and (c is Label or c is Button):
			found.append("出框 %s「%s」" % [c.get_class(), str(c.get("text")).left(20)])
		if c is Label and c.text != "":
			var l: Label = c
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				for line in l.text.split("\n"):
					if _font_w(l, line) > l.size.x + 1.0: found.append("截断 Label「%s」需 %d 有 %d" % [line.left(24), _font_w(l, line), l.size.x])
			elif l.max_lines_visible > 0 and l.get_line_count() > l.max_lines_visible:
				found.append("行数不够 Label「%s」" % l.text.left(24))
		elif c is Button and c.text != "":
			var b: Button = c
			var need := _font_w(b, b.text)
			if (b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and need > b.size.x:
				found.append("截断 Button「%s」" % b.text.left(24))
	return found

## 同一个界面按中、英、日各建一次、拍一张、查截断。
func tri(tag: String, rebuild: Callable, box_of: Callable) -> void:
	for lang in LANGS:
		Loc.set_language(lang)
		rebuild.call()
		await hold(10)
		var c: Array = cuts(box_of.call())
		cut_total += c.size()
		note("%s/%s：%s" % [tag, lang, "无截断出框" if c.is_empty() else "；".join(c)])
		await snap("%s_%s" % [tag, lang])
	Loc.set_language("zh")
	rebuild.call()
	await hold(6)

func modal_box() -> Control:
	return farm.modal

func detail_box() -> Control:
	return farm.insect_detail

func buttons(box: Node) -> Array:
	var t := []
	if box != null and is_instance_valid(box):
		for b in box.find_children("*", "Button", true, false):
			if b.is_visible_in_tree(): t.append(b.tooltip_text if b.tooltip_text != "" else b.text)
	return t

func walk() -> void:
	var s = new_session()
	prepare_hall(s)
	var pair := prepare_parents(s)
	var doc = JSON.parse_string(s.ledger.to_json())
	var st = doc.state.domains[s.NS]
	var dd = s._domains(st)
	for i in 3:
		var sp: String = str(s.InsectLife.Catalog.species_id(["巨脉蜻蜓", "螳螂", "天牛"][i]))
		check(not s._dojo_prize_bug(st, dd, "dojo_1", sp, 3, int(s.view().day), 950 + i, false).is_empty(), "夹具 " + sp)
	st.insects = dd.insects.snapshot()
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "夹具读回")
	s.ledger = patched
	var extra: Array = []
	for want in ["巨脉蜻蜓", "螳螂", "天牛"]:
		for id in s._snapshot().insects.bugs:
			if not id in pair and s.InsectLife.metadata(s._snapshot().insects.bugs[id].species).name == want: extra.append(id)
	ok(extra.size() == 3, "另放远古虫、幼虫、9 级虫各一只（%d）" % extra.size())
	patch(s, func(game):
		var bug: Dictionary = game.insects.bugs[extra[0]]
		bug.level = 10
		bug.xp = s.Insects.xp_for_level(10)
		bug.skills = s.InsectLife.skills_for(bug.species, 10)
		, "远古 10 级")
	var names := {}
	for id in s._snapshot().insects.bugs:
		names[id] = s.InsectLife.metadata(s._snapshot().insects.bugs[id].species).name
	note("虫：" + str(names))
	var ancient: String = extra[0]
	ok(s.InsectLife.metadata(s._snapshot().insects.bugs[ancient].species).get("ancient", false), "巨脉蜻蜓是远古虫")
	goto(s, "temple_honden", ALTAR)
	var file := temp_root + "/walk.json"
	ok(s.save_game(file).ok, "准备存档")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = temp_root + "/"
	root.add_child(farm)
	var loaded: Dictionary = farm._load_save(file)
	ok(loaded.get("ok", false), "读档进本殿 " + str(loaded).left(300))
	farm.focused = true
	farm.guide.enabled = false
	farm.insect_look_due = false
	farm.key_help_until = 0
	farm._close_modal()
	await hold(20)
	await snap("本殿供品台")
	farm.mouse_target = false
	farm.context_action()
	await hold(10)
	ok(farm.modal_kind == "fusion", "供品台按互动打开融合")
	var list := buttons(farm.modal)
	note("亲本列表按钮：" + str(list))
	ok("小黑" in list and names[pair[1]] in list and names[ancient] in list, "两只 10 级成虫和远古虫可选")
	ok(not names[extra[1]] in list, "3 级成虫（%s）不在列表" % names[extra[1]])
	ok(not names[extra[2]] in list, "3 级成虫（%s）不在列表" % names[extra[2]])
	var sample: Dictionary = farm.session._snapshot()
	ok(farm.session._fusion_pair(sample, pair[0], extra[2], 42).get("error", "") == "fusion_needs_max_level", "绕过列表直接拿 3 级虫配对被拒")
	sample.insects.bugs[extra[1]].level = 10
	sample.insects.bugs[extra[1]].adult = false
	ok(farm.session._fusion_pair(sample, pair[0], extra[1], 42).get("error", "") == "fusion_needs_max_level", "10 级幼虫配对被拒（只改内存快照）")
	sample.insects.bugs[extra[1]].adult = true
	ok(farm.session._fusion_pair(sample, pair[0], extra[1], 42).get("ok", false), "同一只改成 10 级成虫就能配（对照）")
	await tri("亲本列表", func(): farm.show_fusion("", true), modal_box)
	# 小黑 + 远古虫：专属招不在可选里
	farm._pick_fusion("a", pair[0]); farm._pick_fusion("b", ancient)
	await hold(10)
	var own: String = farm.session.InsectLife.own_kit(farm.session._snapshot().insects.bugs[ancient].species).unique
	var pv: Dictionary = farm.fusion.preview
	ok(own != "" and not own in pv.get("skills", []), "远古专属招「%s」不在融合可选招里（可选 %s）" % [own, pv.get("skills", [])])
	ok(not farm.BattleText.skill(own) in buttons(farm.modal), "预览界面没有专属招按钮")
	await snap("远古亲本预览")
	# 小黑 + 锹形虫
	farm.show_fusion("", true)
	farm._pick_fusion("a", pair[0]); farm._pick_fusion("b", pair[1])
	await hold(12)
	pv = farm.fusion.preview
	farm._toggle_fusion_skill(pv.skills[0])
	var side: String = pv.passives.keys().back()
	farm._pick_fusion_passive(side)
	await tri("预览选招", func(): farm.show_fusion("", false), modal_box)
	var layout: String = s.Ledger._encode(farm.modal.find_child("FusionPreview", true, false).rig.layout)
	farm._confirm_fusion()
	await hold(10)
	var fused: Array = farm.session.fusion_roster().filter(func(b): return b.fused)
	ok(fused.size() == 1, "融合出一只")
	if fused.is_empty(): return
	var uid: String = fused[0].id
	if farm.modal_kind == "insect_rename": farm._skip_insect_names([uid])
	await hold(16)
	ok(is_instance_valid(farm.insect_detail), "融合后打开虫详情")
	var bug: Dictionary = farm.session._snapshot().insects.bugs[uid]
	ok(int(bug.level) == 1 and not bug.get("shiny", false), "融合虫 1 级、不带异色（亲本小黑是异色）")
	ok(not pair[0] in farm.session._snapshot().insects.bugs and not pair[1] in farm.session._snapshot().insects.bugs, "两只亲本离开虫箱")
	var open_detail := func():
		if is_instance_valid(farm.insect_detail): farm.InsectDetail.close(farm)
		farm.show_insect_detail(uid, func(_c): pass)
		await hold(4)
		for b in farm.insect_detail.find_children("*", "Button", true, false):
			if b.text == Loc.t("ui.fusion.sources") or b.tooltip_text == Loc.t("ui.fusion.sources"): b.pressed.emit()
	await tri("详情五项与来源", open_detail, detail_box)
	for i in 5:
		var row: Label = farm.insect_detail.find_child("Harmony" + str(i), true, false)
		note("协调度第 %d 项：%s" % [i, row.text if row else "缺"])
	var src: Control = farm.insect_detail.find_child("FusionSources", true, false)
	ok(src != null and src.visible and src.get_child_count() > 0, "部件来源展开 %d 行" % (src.get_child_count() if src else 0))
	if src: for r in src.get_children(): note("来源：" + str(r.get("text") if r.get("text") != null else buttons(r)))
	ok(layout == s.Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout), "预览和详情长相一致")
	farm.InsectDetail.close(farm)
	farm.show_fusion("", true)
	await hold(8)
	list = buttons(farm.modal)
	note("融合后列表按钮：" + str(list))
	ok(Loc.t("ui.fusion.split") in list, "融合虫出现在解体行")
	var pick_names := []
	for b in farm.modal.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.get_parent() is HFlowContainer and b.get_parent().get_child_count() > 0 and not Loc.t("ui.fusion.split") in buttons(b.get_parent()): pick_names.append(b.tooltip_text)
	ok(not fused[0].name in pick_names and not str(fused[0].nickname) in pick_names.filter(func(x): return x != ""), "融合虫不在选亲本按钮里（%s）" % [pick_names])
	ok(farm.session._fusion_pair(farm.session._snapshot(), uid, ancient, 42).get("error", "") == "fused_cannot_fuse", "融合虫再融合被拒")
	await tri("融合后列表", func(): farm.show_fusion("", true), modal_box)
	# 存档、新会话读回
	ok(farm.session.save_game(file).ok, "存档")
	farm._close_modal()
	for key in farm._fusion_handles: farm.InsectDetail.InsectRig.memory_layouts.erase(key)
	farm._fusion_handles.clear()
	farm.session = Session.new()
	farm.session.configure_map("clear_farm")
	farm.request_load(file)
	await hold(10)
	for b in farm.modal.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text == Loc.t("ui.confirm.yes") or b.tooltip_text == Loc.t("ui.confirm.yes")): b.pressed.emit(); break
	await hold(10)
	ok(farm.current_save == file, "读档成功")
	farm.guide.enabled = false
	farm.insect_look_due = false
	farm._close_modal()
	farm.show_insect_detail(uid, func(_c): pass)
	await hold(14)
	ok(is_instance_valid(farm.insect_detail) and layout == s.Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout), "读档后长相和预览一致")
	await snap("读档后详情")
	farm.InsectDetail.close(farm)
	farm.show_fusion("", true)
	await hold(6)
	await tri("图鉴", func(): farm._show_fusion_book(), modal_box)
	var book: Array = farm.state.fusion_book
	ok(book.size() == 1 and int(book[0].best) == int(pv.score.total), "图鉴一条、最高 %s" % [book[0].best if book.size() else "无"])
	await tri("解体确认", func(): farm._ask_unfuse(uid), modal_box)
	var before_split: int = farm.session._snapshot().insects.bugs.size()
	for b in farm.modal.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text == Loc.t("ui.fusion.split") or b.tooltip_text == Loc.t("ui.fusion.split")): b.pressed.emit(); break
	await hold(12)
	var after: Dictionary = farm.session._snapshot().insects.bugs
	ok(after.has(pair[0]) and after.has(pair[1]) and not after.has(uid), "解体后两只原虫原 ID 回来、融合虫消失（%d→%d）" % [before_split, after.size()])
	if after.has(pair[0]):
		ok(int(after[pair[0]].level) == 10 and int(after[pair[1]].level) == 10 and int(after[pair[0]].affection) == 42, "原虫 10 级、好感 42")
		ok(farm.session._snapshot().insect_names.get(pair[0], "") == "小黑" and after[pair[0]].get("shiny", false), "小黑名字和异色都还在")
	ok(farm.state.fusion_book.size() == 1, "解体后图鉴还在")
	await snap("解体后列表")
	farm.set_process(false)
	farm.free()
	await process_frame
