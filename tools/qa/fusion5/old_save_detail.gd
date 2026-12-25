extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 验收会话（2026-11-20）：在融合第 5 轮分支上读主线做的第 4 轮旧档，看虫详情里的飞行档（只看中文），旧融合虫能开斗；
## 再在同一档里按三档各融合一只，看详情显示，存读后档位不变。临时复制到被测工程 res://tools/qa/fusion5_check/ 用窗口模式跑。
## -- <旧档路径> <截图目录>
const Loc = preload("res://runtime/localization.gd")
var farm
var out := ""
var shot := 0
var lines := []

func note(t: String) -> void:
	lines.append(t); print("CHECK ", t)

func ok(v: bool, t: String) -> void:
	check(v, t); note(("通过 " if v else "不通过 ") + t)

func hold(n: int) -> void:
	for i in n:
		if is_instance_valid(farm): farm.focused = true; farm._fit_modal_panel()
		await process_frame

func detail(uid: String, tag: String) -> String:
	if is_instance_valid(farm.insect_detail): farm.InsectDetail.close(farm)
	farm._close_modal()
	farm.show_insect_detail(uid, func(_c): pass)
	await hold(16)
	var label: Label = farm.insect_detail.find_child("detail_flight", true, false) if is_instance_valid(farm.insect_detail) else null
	await RenderingServer.frame_post_draw
	shot += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shot, tag])
	return label.text if label != null and label.is_visible_in_tree() else "（没有）"

func _run_all() -> void:
	var args := OS.get_cmdline_user_args()
	var file: String = args[0]
	out = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = temp_root + "/"
	root.add_child(farm)
	var loaded: Dictionary = farm._load_save(file)
	ok(loaded.get("ok", false), "第 5 轮读第 4 轮旧档 " + str(loaded).left(160))
	if not loaded.get("ok", false): return finish()
	farm.focused = true; farm.guide.enabled = false; farm.insect_look_due = false; farm.key_help_until = 0
	farm._close_modal()
	await hold(20)
	var s = farm.session
	var old_uid := ""
	var natives := {}
	for id in s._snapshot().insects.bugs:
		var bug: Dictionary = s._snapshot().insects.bugs[id]
		if bug.has("fusion_plan"): old_uid = id
		else: natives[s.InsectLife.metadata(bug.species).name] = id
	ok(old_uid != "", "旧档里的第 4 轮融合虫还在")
	var info: Dictionary = s.fusion_information(old_uid)
	note("旧融合虫 %s，重算飞行档 %s" % [info.get("name", ""), info.get("flight_tier", "缺")])
	var shown := await detail(old_uid, "旧融合虫详情")
	ok(shown in [Loc.t("ui.insect_detail.flight_none"), Loc.t("ui.insect_detail.flight_weak"), Loc.t("ui.insect_detail.flight_full")], "旧融合虫详情显示飞行档「%s」" % shown)
	farm.InsectDetail.close(farm)
	var started: Dictionary = farm.start_battle(old_uid)
	ok(started.get("ok", false), "旧融合虫能开练习斗虫 " + str(started).left(120))
	if started.get("ok", false):
		for i in 30: farm._process(0.05); await process_frame
		farm._abandon_battle()
	farm._close_modal()
	await hold(6)
	# 解体拿回两只原虫，换种子融合，三档能出几档就看几档
	goto(s, "temple_honden", ALTAR)
	var split: Dictionary = s.command("insect_unfuse", {"insect_id":old_uid})
	ok(split.get("ok", false), "第 5 轮里解体旧融合虫 " + str(split.get("error", "")))
	var parents: Array = s._snapshot().insects.bugs.keys()
	ok(parents.size() == 2, "拿回两只原虫")
	var made := {}
	var seen := {}
	for seed_value in range(1, 600):
		var r: Dictionary = s._fusion_pair(s._snapshot(), parents[0], parents[1], seed_value)
		if r.get("ok", false) and not seen.has(r.plan.flight_tier): seen[r.plan.flight_tier] = r
	note("独角仙 × 锹形虫 种子 1～599 能抽到的档：" + str(seen.keys()))
	var n_done := 0
	for tier in seen:
		var hit: Dictionary = seen[tier]
		var done = s.command("insect_fuse", {"plot_id":"","insect_a":parents[0],"insect_b":parents[1],"skills":[hit.skills[0]],"passive":hit.passives.keys()[0],"seed":hit.plan.seed})
		ok(done.get("ok", false), "融合出 %s 档" % tier)
		if not done.get("ok", false): continue
		var uid: String = done.result.insect_id
		var t := await detail(uid, "新融合_%s" % tier)
		ok(t == Loc.t("ui.insect_detail.flight_" + tier), "新融合虫详情飞行档「%s」与收据 %s 一致" % [t, tier])
		n_done += 1
		if n_done < seen.size():
			farm.InsectDetail.close(farm)
			ok(s.command("insect_unfuse", {"insect_id":uid}).get("ok", false), "解体以换下一档")
		else:
			made[uid] = tier
	var path := temp_root + "/fusion5_new.json"
	ok(s.save_game(path).ok, "存档")
	var again = Session.new(); again.configure_map("clear_farm")
	ok(again.load_game(path).ok, "新会话读回")
	for uid in made:
		ok(again.fusion_information(uid).get("flight_tier", "") == made[uid], "读回后飞行档不变 %s" % made[uid])
	finish()

func finish() -> void:
	var f := FileAccess.open(out + "/走查.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines)); f.close()
	print("CHECK 共 %d 项，失败 %d" % [checks, failures])
	if is_instance_valid(farm): farm.set_process(false); farm.free()
	quit(1 if failures else 0)
