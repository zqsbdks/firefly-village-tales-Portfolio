extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 验收会话“融合找 bug”（2026-11-20，主线 c4cb6a459）：只找 bug，不评好不好看。窗口模式跑（要截图）：
## --position -6000,-6000 --resolution 1280x720 --fixed-fps 30 --script res://tools/qa/fusion_bugs/hunt.gd -- out=<目录> [part=A,B,C,D,E]
## A 完整流程三轮（同一对：选虫→预览→选招→融合→详情→存档→新会话读档→图鉴→解体，后两轮即“解体后再融同一对”）
## B 三档飞行融合虫打练习赛、斗虫馆、村民斗虫
## C 随机 30 对不同体型组合各融一只、看详情
## D 边界：只有一只 10 级虫、幼虫、远古虫、虫箱塞满后融合与解体
## 本脚本自己的检查只打印“QA 通过/QA 不通过”，不 push_error；控制台里别的 ERROR / SCRIPT ERROR 都是游戏自己报的。
const Loc = preload("res://runtime/localization.gd")
var farm
var out := ""
var parts := "ABCD"
var shot := 0
var bugs_found := []
var qa_n := 0
var qa_bad := 0

func qa(ok: bool, what: String) -> void:
	qa_n += 1
	if not ok: qa_bad += 1; bugs_found.append(what)
	print(("QA 通过 " if ok else "QA 不通过 ") + what)

func hold(n: int) -> void:
	for i in n:
		if is_instance_valid(farm): farm.focused = true; farm._fit_modal_panel()
		await process_frame

func snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	shot += 1
	root.get_texture().get_image().save_png("%s/%03d_%s.png" % [out, shot, tag])

func _run_all() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
		if a.begins_with("part="): parts = a.trim_prefix("part=").replace(",", "")
	DirAccess.make_dir_recursive_absolute(out)
	var s = new_session()
	prepare_hall(s)
	var pair := prepare_parents(s)
	goto(s, "temple_honden", ALTAR)
	var file := temp_root + "/hunt.json"
	s.save_game(file)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = temp_root + "/"
	root.add_child(farm)
	qa(farm._load_save(file).get("ok", false), "读入已修本殿的存档")
	_quiet()
	await hold(20)
	if "A" in parts: await part_a(pair, file)
	if "B" in parts: await part_b()
	if "C" in parts: await part_c()
	if "D" in parts: await part_d()
	var f := FileAccess.open(out + "/结果.txt", FileAccess.WRITE)
	f.store_string("检查 %d 项，不通过 %d 项\n%s" % [qa_n, qa_bad, "\n".join(bugs_found)])
	f.close()
	print("QA 汇总 检查 %d 项，不通过 %d 项" % [qa_n, qa_bad])
	farm.set_process(false)
	var audio = root.get_node_or_null("Audio")
	if audio != null: audio.stop_all()
	await hold(4)
	farm.free()
	await process_frame
	quit(0)

func _quiet() -> void:
	farm.focused = true; farm.guide.enabled = false; farm.insect_look_due = false; farm.key_help_until = 0
	farm._close_modal()

func S():
	return farm.session

## 往当前会话放几只 10 级成虫（只在内存里，赛奖夹具；这类档不能再存读）。
func add_bugs(species: Array, level := 10, start_index := 700) -> Array:
	var s = S()
	var before: Array = s._snapshot().insects.bugs.keys()
	var doc = JSON.parse_string(s.ledger.to_json())
	var st = doc.state.domains[s.NS]
	var dd = s._domains(st)
	for i in species.size():
		if s._dojo_prize_bug(st, dd, "qa_fixture", str(species[i]), 3, int(s.view().day), start_index + i, false).is_empty():
			print("QA 夹具放不进 ", species[i])
	st.insects = dd.insects.snapshot()
	var patched = s._ledger()
	if not patched.load_json(JSON.stringify(doc)).get("ok", false):
		qa(false, "夹具读回失败"); return []
	s.ledger = patched
	var fresh: Array = s._snapshot().insects.bugs.keys().filter(func(id): return not id in before)
	if level != 3:
		patch(s, func(game):
			for id in fresh:
				var bug: Dictionary = game.insects.bugs[id]
				bug.level = level; bug.xp = s.Insects.xp_for_level(level); bug.skills = s.InsectLife.skills_for(bug.species, level)
			, "升级夹具")
	return fresh

func fuse_cmd(a: String, b: String, want_tier := "") -> Dictionary:
	var s = S()
	var got := {}
	for seed_value in range(1, 300):
		var r: Dictionary = s._fusion_pair(s._snapshot(), a, b, seed_value)
		if not r.get("ok", false):
			if seed_value == 1: return {"ok": false, "error": r.get("error", "")}
			continue
		if got.is_empty(): got = r
		if want_tier == "" or r.plan.get("flight_tier", "") == want_tier: got = r; break
	if got.is_empty(): return {"ok": false, "error": "没有方案"}
	var done = s.command("insect_fuse", {"plot_id":"","insect_a":a,"insect_b":b,"skills":[got.skills[0]] if not got.skills.is_empty() else [],"passive":got.passives.keys()[0],"seed":got.plan.seed})
	if not done.get("ok", false): return {"ok": false, "error": done.get("error", "")}
	farm.state = s.view()
	return {"ok": true, "id": done.result.insect_id, "tier": got.plan.get("flight_tier", ""), "plan": got.plan}

func detail_check(uid: String, tag: String) -> void:
	farm._close_modal()
	if is_instance_valid(farm.insect_detail): farm.InsectDetail.close(farm)
	farm.state = S().view()
	farm.show_insect_detail(uid, func(_c): pass)
	await hold(12)
	if not is_instance_valid(farm.insect_detail): qa(false, tag + " 详情打不开"); return
	var stage = farm.insect_detail.get_meta("stage") if farm.insect_detail.has_meta("stage") else null
	var rig = stage.rig if stage != null else null
	qa(rig != null and rig.layout.parts.size() > 2, tag + " 详情装上部件（%d 件）" % (rig.layout.parts.size() if rig != null else 0))
	if rig != null and stage.get("fusion_bounds") != null:
		var bounds: Rect2 = rig.transform * stage.fusion_bounds
		qa(Rect2(Vector2.ZERO, stage.size).grow(1.0).encloses(bounds), tag + " 详情里整只虫在画框内（框 %s，虫 %s）" % [stage.size, bounds])
	for i in 5:
		var row = farm.insect_detail.find_child("Harmony" + str(i), true, false)
		if row == null: qa(false, tag + " 详情缺协调度第 %d 项" % i); break
	await snap(tag)

## ---------- A 完整流程 ----------
func part_a(pair: Array, file: String) -> void:
	for round in 3:
		var tag := "A%d" % (round + 1)
		farm.show_fusion("", true)
		await hold(8)
		qa(farm.modal_kind == "fusion", tag + " 打开融合祭台")
		farm._pick_fusion("a", pair[0]); farm._pick_fusion("b", pair[1])
		await hold(10)
		var pv: Dictionary = farm.fusion.preview
		qa(not pv.is_empty(), tag + " 出预览")
		if pv.is_empty(): return
		farm._toggle_fusion_skill(pv.skills[0])
		farm._pick_fusion_passive(pv.passives.keys().back())
		await hold(8)
		var stage_node = farm.modal.find_child("FusionPreview", true, false)
		var layout: String = S().Ledger._encode(stage_node.rig.layout) if stage_node != null else ""
		await snap(tag + "_预览")
		farm._confirm_fusion()
		await hold(10)
		var fused: Array = S().fusion_roster().filter(func(b): return b.fused)
		qa(fused.size() == 1, tag + " 融合出一只（%d）" % fused.size())
		if fused.size() != 1: return
		var uid: String = fused[0].id
		if farm.modal_kind == "insect_rename": farm._skip_insect_names([uid])
		await hold(10)
		await detail_check(uid, tag + "_详情")
		if is_instance_valid(farm.insect_detail):
			qa(layout == S().Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout), tag + " 预览和详情长相一致")
			for b in farm.insect_detail.find_children("*", "Button", true, false):
				if b.text == Loc.t("ui.fusion.sources") or b.tooltip_text == Loc.t("ui.fusion.sources"): b.pressed.emit()
			await hold(6)
			var src = farm.insect_detail.find_child("FusionSources", true, false)
			qa(src != null and src.visible and src.get_child_count() > 0, tag + " 部件来源展开")
			farm.InsectDetail.close(farm)
		qa(S().save_game(file).ok, tag + " 存档")
		for key in farm._fusion_handles: farm.InsectDetail.InsectRig.memory_layouts.erase(key)
		farm._fusion_handles.clear()
		farm.session = Session.new(); farm.session.configure_map("clear_farm")
		farm.request_load(file)
		await hold(10)
		for b in farm.modal.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (b.text == Loc.t("ui.confirm.yes") or b.tooltip_text == Loc.t("ui.confirm.yes")): b.pressed.emit(); break
		await hold(10)
		qa(farm.current_save == file and S().ledger != null, tag + " 新会话读档")
		_quiet()
		await detail_check(uid, tag + "_读档后详情")
		if is_instance_valid(farm.insect_detail):
			qa(layout == S().Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout), tag + " 读档后长相和预览一致")
			farm.InsectDetail.close(farm)
		farm.show_fusion("", true)
		await hold(4)
		farm._show_fusion_book()
		await hold(8)
		qa(farm.state.fusion_book.size() == 1, tag + " 图鉴一条（%d）" % farm.state.fusion_book.size())
		await snap(tag + "_图鉴")
		farm._ask_unfuse(uid)
		await hold(6)
		var pressed := false
		for b in farm.modal.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (b.text == Loc.t("ui.fusion.split") or b.tooltip_text == Loc.t("ui.fusion.split")): b.pressed.emit(); pressed = true; break
		await hold(8)
		var bugs: Dictionary = S()._snapshot().insects.bugs
		qa(pressed and bugs.has(pair[0]) and bugs.has(pair[1]) and not bugs.has(uid), tag + " 解体拿回两只原虫")
		if bugs.has(pair[0]): qa(int(bugs[pair[0]].level) == 10 and int(bugs[pair[1]].level) == 10, tag + " 原虫仍是 10 级")
		qa(S().save_game(file).ok, tag + " 解体后存档")
		farm._close_modal()

## ---------- B 三档飞行斗虫 ----------
func part_b() -> void:
	var Cat = S().InsectLife.Catalog
	var made := {}
	for p in [["红蜻蜓", "虎甲", "full"], ["蜈蚣", "独角仙", "weak"], ["蜈蚣", "红蜻蜓", "none"]]:
		var ids := add_bugs([Cat.species_id(p[0]), Cat.species_id(p[1])], 10, 720 + made.size() * 2)
		if ids.size() != 2: qa(false, "B 放不进亲本 %s×%s" % [p[0], p[1]]); continue
		var r := fuse_cmd(ids[0], ids[1], p[2])
		qa(r.ok, "B 融合 %s×%s（%s）" % [p[0], p[1], r.get("error", r.get("tier", ""))])
		if r.ok: made[r.tier] = r.id
	print("QA B 三档 ", made)
	for want in ["full", "weak", "none"]: qa(made.has(want), "B 拿到 %s 档融合虫" % want)
	for tier in made:
		await battle("practice", made[tier], tier)
	# 斗虫馆：13:00 后、非周一
	var view: Dictionary = S().view()
	if int(view.get("minute", 360)) < 13 * 60 + 30: S().advance_time(float(13 * 60 + 30 - int(view.minute)), false)
	for tier in made: await battle("dojo", made[tier], tier)
	for tier in made: await battle("duel", made[tier], tier)

func battle(mode: String, uid: String, tier: String) -> void:
	var tag := "B_%s_%s" % [mode, tier]
	farm._close_modal()
	farm.state = S().view()
	var err := ""
	if mode == "practice":
		var r: Dictionary = farm.start_battle(uid)
		if not r.get("ok", false): err = str(r.get("error", "?"))
	else:
		var target := "1"
		if mode == "duel":
			target = ""
			for c in S().view().characters:
				if bool(c.get("available", false)):
					goto(S(), str(c.area), Vector2(c.position[0], c.position[1]) + Vector2(0, 14))
					farm._apply_area()
					var probe: Dictionary = S().command("match_start", {"mode": "duel", "npc_id": str(c.id)})
					if probe.get("ok", false):
						S().command("match_concede", {})
						target = str(c.id); break
			if target == "": err = "没有能切磋的村民"
		if err == "":
			pass
			farm.start_match(mode, target)
			await hold(4)
			if not farm.match_active and farm.battle_id == "": err = "开不起来（%s）" % [farm.message]
	if err != "":
		print("QA 信息 %s 没开打：%s" % [tag, err]); bugs_found.append("（信息）%s 没开打：%s" % [tag, err]); return
	var t0 := Time.get_ticks_msec()
	var dispatched_ours := false
	var shots := 0
	var last_press := 0
	var frames := 0
	while Time.get_ticks_msec() - t0 < 150000:
		farm.focused = true
		await process_frame
		frames += 1
		if farm.battle_id == "match" and not S().match_view().is_empty():
			var mv: Dictionary = S().match_view()
			if uid in mv.get("available", []) and not dispatched_ours:
				farm._dispatch(uid, ""); dispatched_ours = true
			elif not mv.get("available", []).is_empty():
				farm._dispatch(str(mv.available[0]), "")
		if frames - last_press > 15:
			last_press = frames
			farm._battle_nav("interact")
			if is_instance_valid(farm.modal) and farm.modal_kind != "": farm._close_modal()
		if frames % 120 == 60 and shots < 4:
			shots += 1; await snap("%s_%d" % [tag, shots])
		if farm.battle_id == "" and not farm.match_active: break
	var ended: bool = farm.battle_id == "" and not farm.match_active
	qa(ended, "%s 斗虫在 150 秒内正常结束（%d 帧）" % [tag, frames])
	if not ended:
		await snap(tag + "_卡住")
		farm._abandon_battle(); await hold(10)
		if farm.match_active: S().command("match_concede", {}); farm.match_active = false; farm._close_battle()
	farm._close_modal()
	await hold(6)

## ---------- C 随机 30 对 ----------
func part_c() -> void:
	var L = S().InsectLife
	var engine = L.fusion_engine()
	var by_motion := {}
	for id in engine.atlas:
		if L.supernatural(id) or L.metadata(id).get("ancient", false): continue
		var m := str(engine.atlas[id].motion)
		if not by_motion.has(m): by_motion[m] = []
		by_motion[m].append(id)
	var motions: Array = by_motion.keys()
	motions.sort()
	var rng := RandomNumberGenerator.new(); rng.seed = 20261120
	var done := 0
	var tries := 0
	while done < 30 and tries < 80:
		tries += 1
		var m1: String = motions[rng.randi_range(0, motions.size() - 1)]
		var m2: String = motions[rng.randi_range(0, motions.size() - 1)]
		if m1 == m2: continue
		var a: String = by_motion[m1][rng.randi_range(0, by_motion[m1].size() - 1)]
		var b: String = by_motion[m2][rng.randi_range(0, by_motion[m2].size() - 1)]
		var ids := add_bugs([a, b], 10, 800 + done * 2)
		if ids.size() != 2: qa(false, "C 放不进 %s×%s" % [L.metadata(a).name, L.metadata(b).name]); continue
		var r := fuse_cmd(ids[0], ids[1])
		var name := "%s×%s" % [L.metadata(a).name, L.metadata(b).name]
		qa(r.ok, "C%02d %s（%s/%s）融合 %s" % [done + 1, name, m1, m2, r.get("error", r.get("tier", ""))])
		done += 1
		if not r.ok:
			for id in ids: S().command("insect_release", {"insect_id": id})
			continue
		await detail_check(r.id, "C%02d_%s" % [done, name])
		if is_instance_valid(farm.insect_detail): farm.InsectDetail.close(farm)
		var rel: Dictionary = S().command("insect_release", {"insect_id": r.id})
		qa(rel.get("ok", false), "C%02d 放生融合虫 %s" % [done, rel.get("error", "")])

## ---------- D 边界 ----------
func part_d() -> void:
	var s = S()
	var L = s.InsectLife
	# 远古虫当亲本
	var anc := add_bugs([L.ancient_id("巨脉蜻蜓"), L.Catalog.species_id("独角仙")], 10, 900)
	if anc.size() == 2:
		var own: String = L.own_kit(L.ancient_id("巨脉蜻蜓")).unique
		var pr: Dictionary = s._fusion_pair(s._snapshot(), anc[0], anc[1], 7)
		qa(pr.get("ok", false) and not own in pr.get("skills", []), "D 远古虫能当亲本、专属招「%s」不在可选里" % own)
		var r := fuse_cmd(anc[0], anc[1])
		qa(r.ok, "D 远古虫 × 独角仙 融合 %s" % r.get("error", ""))
		if r.ok:
			await detail_check(r.id, "D_远古融合")
			if is_instance_valid(farm.insect_detail): farm.InsectDetail.close(farm)
			qa(not own in s._snapshot().insects.bugs[r.id].skills, "D 融合虫没带专属招")
			var back: Dictionary = s.command("insect_unfuse", {"insect_id": r.id})
			qa(back.get("ok", false), "D 远古融合虫解体 %s" % back.get("error", ""))
	# 幼虫（内存快照）
	var snap_doc: Dictionary = s._snapshot()
	var ids: Array = snap_doc.insects.bugs.keys()
	if ids.size() >= 2:
		snap_doc.insects.bugs[ids[0]].adult = false
		snap_doc.insects.bugs[ids[0]].level = 10
		qa(s._fusion_pair(snap_doc, ids[0], ids[1], 3).get("error", "") == "fusion_needs_max_level", "D 幼虫配对被拒")
	# 只有一只 10 级虫：把其余都放生，留一只
	var keep := ""
	for id in s._snapshot().insects.bugs:
		var bug: Dictionary = s._snapshot().insects.bugs[id]
		if int(bug.level) == 10 and bug.adult and not bug.has("fusion_plan") and keep == "": keep = id
		elif keep != "" or int(bug.level) != 10: s.command("insect_release", {"insect_id": id})
	for id in s._snapshot().insects.bugs:
		if id != keep: s.command("insect_release", {"insect_id": id})
	farm.state = s.view()
	farm.show_fusion("", true)
	await hold(8)
	var texts := []
	for c in farm.modal.find_children("*", "Label", true, false): texts.append(c.text)
	var picks := 0
	for b in farm.modal.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.get_parent() is HFlowContainer: picks += 1
	print("QA D 只剩一只：", s._snapshot().insects.bugs.size(), " 只，界面文字 ", texts)
	await snap("D_只剩一只")
	if picks > 0:
		farm._pick_fusion("a", keep)
		await hold(6)
		await snap("D_只剩一只_选了第一只")
		qa(farm.fusion.preview.is_empty(), "D 只有一只时选完第一只不会出预览")
	farm._close_modal()
	# 虫箱塞满后融合、解体
	var pairs := add_bugs([L.Catalog.species_id("独角仙"), L.Catalog.species_id("锹形虫")], 10, 950)
	var filler: Array = []
	for k in 12:
		var more := add_bugs(range(10).map(func(i): return L.Catalog.species_id("瓢虫")), 3, 1000 + k * 10)
		filler += more
		if more.size() < 10: break
	var where: Dictionary = s._snapshot()
	print("QA D 塞满：虫箱里 %d 只，捕虫笼 %d 只" % [where.insects.bugs.size(), where.get("insect_storage", {}).size()])
	if pairs.size() == 2:
		var r := fuse_cmd(pairs[0], pairs[1])
		qa(r.ok or str(r.get("error", "")) != "", "D 塞满时融合有明确结果（%s）" % r.get("error", "成功"))
		if r.ok:
			var after: Dictionary = s._snapshot()
			var located: bool = after.insects.bugs.has(r.id) or after.get("insect_storage", {}).has(r.id)
			qa(located, "D 塞满时融合虫有地方放")
			var back: Dictionary = s.command("insect_unfuse", {"insect_id": r.id})
			var after2: Dictionary = s._snapshot()
			var got_back := 0
			for id in pairs:
				if after2.insects.bugs.has(id) or after2.get("insect_storage", {}).has(id): got_back += 1
			qa(not back.get("ok", false) or got_back == 2, "D 塞满时解体两只原虫都回来（%s，回来 %d 只）" % [back.get("error", "成功"), got_back])
			qa(s.view() != null, "D 塞满后会话还能读视图")
	farm.state = s.view()
	farm.show_insects()
	await hold(8)
	await snap("D_塞满后虫箱")
	farm._close_modal()
