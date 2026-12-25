extends SceneTree
## 无障碍选项逐页核实脚本（2026-11-18）：
## 逐个打开所有界面，分别在开/关大字号、色弱模式、减少动态效果、手柄操作下检查并打印结果。
## 用法：
## F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/qa/check_a11y.gd

const StartKit = preload("res://tests/support/start_kit.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const GameSettings = preload("res://ui/clear_farm/game_settings.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const InsectDetail = preload("res://ui/clear_farm/insect_detail.gd")
const BattleShow = preload("res://ui/battle/battle_show.gd")
const BattlePlate = preload("res://ui/battle/battle_plate.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const BoardView = preload("res://ui/clear_farm/board_view.gd")

var farm
var test_root := "user://clear_farm_v18/a11y_qa_%d/" % OS.get_process_id()
var report_lines: Array[String] = []
var issues: Array[String] = []


func _initialize() -> void:
	# 5 分钟超时自动退出，防止报错后挂住
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func():
		push_error("check_a11y.gd 超时 300 秒，自动退出")
		quit(1)
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	call_deferred("_run_all")


func _log(line: String) -> void:
	report_lines.append(line)
	print(line)


func _issue(screen: String, category: String, detail: String) -> void:
	var msg := "[%s][%s] %s" % [screen, category, detail]
	issues.append(msg)
	_log("  ! " + msg)


func _setup_farm() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = test_root
	root.size = Vector2i(1280, 720)
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	# 跳过标题直接建档开局
	farm.start_new_game("", {"name": "测试员", "gender": "male", "farm": ""})
	await process_frame
	for i in 400:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion():
			break
		farm.story_view.advance()
	await process_frame
	farm._close_modal()
	# 塞一些物品、虫子、村民记录，保证各页面都有真实内容可查
	var doc: Dictionary = JSON.parse_string(farm.session.ledger.to_json())
	var seed_items := {"turnip_seed": 5, "turnip": 3, "insect_jelly": 5, "apple": 3, "wood": 20, "stone": 20}
	for id in seed_items:
		doc.state.slots.append({"id": id, "quantity": int(seed_items[id]), "quality": 0})
	doc.state.slots.append({"id": "turnip", "quantity": 2, "quality": 1})
	doc.state.slots.append({"id": "turnip", "quantity": 2, "quality": 2})
	doc.state.slots.append({"id": "turnip", "quantity": 2, "quality": 3})
	var known = farm.session._acquisition().observe(doc.state.domains.game.acquisition_history, ["turnip_seed", "turnip", "insect_jelly", "apple", "wood", "stone"], [])
	if known.ok:
		doc.state.domains.game.acquisition_history = known.candidate
	var ledger = farm.session._ledger()
	if ledger.load_json(JSON.stringify(doc)).ok:
		farm.session.ledger = ledger
	# 放一只虫和虫箱（直接放进 farm.state 供界面检查）
	farm._sync_view()
	var Life = farm.session.InsectLife
	var ant_id: String = Life.Catalog.species_id("蚂蚁")
	var bug: Dictionary = Life.generated("qa_bug_1", ant_id, "qa_seed_1")
	bug.merge({"id": "qa_bug_1", "name": "蚂蚁", "fed_today": false, "skill_names": ["冲撞"], "in_bag": true, "mark_names": [], "box_id": "home:1,1", "box_fit": true, "stats": {"血量": 100, "攻击": 20, "防御": 15, "耐久": 15, "速度": 15, "敏捷": 15}, "nourish": {}}, true)
	farm.state["insects"] = [bug]
	farm.state["insect_boxes"] = [{"id": "home:1,1", "kind": "sand", "tier": "s", "area": "home", "capacity": 8, "insect_ids": ["qa_bug_1"]}]
	farm.state["insect_cage"] = {"kind": "small", "capacity": 8, "count": 0, "porch": 0, "insects": []}


func _run_all() -> void:
	await _setup_farm()
	_log("=== 无障碍逐页核实报告 ===")
	await _check_start_and_title()
	await _check_notebook_pages()
	await _check_shop_and_shipping()
	await _check_dialogue_and_story()
	await _check_insect_box_and_detail()
	await _check_fishing()
	await _check_battle()
	await _check_other_modals()
	await _check_colorblind_details()
	await _check_reduce_motion_details()
	_log("\n=== 汇总：共发现 %d 条问题 ===" % issues.size())
	farm.queue_free()
	await process_frame
	quit(0)


# ---------------------------------------------------------------- 通用检查工具
func _visible_text_controls(root_node: Node) -> Array:
	var out := []
	if not is_instance_valid(root_node): return out
	for n in root_node.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		if c is Label or c is Button or c is RichTextLabel or c is LineEdit:
			if c is Label and str(c.text).strip_edges() == "": continue
			if c is Button and str(c.text).strip_edges() == "": continue
			if c is RichTextLabel and str(c.text).strip_edges() == "": continue
			out.append(c)
	return out


func _font_size_of(c: Control) -> int:
	if c is RichTextLabel:
		return c.get_theme_font_size("normal_font_size")
	return c.get_theme_font_size("font_size")


func _snapshot_fonts(root_node: Node) -> Array:
	var res := []
	for c in _visible_text_controls(root_node):
		res.append({"node": c, "name": c.name, "cls": c.get_class(), "text": str(c.get("text")).substr(0, 24), "size": _font_size_of(c)})
	return res


func _check_font_scaling_and_overflow(screen: String, opener: Callable, closer: Callable, is_dialog := false) -> void:
	var key := "dialog_font" if is_dialog else "ui_font"
	farm.settings.set_value(key, 1.0)
	opener.call()
	farm._process(0.05)
	await process_frame
	farm._process(0.05)
	await process_frame
	var root_node: Node = _active_root()
	var base := _snapshot_fonts(root_node)
	closer.call()
	await process_frame

	farm.settings.set_value(key, 1.3)
	opener.call()
	farm._process(0.05)
	await process_frame
	farm._process(0.05)
	await process_frame
	var large_root: Node = _active_root()
	var large := _snapshot_fonts(large_root)
	var scaled := 0
	var fixed := 0
	var fixed_samples: Array[String] = []
	for i in mini(base.size(), large.size()):
		if large[i].size > base[i].size:
			scaled += 1
		else:
			fixed += 1
			if fixed_samples.size() < 5:
				fixed_samples.append("%s(%s:%d)" % [large[i].text, large[i].cls, large[i].size])
	# 检查文字溢出（不折行且不裁剪的控件内容最小宽度 > 实际宽度，或超出视口）
	var overflows: Array[String] = []
	var bounds := Vector2(1280, 720) if large_root is BattleShow else Vector2(640, 360)
	for entry in large:
		var c: Control = entry.node
		if not is_instance_valid(c): continue
		if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and not c.clip_text:
			var min_w := c.get_combined_minimum_size().x
			if c.size.x > 4.0 and min_w > c.size.x + 3.0:
				overflows.append("Label'%s'(min=%.0f>w=%.0f)" % [entry.text, min_w, c.size.x])
		elif c is Button and not c.clip_text:
			var min_w := c.get_combined_minimum_size().x
			if c.size.x > 4.0 and min_w > c.size.x + 3.0:
				overflows.append("Btn'%s'(min=%.0f>w=%.0f)" % [entry.text, min_w, c.size.x])
		var gr := c.get_global_rect()
		var in_scroll := false
		var p: Node = c.get_parent()
		while p != null:
			if p is ScrollContainer:
				in_scroll = true
				var sr := (p as ScrollContainer).get_global_rect()
				if gr.size.x > 0 and gr.end.x > sr.end.x + 4.0:
					overflows.append("ScrollClipX'%s'(%.0f>%.0f)" % [entry.text, gr.end.x, sr.end.x])
				break
			p = p.get_parent()
		if not in_scroll and gr.size.x > 0 and (gr.end.x > bounds.x + 4.0 or gr.end.y > bounds.y + 4.0):
			overflows.append("OutOfView'%s'(end=%s)" % [entry.text, str(gr.end)])
	closer.call()
	await process_frame
	farm.settings.set_value(key, 1.0)
	_log("[%s][大字号] 缩放=%d 固定=%d 溢出=%d" % [screen, scaled, fixed, overflows.size()])
	if fixed > 0:
		_issue(screen, "大字号", "%d 个控件未随 %s 放大: %s" % [fixed, key, ", ".join(fixed_samples)])
	if overflows.size() > 0:
		_issue(screen, "文字溢出", "%d 处溢出: %s" % [overflows.size(), ", ".join(overflows.slice(0, 5))])


func _check_gamepad_reach(screen: String, opener: Callable, closer: Callable) -> void:
	farm.binds.set_device("pad")
	opener.call()
	farm._process(0.05)
	await process_frame
	farm._process(0.05)
	await process_frame
	var root_node := _active_root()
	if root_node == null:
		_issue(screen, "手柄", "打开后未找到根控件")
		closer.call()
		await process_frame
		return
	var focusables := FocusNav.focusables(root_node)
	var all_buttons := []
	for n in root_node.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and not b.disabled:
			all_buttons.append(b)
	if focusables.is_empty() and all_buttons.is_empty():
		_log("[%s][手柄] 无可聚焦按钮（纯展示/画布）" % screen)
		closer.call()
		await process_frame
		return
	# 模拟手柄导航：先按一下下键激活焦点，再用 BFS/四向尝试走遍所有焦点
	var visited := {}
	if root_node == farm.modal:
		farm._pad_ui("move_down")
	else:
		FocusNav.focus_index(root_node, 0)
	var first := FocusNav.current(root_node)
	if first != null:
		visited[first.get_instance_id()] = true
		var queue := [first]
		var steps := 0
		while not queue.is_empty() and steps < 2500:
			var cur: Control = queue.pop_front()
			for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
				FocusNav.focus(cur)
				var nxt := FocusNav.move(root_node, side)
				steps += 1
				if nxt != null and not visited.has(nxt.get_instance_id()):
					visited[nxt.get_instance_id()] = true
					queue.append(nxt)
	var unreachable := 0
	var unreach_names: Array[String] = []
	for b in all_buttons:
		if not visited.has(b.get_instance_id()):
			unreachable += 1
			if unreach_names.size() < 5:
				unreach_names.append(str(b.text if "text" in b and str(b.text) != "" else b.name))
	closer.call()
	await process_frame
	farm.binds.set_device("keyboard")
	_log("[%s][手柄] 按钮=%d 可聚焦=%d 走到=%d 走不到=%d" % [screen, all_buttons.size(), focusables.size(), visited.size(), unreachable])
	if unreachable > 0:
		_issue(screen, "手柄", "%d 个可见按钮走不到: %s" % [unreachable, ", ".join(unreach_names)])


func _active_root() -> Control:
	if is_instance_valid(farm.insect_detail): return farm.insect_detail
	if is_instance_valid(farm.modal): return farm.modal
	if is_instance_valid(farm.insect_box_view): return farm.insect_box_view
	if is_instance_valid(farm.story_view): return farm.story_view
	if is_instance_valid(farm.battle_canvas): return farm.battle_canvas
	if is_instance_valid(farm.fishing_canvas): return farm.fishing_canvas
	if is_instance_valid(farm.title_view): return farm.title_view
	return null


# ---------------------------------------------------------------- 各界面检查
func _check_start_and_title() -> void:
	await _check_font_scaling_and_overflow("选人物", func(): farm.show_choose_hero(), func(): farm._close_modal())
	await _check_gamepad_reach("选人物", func(): farm.show_choose_hero(), func(): farm._close_modal())
	await _check_font_scaling_and_overflow("建人物", func(): farm.show_create_character(), func(): farm._close_modal())
	await _check_gamepad_reach("建人物", func(): farm.show_create_character(), func(): farm._close_modal())


func _check_notebook_pages() -> void:
	for p in Notebook.PAGES:
		var page_id := str(p[0])
		var title := "手账-%s" % str(p[1])
		await _check_font_scaling_and_overflow(title, func(): farm.show_menu(page_id), func(): farm._close_modal())
		await _check_gamepad_reach(title, func(): farm.show_menu(page_id), func(): farm._close_modal())
	# 设置页七栏
	for tab in ["display", "sound", "keys", "pad", "access", "other", "help"]:
		var tname := "设置-%s" % tab
		await _check_font_scaling_and_overflow(tname, func():
			farm.show_menu("settings")
			farm._book_pick("settings", tab),
			func(): farm._close_modal())
		await _check_gamepad_reach(tname, func():
			farm.show_menu("settings")
			farm._book_pick("settings", tab),
			func(): farm._close_modal())


func _check_shop_and_shipping() -> void:
	await _check_font_scaling_and_overflow("商店", func():
		farm.show_shop("mira_grocery")
		farm.finish_rows(),
		func(): farm._close_modal())
	await _check_gamepad_reach("商店", func():
		farm.show_shop("mira_grocery")
		farm.finish_rows(),
		func(): farm._close_modal())
	await _check_font_scaling_and_overflow("出货箱", func():
		farm.show_shipping()
		farm.finish_rows(),
		func(): farm._close_modal())
	await _check_gamepad_reach("出货箱", func():
		farm.show_shipping()
		farm.finish_rows(),
		func(): farm._close_modal())


func _check_dialogue_and_story() -> void:
	await _check_font_scaling_and_overflow("对话框", func():
		farm._new_modal("测试村民", "这是一段测试对话，用来检查对话字号在特大号时是否正常放大、是否超出边框。", "dialogue", func(): farm._close_modal())
		farm._dialogue_choice(farm._button("选项一", func(): pass)),
		func(): farm._close_modal(), true)
	await _check_gamepad_reach("对话框", func():
		farm._new_modal("测试村民", "这是一段测试对话。", "dialogue", func(): farm._close_modal())
		farm._dialogue_choice(farm._button("选项一", func(): pass)),
		func(): farm._close_modal())


func _check_insect_box_and_detail() -> void:
	var ensure_bug := func():
		if not farm.state.get("insects", []).any(func(b): return str(b.get("id", "")) == "qa_bug_1"):
			var Life = farm.session.InsectLife
			var ant_id: String = Life.Catalog.species_id("蚂蚁")
			var bug: Dictionary = Life.generated("qa_bug_1", ant_id, "qa_seed_1")
			bug.merge({"id": "qa_bug_1", "name": "蚂蚁", "fed_today": false, "skill_names": ["冲撞"], "in_bag": true, "mark_names": [], "box_id": "home:1,1", "box_fit": true, "stats": {"血量": 100, "攻击": 20, "防御": 15, "耐久": 15, "速度": 15, "敏捷": 15}, "nourish": {}}, true)
			farm.state["insects"] = [bug]
	await _check_font_scaling_and_overflow("虫箱内部", func(): farm.show_insect_box("home:1,1"), func():
		if is_instance_valid(farm.insect_box_view): farm.insect_box_view._close())
	await _check_gamepad_reach("虫箱内部", func(): farm.show_insect_box("home:1,1"), func():
		if is_instance_valid(farm.insect_box_view): farm.insect_box_view._close())
	await _check_font_scaling_and_overflow("虫详情", func():
		ensure_bug.call()
		farm.show_insect_detail("qa_bug_1"), func():
		InsectDetail.close(farm))
	await _check_gamepad_reach("虫详情", func():
		ensure_bug.call()
		farm.show_insect_detail("qa_bug_1"), func():
		InsectDetail.close(farm))


func _check_fishing() -> void:
	farm.settings.set_value("color_mode", "red_green")
	farm.fishing_scene_kind = "pond"
	farm._open_fishing_overlay()
	await process_frame
	var fc = farm.fishing_canvas
	if fc != null:
		_log("[钓鱼] safe_color=%s danger_color=%s calm=%s" % [str(fc.safe_color), str(fc.danger_color), str(fc.calm)])
		if fc.safe_color != farm.settings.good_color():
			_issue("钓鱼", "色弱", "safe_color 未同步为色弱安全色")
	if is_instance_valid(farm.fishing_overlay):
		farm.fishing_overlay.queue_free()
		farm.fishing_overlay = null
		farm.fishing_canvas = null
	farm.settings.set_value("color_mode", "normal")
	await process_frame


func _check_battle() -> void:
	var b := BattleShow.new()
	b.size = Vector2(1280, 720)
	root.add_child(b)
	await process_frame
	var f1 := _snapshot_fonts(b)
	farm.settings.set_value("ui_font", 1.3)
	b.ui_font_scale = float(farm.settings.get_value("ui_font"))
	b._refresh_buttons()
	var f2 := _snapshot_fonts(b)
	var scaled := 0
	for i in mini(f1.size(), f2.size()):
		if f2[i].size > f1[i].size: scaled += 1
	_log("[斗虫] 按钮缩放=%d/%d" % [scaled, f1.size()])
	if not f1.is_empty() and scaled == 0:
		_issue("斗虫", "大字号", "BattleShow 按钮字号硬编码未随 ui_font 放大")
	farm.settings.set_value("ui_font", 1.0)
	b.queue_free()
	await process_frame


func _check_other_modals() -> void:
	await _check_font_scaling_and_overflow("确认框", func(): farm._confirm("确认标题", "确认说明文本", func(): pass, func(): farm._close_modal()), func(): farm._close_modal())
	await _check_gamepad_reach("确认框", func(): farm._confirm("确认标题", "确认说明文本", func(): pass, func(): farm._close_modal()), func(): farm._close_modal())
	await _check_font_scaling_and_overflow("储物箱", func(): farm.show_home_storage(), func(): farm._close_modal())
	await _check_gamepad_reach("储物箱", func(): farm.show_home_storage(), func(): farm._close_modal())
	await _check_font_scaling_and_overflow("料理台", func(): farm.show_cooking(), func(): farm._close_modal())
	await _check_gamepad_reach("料理台", func(): farm.show_cooking(), func(): farm._close_modal())
	await _check_font_scaling_and_overflow("博物馆", func(): MuseumView.show_desk(farm), func(): farm._close_modal())
	await _check_gamepad_reach("博物馆", func(): MuseumView.show_desk(farm), func(): farm._close_modal())
	await _check_font_scaling_and_overflow("委托板", func(): BoardView.show_board_journal(farm), func(): farm._close_modal())
	await _check_gamepad_reach("委托板", func(): BoardView.show_board_journal(farm), func(): farm._close_modal())


func _check_colorblind_details() -> void:
	farm.settings.set_value("color_mode", "red_green")
	farm.show_menu("bag")
	await process_frame
	# 1. 品质星
	var has_quality_mark := false
	for node in farm.modal.find_children("*", "Label", true, false):
		if str(node.name).begins_with("QualityMark_"):
			has_quality_mark = true
			break
	farm._close_modal()
	await process_frame
	if not has_quality_mark:
		_issue("品质星", "色弱", "色弱模式下快捷栏/背包/储物箱的品质星仅靠银/金/紫颜色区分，无额外形状或数字标记")
	# 2. HUD 血条
	_log("[色弱] marks_bad=%s good=%s bad=%s" % [str(farm.settings.marks_bad()), str(farm.settings.good_color()), str(farm.settings.bad_color())])
	# 3. 斗虫血条 BattlePlate.hp_color
	var normal_hp := BattlePlate.hp_color(0.8, false, "normal")
	var cb_hp := BattlePlate.hp_color(0.8, false, "red_green")
	_log("[斗虫血条] 标准高血=%s 色弱高血=%s" % [str(normal_hp), str(cb_hp)])
	if cb_hp == normal_hp:
		_issue("斗虫血条", "色弱", "BattlePlate.hp_color 未接入色弱模式配色")
	farm.settings.set_value("color_mode", "normal")


func _check_reduce_motion_details() -> void:
	farm.set_option("reduce_motion", true)
	if not UiMotion.reduced:
		_issue("全局", "减少动态", "UiMotion.reduced 未随 reduce_motion 同步为 true")
	# 对话打字机
	var lbl := Label.new()
	lbl.text = "测试打字机"
	farm.add_child(lbl)
	var tw = farm._type_out(lbl)
	if tw != null:
		_issue("对话框", "减少动态", "_type_out 在 reduce_motion=true 时仍返回 Tween")
	lbl.queue_free()
	# 虫箱与虫详情：检查是否有 reduce_motion 检查
	farm.show_insect_box("home:1,1")
	await process_frame
	if is_instance_valid(farm.insect_box_view):
		var box_pos_before := {}
		for id in farm.insect_box_view.bugs:
			box_pos_before[id] = farm.insect_box_view.bugs[id].pos
		farm.insect_box_view._process(0.5)
		var moved := false
		for id in farm.insect_box_view.bugs:
			if farm.insect_box_view.bugs[id].pos != box_pos_before[id]:
				moved = true
		if moved:
			_issue("虫箱内部", "减少动态", "reduce_motion=true 时虫箱内虫子仍在移动")
		farm.insect_box_view._close()
	await process_frame
	farm.set_option("reduce_motion", false)
	_log("[减少动态] 基础检查完成")
