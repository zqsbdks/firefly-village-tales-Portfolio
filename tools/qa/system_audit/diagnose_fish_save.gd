extends SceneTree
## 系统检查·诊断“读档失败 fishing_history_mismatch”（2026-11-15 全面检查）：照会话 _valid_fishing_links 逐条核对，
## 打印第一条对不上的是哪条命令、哪一项。只读存档，不改游戏代码。
## 用法：Godot_console --headless --path . -s res://tools/qa/system_audit/diagnose_fish_save.gd -- <存档绝对路径>
const Session = preload("res://runtime/game_session.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Ledger = preload("res://core/inventory_ledger.gd")


func _initialize() -> void:
	var path := str(OS.get_cmdline_user_args()[0])
	var env = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(env.payload)
	var s: Dictionary = payload.state.domains.game
	var identity: String = str(payload.config.get("save_id", ""))
	print("存档身份 ", identity, " 顶层键 ", payload.keys(), " state 键 ", payload.state.keys())
	var state = s.fishing_state
	print("policy_start_seq ", state.policy_start_seq, " last_binding ", state.last_binding)
	var n := 0
	for op in s.commands:
		var seq := int(str(op).substr(4))
		var result: Dictionary = s.commands[op].result.duplicate(true)
		result.erase("achievements")
		var action = result.get("action", "")
		if not action is String: continue
		if action == "fish_start" and seq >= int(state.policy_start_seq):
			n += 1
			# 会话 _valid_fishing_links 要求抛竿结果恰好 4 个键（game_session.gd 10768 行一带）；升级加体力上限的那条命令会多带 stamina_cap
			if result.size() != 4: print("【对不上】%s fish_start 结果有 %d 个键（要 4 个）：%s" % [op, result.size(), str(result.keys())])
		if action == "fish_free_slot" and result.size() != 3: print("【对不上】%s fish_free_slot 结果有 %d 个键（要 3 个）：%s" % [op, result.size(), str(result.keys())])
		if action == "fish_start" and seq >= int(state.policy_start_seq):
			var context = result.start_context
			var ok_ctx := FarmFishing.validate_context(context, identity, seq)
			var ok_pol := FarmFishing.context_policy_matches(context, state)
			var ok_pres := Ledger._encode(result.fishing_context) == Ledger._encode(FarmFishing.presentation(context, false))
			if not (ok_ctx and ok_pol and ok_pres):
				print("【对不上】%s fish_start validate_context=%s policy=%s presentation=%s bite=%s gear=%s" % [op, ok_ctx, ok_pol, ok_pres, str(context.get("bite")), str(context.get("gear"))])
				if not ok_ctx: _diff_context(context, identity, seq)
		if result.has("catch_context") and seq >= int(state.policy_start_seq):
			var sp: Dictionary = FarmFishing.result_species(result, seq, state, identity)
			if not sp.get("ok", false): print("【对不上】%s %s result_species %s" % [op, action, str(sp)])
	print("核对了 %d 次抛竿" % n)
	# 后半段：收获件数、最后一竿和 last_fish / state.last / last_binding
	var host = Session.new()
	host.configure_map("clear_farm")
	var latest_seq := 0
	var latest := {}
	var day := int(s.clock.day) if s.has("clock") and s.clock is Dictionary and s.clock.has("day") else 9999
	for op in s.commands:
		var seq := int(str(op).substr(4))
		var result: Dictionary = s.commands[op].result.duplicate(true)
		result.erase("achievements")
		var action = result.get("action", "")
		if not action is String: continue
		if result.has("fishing_context") and action != "fish_start": print("【对不上】%s %s 带 fishing_context" % [op, action])
		if result.has("start_context") and action != "fish_start": print("【对不上】%s %s 带 start_context" % [op, action])
		var terminal: Dictionary = host._fish_terminal_receipt(result)
		if terminal.is_empty() or not host._valid_last_fish(terminal): continue
		if terminal.caught:
			var want: int = FarmFishing.catch_items(result.catch_context, terminal, identity).size()
			var have = result.get("acquisitions")
			if not have is Array or have.size() != want: print("【对不上】%s %s 收获件数 存 %s 应 %d terminal=%s" % [op, action, str(have), want, str(terminal).substr(0, 300)])
		elif result.has("acquisitions"): print("【对不上】%s 没钓上却有 acquisitions" % op)
		if seq > latest_seq:
			latest_seq = seq
			latest = {"terminal": terminal, "context": result.get("catch_context", {}), "op": op, "action": action}
	print("最后一竿 %s（%s）" % [str(latest.get("op")), str(latest.get("action"))])
	if latest_seq > 0:
		if Ledger._encode(latest.terminal) != Ledger._encode(s.last_fish):
			print("【对不上】最后一竿的结果和存档 last_fish 不同")
			for k in latest.terminal:
				if Ledger._encode(latest.terminal[k]) != Ledger._encode(s.last_fish.get(k)): print("   键 %s：命令记录 %s ／ last_fish %s" % [k, str(latest.terminal[k]).substr(0, 300), str(s.last_fish.get(k)).substr(0, 300)])
			for k in s.last_fish:
				if not latest.terminal.has(k): print("   last_fish 多出键 %s = %s" % [k, str(s.last_fish[k]).substr(0, 200)])
		if Ledger._encode(latest.context) != Ledger._encode(state.last): print("【对不上】最后一竿的 catch_context 和 fishing_state.last 不同")
		if int(state.last_binding.finish_seq) != latest_seq: print("【对不上】last_binding.finish_seq=%d，最后一竿 %d" % [int(state.last_binding.finish_seq), latest_seq])
	print("compacted_through ", payload.state.compacted_through)
	# 同一竿：fish_start 的 start_context、结束命令的 catch_context、fishing_state.active/last 要逐字一样
	var by_session := {}
	for c in [state.active, state.last]:
		if c is Dictionary and c.get("origin", "") == "source_farm":
			by_session[c.session_id] = [["state", c]]
			if int(c.cast_context.day) > day: print("【对不上】state 里的竿 cast day %s > 今天 %d" % [str(c.cast_context.day), day])
	for op in s.commands:
		var result: Dictionary = s.commands[op].result
		for key in ["start_context", "catch_context"]:
			if result.has(key) and result[key] is Dictionary and result[key].has("session_id"):
				var sid = result[key].session_id
				if not by_session.has(sid): by_session[sid] = []
				by_session[sid].append([op + "." + key, result[key]])
	for sid in by_session:
		var rows: Array = by_session[sid]
		for i in range(1, rows.size()):
			if Ledger._encode(rows[i][1]) != Ledger._encode(rows[0][1]):
				print("【对不上】竿 %s：%s 和 %s 不一样" % [str(sid).substr(0, 24), rows[0][0], rows[i][0]])
				for k in rows[0][1]:
					if Ledger._encode(rows[0][1][k]) != Ledger._encode(rows[i][1].get(k)): print("   键 %s：%s ／ %s" % [k, str(rows[0][1][k]).substr(0, 300), str(rows[i][1].get(k)).substr(0, 300)])
				for k in rows[i][1]:
					if not rows[0][1].has(k): print("   后者多出键 %s" % k)
	print("今天（存档时钟）", day)
	quit(0)


func _diff_context(value: Dictionary, identity: String, seq: int) -> void:
	var host = value.cast_context.duplicate(true)
	host.day = int(host.day); host.minute = int(host.minute)
	var prepared = FarmFishing.prepare_context(host, identity, seq, value.bait.used, value.get("food_tension", 0.0), int(value.get("rod_level", 0)), int(value.version), value.get("fishing_level", 0), value.get("steady_hand", false), value.has("size_cm"), value.get("big_fish", false), value.get("treasure_seeker", false), value.get("rod_boost", false), value.get("treasure_pool", 1), int(value.get("tuning_version", 1)), value.get("junk_rule", 0), value.get("legend_excluded", []), value.get("gear", {}), value.get("fish_pool", 1), value.get("bite", 1))
	if not prepared.get("ok", false):
		print("   重算失败：", prepared)
		return
	var a: Dictionary = prepared.context
	for k in a:
		if Ledger._encode(a[k]) != Ledger._encode(value.get(k)):
			print("   键 %s：存的 %s ／ 重算 %s" % [k, str(value.get(k)).substr(0, 400), str(a[k]).substr(0, 400)])
	for k in value:
		if not a.has(k): print("   存的多出键 ", k)
