extends SceneTree
## 系统检查·旧档能不能读（2026-11-15 全面检查）：把给的存档先复制到 user://qa_old_saves/（读档升级会在存档旁边写备份，不碰原件），
## 用现在的代码读，读成了再睡一觉、存一次、读回对比。
## 用法：Godot_console --headless --path . -s res://tools/qa/system_audit/load_old_saves.gd -- <列表文件，每行一个存档的绝对路径>
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Inventory = preload("res://core/inventory_ledger.gd")


func _initialize() -> void:
	var list_path := str(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else ""
	var dir := ProjectSettings.globalize_path("user://qa_old_saves/")
	DirAccess.make_dir_recursive_absolute(dir)
	var text := FileAccess.get_file_as_string(list_path).strip_edges()
	var i := 0
	for raw in text.split("\n"):
		var src := raw.strip_edges().trim_prefix("﻿")
		if src == "": continue
		i += 1
		var dst := dir.path_join("old_%d.json" % i)
		DirAccess.copy_absolute(src, dst)
		var env = JSON.parse_string(FileAccess.get_file_as_string(dst))
		var ver = env.get("version", "?") if env is Dictionary else "?"
		var s = Session.new()
		s.configure_map("clear_farm")
		s.autosave_path = "user://qa_old_saves/auto_%d.json" % i
		var t0 := Time.get_ticks_msec()
		var r: Dictionary = s.load_game(dst)
		var ms := Time.get_ticks_msec() - t0
		var line := "【旧档】%s 版本 %s 读档 %s（%d 毫秒）" % [src.get_file(), str(ver), "成功" if r.get("ok", false) else "失败：" + str(r.get("error", r)).substr(0, 200), ms]
		if r.get("ok", false):
			var v: Dictionary = s.view()
			line += " 第%d天 钱%d 体力%s/%s" % [int(v.day), int(v.money), v.stamina, v.max_stamina]
			s._area = "farm"
			s.set_player_position(Map.SPAWN)
			var sl: Dictionary = s.command("sleep")
			line += " 睡觉 %s" % ("成功" if sl.get("ok", false) else "失败：" + str(sl.get("error", "")))
			var back := "user://qa_old_saves/back_%d.json" % i
			var sv: Dictionary = s.save_game(back)
			var t = Session.new()
			t.configure_map("clear_farm")
			var l2: Dictionary = t.load_game(back)
			var same: bool = l2.get("ok", false) and Inventory._canonical(JSON.parse_string(t.ledger.to_json())) == Inventory._canonical(JSON.parse_string(s.ledger.to_json()))
			line += " 再存再读 %s 一致 %s" % [str(sv.get("ok", false)), str(same)]
		print(line)
	quit(0)
