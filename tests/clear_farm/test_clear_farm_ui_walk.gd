extends SceneTree
## 全界面逐按钮检查回归测试（Q04）
## 复用 tools/qa/ui_walk/ui_walk_core.gd，确保全部界面在鼠标与手柄下无报错、可点击、可关闭、焦点不丢、无漏翻译。

const Core = preload("res://tools/qa/ui_walk/ui_walk_core.gd")


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func():
		push_error("test_clear_farm_ui_walk.gd 超时 300 秒，自动退出")
		quit(1)
		OS.kill(OS.get_process_id())
	)
	call_deferred("_run")


func _run() -> void:
	var runner := Core.new(self, "")
	var summary: Dictionary = await runner.run_all("")
	runner = null
	var farm := preload("res://ui/clear_farm/farm.gd").new()
	var loc := preload("res://runtime/localization.gd")
	var original := loc.language
	for lang in ["zh", "en", "ja"]:
		loc.set_language(lang)
		for code in ["invalid_plot", "invalid_pet", "unknown_insect"]:
			summary.checks += 1
			var message: String = farm._error_text(code)
			if message == loc.t("errors.fallback") or not loc.translated("err."+code, lang) or message != loc.t("err."+code):
				printerr("FAIL: ", lang, " ", code, " ", message)
				summary.failures += 1
	loc.set_language(original)
	farm.free()
	await process_frame
	for it in summary.issues_small:
		print("SMALL [%s][%s] %s" % [str(it.screen), str(it.category), str(it.detail)])
	for it in summary.issues_gameplay:
		print("GAMEPLAY [%s] %s" % [str(it.screen), str(it.detail)])
	print("Clear farm ui walk: %d checks, %d failures (screens=%d, clicks=%d, pad=%d)" % [
		int(summary.checks), int(summary.failures),
		int(summary.screens), int(summary.button_clicks), int(summary.pad_tests)
	])
	quit(1 if int(summary.failures) > 0 else 0)
