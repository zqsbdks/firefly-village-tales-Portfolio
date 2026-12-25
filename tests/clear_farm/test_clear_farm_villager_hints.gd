extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 村民当面提示（2026-11-13，runtime/villager_hints.gd、game_session.gd 的 _villager_tip）：条件成立、归他说、
## 还没说过，聊天时就说这句提示（hint.json），记进存档 villager_hints，下次不再说。
const Hints = preload("res://runtime/villager_hints.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_hints")


func _run_hints() -> void:
	test_hints()
	test_legends()
	print("Clear farm villager hints: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func tip(s, npc: String) -> String:
	var doc = JSON.parse_string(s.ledger.to_json())
	var st = doc.state.domains[s.NS]
	return s._villager_tip(npc, int(s.view().day), s._domains(st), st)


func test_hints() -> void:
	var s = new_session()
	check(tip(s, "npc.sakaki_reiji") == "" and tip(s, "npc.hamano_shokichi") == "" and tip(s, "npc.morita_tetsuo") == "", "第 1 天没虫：谁都不说提示")
	give_bugs(s, ["金钟儿", "纺织娘", "金钟儿"])
	check(tip(s, "npc.sakaki_reiji") == "bug_tools", "有 3 只虫：榊怜司先说找虫的门路")
	check(tip(s, "npc.tadokoro_sumie") == "", "第 1 天田所澄江不说领宠物")
	until(s, 720)
	if meet(s, "npc.sakaki_reiji"):
		var talk = run(s, "talk", {"npc_id": "npc.sakaki_reiji"})
		var res: Dictionary = talk.get("result", {})
		check(str(res.get("hint", "")) == "bug_tools" and str(res.get("text", "")) == Hints.line("bug_tools"), "和榊怜司聊天，他说找虫门路那句：%s" % str(res.get("text", "")))
		check(tip(s, "npc.sakaki_reiji") == "breeding", "说过的不再说；同种两只，下回说配对")
		var doc = JSON.parse_string(s.ledger.to_json())
		check(doc.state.domains[s.NS].get("villager_hints", {}).has("bug_tools"), "说过的记进存档")
	else:
		check(false, "中午找得到榊怜司")


## 超自然虫的传说（2026-11-13）：修好后山小祠才讲，第一次必讲，捉到了不再讲；村民换虫不出超自然虫。
func test_legends() -> void:
	var s = new_session()
	var doc = JSON.parse_string(s.ledger.to_json())
	var st = doc.state.domains[s.NS]
	var d = s._domains(st)
	check(s._villager_legend("npc.katayama_tatsuo", 1, d, st) == "", "后山小祠没修好：片山辰夫不讲狐狸的事")
	var pv: Dictionary = d.get("progression_view", {}).duplicate(true)
	var regions: Dictionary = pv.get("regions", {}).duplicate(); regions["ruin_11"] = 1; pv["regions"] = regions; d["progression_view"] = pv
	check(s._villager_legend("npc.katayama_tatsuo", 1, d, st) == "legend.fox", "修好以后片山辰夫第一次聊到就讲供豆腐")
	check(s._villager_legend("npc.nomura_momo", 1, d, st) == "legend.kappa" and s._villager_legend("npc.kurokawa_genzo", 1, d, st) == "legend.crystal", "孩子讲河童爱黄瓜、黑川源藏讲水晶")
	for id in Hints.LEGENDS:
		check(Hints.line("legend." + id) != "" and not Hints.line("legend." + id).contains("hint."), "传说 %s 在文本表里" % id)
	check(Hints.legend_for("npc.katayama_tatsuo", ["狐火甲"], {}).is_empty(), "狐火甲捉到了就不再讲")
	check(Hints.legend_for("npc.katayama_tatsuo", [], {"legend.fox": 3}) == ["legend.fox", false], "讲过的之后只是偶尔再提")
	var skip: Array = s.InsectLife.TRADE_SKIP
	var bad := 0
	for week in 300:
		for npc in s.Config.VILLAGER_DUELS:
			var offer = s.InsectLife.trade_offer(s._save_id, str(npc), week, true)
			if not offer.is_empty() and (str(offer.want_name) in skip or str(offer.give_name) in skip): bad += 1
	check(bad == 0, "村民换虫 300 周里不出、不要超自然虫（出了 %d 次）" % bad)
