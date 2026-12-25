extends SceneTree
## 存档损坏恢复界面端到端测试（M3-07）：
## 坏档 → 读档页显示可恢复 → 弹出手账风恢复界面并写本地诊断记录 → 选备份预览 → 确认恢复 → 读进游戏；
## 同时验证不支持版本不弹恢复界面、三语切换无缺键。
const Map = preload("res://runtime/clear_farm_map.gd")
const Guard = preload("res://runtime/save_guard.gd")
const Loc = preload("res://runtime/localization.gd")
const StartBook = preload("res://ui/clear_farm/start_book.gd")

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _sleep_day(farm) -> void:
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	var res: Dictionary = farm.session.command("sleep")
	check(res.get("ok", false), "sleep command saves day")


func _run_all() -> void:
	var root_dir := "user://clear_farm_v18/save_recovery_ui_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_dir))
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = root_dir
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	Loc.missing.clear()

	# 1. 开新档并连续睡 3 晚，产生 farm_1.json 与两份日结备份（day_1 = 第 3 天，day_2 = 第 2 天）
	farm.show_choose_hero()
	farm._pick_gender("female")
	farm.show_create_character()
	farm.create_name_edit.text = "小满"
	farm.create_farm_edit.text = "星野农场"
	farm._confirm_create()
	check(farm.started, "new game started")
	for i in 400:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion(): break
		farm.story_view.advance()
	await process_frame

	var save_path: String = farm.current_save
	_sleep_day(farm)  # 存第 2 天
	_sleep_day(farm)  # 存第 3 天（备份第 2 天 -> day_1）
	_sleep_day(farm)  # 存第 4 天（备份第 3 天 -> day_1，第 2 天 -> day_2）
	farm._return_to_title()
	check(not farm.started, "returned to title")

	# 2. 破坏原存档（截断一半模拟写坏/损坏）
	var original_text := FileAccess.get_file_as_string(save_path)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(original_text.left(original_text.length() / 2))
	f.close()

	# 3. 读档页列出坏档并显示恢复按钮
	farm.show_load_menu()
	check(farm.modal_kind == "load", "load menu opened")
	var recover_btn: Button = farm.modal.find_child("save_recover", true, false)
	check(recover_btn != null, "load menu offers recover button for damaged save with backups")

	# 4. 尝试读坏档 → 自动弹出手账风恢复界面 + 写入本地诊断记录
	var load_res: Dictionary = farm._load_save(save_path)
	check(not load_res.get("ok", true), "loading damaged save fails")
	check(farm.modal_kind == "recovery", "damaged save opens recovery UI: " + str(farm.modal_kind))
	var cards: Node = farm.modal.find_child("recovery_cards", true, false)
	check(cards != null and cards.get_child_count() == 2, "recovery UI lists 2 backups")
	var diags: Array = Guard.read_diagnostics(save_path)
	check(diags.size() >= 1 and str(diags[-1].get("event", "")) == "load_failed" and str(diags[-1].get("status", "")) == "damaged",
		"local diagnostic record written for load failure: " + str(diags))

	# 5. 选中第 2 份备份（day_2，第 2 天）并预览、点击恢复 → 弹出确认框
	var day2_btn: Button = farm.modal.find_child("backup_day_2", true, false)
	check(day2_btn != null, "backup_day_2 card exists")
	if day2_btn != null: day2_btn.pressed.emit()
	check(StartBook.recovery_pick.ends_with("day_2.json"), "selecting backup_day_2 updates recovery_pick")
	check(farm.modal.find_child("recovery_figure", true, false) != null, "recovery detail shows hero preview")
	var restore_btn: Button = farm.modal.find_child("recovery_restore", true, false)
	check(restore_btn != null and not restore_btn.disabled, "restore button is enabled")
	if restore_btn != null: restore_btn.pressed.emit()
	check(farm.modal_kind == "confirm", "clicking restore opens confirmation dialog")
	check("第 1 年 春 2 日" in str(farm.modal_text.text), "confirmation dialog states backup date: " + str(farm.modal_text.text))

	# 6. 确认恢复 → 读进游戏，损坏原档留底，原档替换，诊断记录追加成功记录
	var yes_btn: Button = farm.modal.find_child("ConfirmYes", true, false)
	check(yes_btn != null, "confirm dialog has ConfirmYes button")
	if yes_btn != null: yes_btn.pressed.emit()
	check(farm.started and farm.modal == null, "recovery loads into the game and closes modal")
	check(farm.current_save == save_path and farm.session.autosave_path == save_path, "autosave_path points back to original save")
	var current_day := int(JSON.parse_string(str(farm.session.ledger.domain_snapshot(farm.session.NS).clock)).state.day)
	check(current_day == 2, "restored game is on backup day 2, got: %d" % current_day)
	check(Guard.inspect(save_path, Guard.SUPPORTED_CLEAR_VERSIONS, "clear_farm", [farm.session._save_fingerprint()] + farm.session.PRIOR_CLEAR_FINGERPRINTS).status == "ok",
		"replaced original save is now healthy")
	var diags_after: Array = Guard.read_diagnostics(save_path)
	check(diags_after.size() >= 2 and str(diags_after[-1].get("event", "")) == "recovery_succeeded",
		"local diagnostic record logs recovery_succeeded: " + str(diags_after))

	# 7. 不支持版本（v17）不弹恢复界面
	var env = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	env.version = Guard.CLEAR_SAVE_VERSION - 1
	var old_path := root_dir + "farm_99.json"
	var of := FileAccess.open(old_path, FileAccess.WRITE)
	of.store_string(JSON.stringify(env))
	of.close()
	farm._return_to_title()
	var old_res: Dictionary = farm._load_save(old_path)
	check(not old_res.get("ok", true) and farm.modal_kind == "load", "unsupported version stays on load menu and does not open recovery UI")

	# 8. 三语切换恢复界面无缺键
	for lang in ["zh", "en", "ja"]:
		Loc.set_language(lang)
		farm.show_save_recovery(save_path, {}, false)
		check(farm.modal_kind == "recovery", "recovery UI opens in language: " + lang)
	Loc.set_language("zh")
	check(Loc.missing.is_empty(), "no missing localization keys in recovery UI: " + str(Loc.missing.keys()))

	# 清理临时文件
	farm.queue_free()
	await process_frame
	Guard.remove_backups(save_path)
	for rel: String in ["farm_1.json", "farm_1.json.tmp", "farm_99.json", "settings.cfg", "diagnostics/save_diagnostics.jsonl"]:
		var p: String = root_dir + rel
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for d: String in ["diagnostics", "backups", ""]:
		var dp: String = root_dir + d
		if DirAccess.dir_exists_absolute(dp): DirAccess.remove_absolute(ProjectSettings.globalize_path(dp))

	print("Clear farm save recovery UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
