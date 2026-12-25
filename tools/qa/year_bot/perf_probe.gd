extends SceneTree
## 越玩越慢排查用的探针（2026-11-10）：读一份自动试玩留下的存档，量会话各环节的耗时和各块数据的大小。
## 只读这份存档，自动存档写到 user://year_bot/perf_probe/，不碰玩家存档。用法：
##   godot --headless --path . --script res://tools/qa/year_bot/perf_probe.gd -- --save <存档.json> --seed "<路线>|<种子>" [--bot-day 1]
## --bot-day 1：再让自动玩家照这条路线玩一天，按命令种类列平均耗时。

const BotSession = preload("res://tools/qa/year_bot/bot_session.gd")
const Player = preload("res://tools/qa/year_bot/bot_player.gd")
const Checks = preload("res://tools/qa/year_bot/bot_checks.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")

var args := {"save": "", "seed": "farming|20261109", "bot-day": "0", "n": "5", "patch": "0"}


func _initialize() -> void:
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		var k := str(raw[i])
		if k.begins_with("--") and i + 1 < raw.size():
			args[k.trim_prefix("--")] = str(raw[i + 1])
			i += 2
		else:
			i += 1
	call_deferred("_run")


func bench(label: String, n: int, f: Callable) -> float:
	var t0 := Time.get_ticks_usec()
	for k in n: f.call()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  %-34s %8.2f ms" % [label, ms])
	return ms


func nodes(v: Variant) -> int:
	var n := 1
	if v is Dictionary:
		for k in v: n += nodes(v[k])
	elif v is Array:
		for x in v: n += nodes(x)
	return n


func _run() -> void:
	var route := str(args.seed).get_slice("|", 0)
	var s = BotSession.new()
	s.bot_seed = str(args.seed)
	s.configure_map("clear_farm")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://year_bot/perf_probe_%d" % OS.get_process_id()))
	s.autosave_path = "user://year_bot/perf_probe_%d/" % OS.get_process_id() + "autosave.json"
	var t0 := Time.get_ticks_msec()
	# --patch 1：旧存档的虫子生态配置指纹换成现在的值再读（第五批存档在第六批代码下升级后这一项对不上）。
	if str(args.patch) == "1":
		var doc = JSON.parse_string(FileAccess.get_file_as_string(str(args.save)))
		var inner = JSON.parse_string(doc.payload)
		var old_hash := str(inner.state.domains.game.insect_ecology.config_hash)
		doc.payload = str(doc.payload).replace(old_hash, InsectLife.config_hash(3))
		doc.checksum = str(doc.payload).sha256_text()
		args.save = "user://year_bot/perf_probe_%d/" % OS.get_process_id() + "patched.json"
		var pf := FileAccess.open(str(args.save), FileAccess.WRITE)
		pf.store_string(JSON.stringify(doc))
		pf.close()
		print("虫子生态配置指纹 %s… 换成 %s…" % [old_hash.substr(0, 14), InsectLife.config_hash(3).substr(0, 14)])
	var loaded: Dictionary = s.load_game(str(args.save))
	if not loaded.get("ok", false):
		printerr("读档失败 ", loaded)
		quit(2)
		return
	var n := int(args.n)
	var snap: Dictionary = s._snapshot()
	print("存档 %s：第 %d 天，读档 %d ms，游戏状态 %d 字、%d 个节点" % [str(args.save).get_file(), int(s.view().day), Time.get_ticks_msec() - t0, JSON.stringify(snap).length(), nodes(snap)])
	var sizes := []
	for k in snap: sizes.append([nodes(snap[k]), str(k)])
	sizes.sort()
	sizes.reverse()
	print("  节点最多的几块：" + "，".join(sizes.slice(0, 8).map(func(e): return "%s %d" % [e[1], e[0]])))
	print("基本操作（整份游戏状态各做一遍）：")
	bench("深拷贝 domain_snapshot", n, func(): s._snapshot())
	bench("合法性检查 _json_safe", n, func(): Ledger._json_safe(snap))
	bench("规范化 _canonical", n, func(): Ledger._canonical(snap))
	bench("规范化＋编码 _encode", n, func(): Ledger._encode(snap))
	bench("原生编码 JSON.stringify", n, func(): JSON.stringify(snap))
	bench("原生编码再解析", n, func(): JSON.parse_string(JSON.stringify(snap)))
	bench("整份账本 to_json", n, func(): s.ledger.to_json())
	print("会话环节：")
	bench("重建全部系统 _domains", n, func(): s._domains(s._snapshot()))
	bench("取视图 view（缓存命中）", n, func(): s.view())
	bench("过 10 秒 advance_time", n, func(): s.advance_time(10.0))
	bench("过 10 秒后取视图 view", n, func():
		s.advance_time(10.0)
		s.view())
	bench("失败的命令（letter_read 不存在的信）", n, func(): s.command("letter_read", {"letter_id": "no_such_letter"}))
	var lt: Dictionary = s.letters_status()
	var unread := []
	for l in lt.get("letters", []):
		if not l.get("read", false): unread.append(str(l.id))
	if not unread.is_empty():
		var k := [0]
		bench("成功的命令（letter_read，%d 封）" % mini(n, unread.size()), mini(n, unread.size()), func():
			s.command("letter_read", {"letter_id": unread[k[0]]})
			k[0] += 1)
	bench("存档 save_game", 2, func(): s.save_game("user://year_bot/perf_probe_%d/" % OS.get_process_id() + "probe_save.json"))
	if str(args["bot-day"]) == "1":
		if ResourceLoader.exists("res://runtime/_prof.gd"):
			var P = load("res://runtime/_prof.gd")
			P.t.clear(); P.n.clear()
		var chk = Checks.new()
		chk.route = route
		var bot = Player.new()
		bot.setup(s, chk, route, str(args.seed))
		bot.build_farm_plan()
		chk.cur_day = bot.today()
		var t1 := Time.get_ticks_msec()
		bot.play_day()
		var total := Time.get_ticks_msec() - t1
		var rows := []
		for key in bot.perf:
			var act := str(key).trim_prefix("cmd:")
			var cnt := 0
			if str(key).begins_with("cmd:"): cnt = int(chk.cmd_stats.get(act, {}).get("ok", 0)) + int(chk.cmd_stats.get(act, {}).get("fail", 0))
			rows.append([int(bot.perf[key]), str(key), cnt])
		rows.sort()
		rows.reverse()
		print("自动玩家玩一天：%d ms，命令 %d 条" % [total, chk.cmd_count])
		print("玩一天后的状态指纹：%s（第 %d 天，钱 %d）" % [Ledger._encode(s.ledger.snapshot()).sha256_text().substr(0, 16), int(s.view().day), int(s.view().money)])
		for r in rows.slice(0, 14):
			print("  %-26s 合计 %6d ms%s" % [r[1], r[0], ("，%d 次，平均 %.0f ms" % [r[2], float(r[0]) / r[2]]) if r[2] > 0 else ""])
	# 临时计时点的结果（runtime/_prof.gd 存在时才有）
	if ResourceLoader.exists("res://runtime/_prof.gd"):
		var Prof = load("res://runtime/_prof.gd")
		var keys: Array = Prof.t.keys()
		keys.sort()
		print("计时点（%s）：" % ("自动玩家玩一天" if str(args["bot-day"]) == "1" else "探针"))
		for k in keys: print("  %-30s %7d 次 合计 %8.0f ms 平均 %7.2f ms" % [k, int(Prof.n[k]), Prof.t[k] / 1000.0, Prof.t[k] / 1000.0 / int(Prof.n[k])])
	quit(0)
