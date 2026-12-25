extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 验收会话（2026-11-20）：在主线（融合第 4 轮规则）上做一份旧档：已修本殿、一只第 4 轮融合虫（独角仙“小黑”× 锹形虫）。
## 用法：--headless --script res://tools/qa/fusion5/make_old_save.gd -- <存档路径>

func _run_all() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var s = new_session()
	prepare_hall(s)
	var pair := prepare_parents(s)
	goto(s, "temple_honden", ALTAR)
	var preview: Dictionary = s.fusion_preview(pair[0], pair[1])
	check(preview.ok, "预览")
	var done = run(s, "insect_fuse", {"plot_id":"","insect_a":pair[0],"insect_b":pair[1],"skills":[preview.skills[0]],"passive":preview.passives.keys()[0],"seed":preview.plan.seed})
	check(done.ok, "第 4 轮融合")
	check(s.save_game(path).ok, "写旧档")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(path).ok, "主线自己能读这份旧档")
	print("OLD fused=%s 失败=%d" % [done.result.insect_id, failures])
	quit(1 if failures else 0)
