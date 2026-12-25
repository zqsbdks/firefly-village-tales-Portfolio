extends SceneTree
## 全界面逐按钮无头检查脚本（Q04）
## 用法（无头模式）：
##   Godot_console --headless --path . --script res://tools/qa/ui_walk/ui_walk.gd
## 用法（离屏截图模式）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/qa/ui_walk/ui_walk.gd -- --capture

const Core = preload("res://tools/qa/ui_walk/ui_walk_core.gd")

var out_dir := "res://reports/ui_walk_20261118/"
var capture := false
var only_prefix := ""


func _initialize() -> void:
	# 5 分钟超时保护，防止挂住
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func():
		push_error("ui_walk.gd 超时 300 秒，自动退出")
		quit(1)
		OS.kill(OS.get_process_id())
	)
	for a in OS.get_cmdline_user_args():
		if a == "--capture":
			capture = true
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only_prefix = a.substr(7)
	if not out_dir.ends_with("/"):
		out_dir += "/"
	call_deferred("_run")


func _run() -> void:
	var runner := Core.new(self, out_dir if capture else "")
	var summary: Dictionary = await runner.run_all(only_prefix)
	runner = null
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f := FileAccess.open(ProjectSettings.globalize_path(out_dir + "walk_result.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary, "\t"))
	print("UI walk: %d screens, %d button_clicks, %d pad_tests, %d checks, %d failures, %d small_issues, %d gameplay_notes" % [
		int(summary.screens), int(summary.button_clicks), int(summary.pad_tests),
		int(summary.checks), int(summary.failures),
		summary.issues_small.size(), summary.issues_gameplay.size()
	])
	quit(1 if int(summary.failures) > 0 else 0)
