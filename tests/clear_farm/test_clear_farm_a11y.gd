extends SceneTree
## 无障碍逐页核实补充回归（2026-11-18）：
## 覆盖本次补齐的日历/地图/虫详情/斗虫大字号、色弱品质星数字标记与斗虫血条配色、
## 虫箱减少动态静止、虫箱/虫详情手柄焦点导航。
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const BattlePlate = preload("res://ui/battle/battle_plate.gd")
const BattleShow = preload("res://ui/battle/battle_show.gd")
const InsectDetail = preload("res://ui/clear_farm/insect_detail.gd")

var checks := 0
var failures := 0
var farm
var test_root := "user://clear_farm_v18/a11y_test_%d/" % OS.get_process_id()


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error(label)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	call_deferred("_run_all")


func _pad(button: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		farm._input(ev)
	await process_frame
	await process_frame


func _setup_farm() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = test_root
	root.size = Vector2i(1280, 720)
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game("", {"name": "测试", "gender": "male", "farm": ""})
	await process_frame
	for i in 400:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion():
			break
		farm.story_view.advance()
	await process_frame
	farm._close_modal()
	var doc: Dictionary = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id": "turnip", "quantity": 2, "quality": 2})
	doc.state.slots.append({"id": "insect_jelly", "quantity": 3, "quality": 0})
	var known = farm.session._acquisition().observe(doc.state.domains.game.acquisition_history, ["turnip", "insect_jelly"], [])
	if known.ok:
		doc.state.domains.game.acquisition_history = known.candidate
	var ledger = farm.session._ledger()
	if ledger.load_json(JSON.stringify(doc)).ok:
		farm.session.ledger = ledger
	farm._sync_view()


func _seed_bug() -> void:
	var Life = farm.session.InsectLife
	var ant_id: String = Life.Catalog.species_id("蚂蚁")
	var bug: Dictionary = Life.generated("a11y_bug", ant_id, "a11y_seed")
	bug.merge({
		"id": "a11y_bug", "name": "蚂蚁", "fed_today": false, "skill_names": ["冲撞"],
		"in_bag": true, "mark_names": [], "box_id": "home:1,1", "box_fit": true,
		"stats": {"血量": 100, "攻击": 20, "防御": 15, "耐久": 15, "速度": 15, "敏捷": 15}, "nourish": {}
	}, true)
	farm.state["insects"] = [bug]
	farm.state["insect_boxes"] = [{"id": "home:1,1", "kind": "sand", "tier": "s", "area": "home", "capacity": 8, "insect_ids": ["a11y_bug"]}]
	farm.state["insect_cage"] = {"kind": "small", "capacity": 8, "count": 0, "porch": 0, "insects": []}


func _run_all() -> void:
	await _setup_farm()
	await _test_font_scaling()
	await _test_colorblind()
	await _test_reduce_motion()
	await _test_gamepad_overlays()
	farm.queue_free()
	await process_frame
	print("Clear farm a11y: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_font_scaling() -> void:
	# 日历 & 地图按钮随 ui_font 放大
	farm.settings.set_value("ui_font", 1.0)
	farm.show_menu("calendar")
	await process_frame
	var d1_base: int = farm.modal.find_child("day_1", true, false).get_theme_font_size("font_size")
	farm._close_modal()
	farm.settings.set_value("ui_font", 1.3)
	farm.show_menu("calendar")
	await process_frame
	var d1_big: int = farm.modal.find_child("day_1", true, false).get_theme_font_size("font_size")
	check(d1_big > d1_base, "日历日期按钮随 ui_font 放大 (%d -> %d)" % [d1_base, d1_big])
	farm._close_modal()

	# 斗虫按钮随 ui_font_scale 放大
	var b := BattleShow.new()
	b.size = Vector2(1280, 720)
	root.add_child(b)
	await process_frame
	var base_fs: int = b._buttons.continue.get_theme_font_size("font_size")
	b.ui_font_scale = 1.3
	b._refresh_buttons()
	var big_fs: int = b._buttons.continue.get_theme_font_size("font_size")
	check(big_fs > base_fs, "斗虫按钮随 ui_font_scale 放大 (%d -> %d)" % [base_fs, big_fs])
	b.queue_free()
	await process_frame

	# 虫详情按钮随 ui_font 放大
	_seed_bug()
	farm.settings.set_value("ui_font", 1.0)
	farm.show_insect_detail("a11y_bug")
	await process_frame
	var act1 := farm.insect_detail.find_child("detail_practice", true, false) as Button
	var act1_fs := act1.get_theme_font_size("font_size") if act1 != null else 0
	InsectDetail.close(farm)
	await process_frame
	farm.settings.set_value("ui_font", 1.3)
	farm.show_insect_detail("a11y_bug")
	await process_frame
	var act2 := farm.insect_detail.find_child("detail_practice", true, false) as Button
	var act2_fs := act2.get_theme_font_size("font_size") if act2 != null else 0
	check(act2_fs > act1_fs, "虫详情底部操作按钮随 ui_font 放大 (%d -> %d)" % [act1_fs, act2_fs])
	InsectDetail.close(farm)
	await process_frame
	farm.settings.set_value("ui_font", 1.0)


func _test_colorblind() -> void:
	# 品质星：标准模式无数字角标，色弱模式有 QualityMark_2
	var normal_star := UiSkin.quality_node(2, false, farm.font, 10.0)
	check(normal_star != null and normal_star.get_node_or_null("QualityMark_2") == null, "标准模式品质星不叠加数字")
	if normal_star != null: normal_star.queue_free()
	var cb_star := UiSkin.quality_node(2, true, farm.font, 10.0)
	check(cb_star != null and cb_star.get_node_or_null("QualityMark_2") != null, "色弱模式品质星叠加数字角标 2")
	if cb_star != null: cb_star.queue_free()

	farm.settings.set_value("color_mode", "red_green")
	farm.show_menu("bag")
	await process_frame
	check(farm.modal.find_child("QualityMark_2", true, false) != null, "背包界面色弱模式下显示品质数字标记")
	farm._close_modal()
	await process_frame
	farm.settings.set_value("color_mode", "normal")

	# 斗虫血条配色
	var hp_norm := BattlePlate.hp_color(0.8, false, "normal")
	var hp_rg := BattlePlate.hp_color(0.8, false, "red_green")
	var hp_by := BattlePlate.hp_color(0.8, false, "blue_yellow")
	check(hp_rg != hp_norm and hp_by != hp_norm and hp_rg != hp_by, "斗虫血条在标准/红绿色弱/蓝黄色弱下使用不同高血配色")


func _test_reduce_motion() -> void:
	farm.set_option("reduce_motion", true)
	check(UiMotion.reduced, "reduce_motion 同步 UiMotion.reduced")
	_seed_bug()
	farm.show_insect_box("home:1,1")
	await process_frame
	var before := {}
	for id in farm.insect_box_view.bugs:
		before[id] = farm.insect_box_view.bugs[id].pos
	farm.insect_box_view._process(0.5)
	var moved := false
	for id in farm.insect_box_view.bugs:
		if farm.insect_box_view.bugs[id].pos != before[id]:
			moved = true
	check(not moved, "reduce_motion=true 时虫箱内虫子保持静止")
	farm.insect_box_view._close()
	await process_frame
	farm.set_option("reduce_motion", false)


func _test_gamepad_overlays() -> void:
	_seed_bug()
	# 虫箱内部手柄导航与关闭
	farm.show_insect_box("home:1,1")
	await process_frame
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var f1 := root.gui_get_focus_owner()
	check(f1 != null and farm.insect_box_view.is_ancestor_of(f1), "虫箱内部按手柄下键焦点落入按钮")
	await _pad(JOY_BUTTON_B)
	check(not is_instance_valid(farm.insect_box_view), "虫箱内部按手柄 B 关闭")

	# 虫详情手柄导航与关闭
	farm.show_insect_detail("a11y_bug")
	await process_frame
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var f2 := root.gui_get_focus_owner()
	check(f2 != null and farm.insect_detail.is_ancestor_of(f2), "虫详情按手柄下键焦点落入按钮")
	await _pad(JOY_BUTTON_B)
	check(not is_instance_valid(farm.insect_detail), "虫详情按手柄 B 关闭")
	farm.binds.set_device("keyboard")
