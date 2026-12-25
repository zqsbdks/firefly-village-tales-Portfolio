extends SceneTree
## 系统检查截图（2026-11-15 全面检查·系统）：开新档，按真游戏界面截几张系统相关的画面，给检查报告当证据。
## 用法（要窗口，不能 headless）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/qa/system_audit/capture_systems.gd -- out=res://reports/qa_20261115/系统/
## 截的是：开局农场、背包页、合成页、技能页、杂货店货架、出货箱、铁匠铺、渔具摊、村民节日前一天……（店铺窗口直接调界面打开，不走路过去）。

var farm
var args := {"out": "res://reports/qa_20261115/系统/"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	root.size = Vector2i(1600, 900)
	call_deferred("_start")


func _frames(n: int) -> void:
	for i in n:
		farm._process(0.05)
		await process_frame


func shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(str(args.out).path_join(name + ".png"))
	img.save_png(path)
	print("截图 ", path)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://qa_capture_systems/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://qa_capture_systems/"))
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	print("开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	await shot("01_开局农场")
	for page in ["bag", "craft", "skills", "codex", "achievements"]:
		farm.show_menu(page)
		await shot("02_菜单_" + page)
		farm._close_modal()
	# 推到 10:30，几家店都开着
	farm.session.advance_time(600.0, false)
	farm._sync_view()
	for sid in ["mira_grocery", "laotie_blacksmith", "laozhou_fishing", "azhu_workshop", "suhe_ranch", "ahu_insect_shop", "shrine", "hanai_restaurant"]:
		farm.show_shop(sid)
		await _frames(2)
		farm.finish_rows()
		await shot("03_店_" + sid)
		farm._close_modal()
	farm.show_shipping()
	await _frames(2)
	farm.finish_rows()
	await shot("04_出货箱")
	farm._close_modal()
	print("截图完成")
	quit()
