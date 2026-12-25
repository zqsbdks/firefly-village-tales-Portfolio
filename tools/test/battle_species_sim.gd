extends SceneTree
## 斗虫虫种平衡模拟（2026-11-11 斗虫会话，第三版名单）：全部成虫种同等级的野生个体两两对打，记每一对的胜负和打了几秒。
## 做法和主管的试算（.test_runs/pair_scan_v3.gd）一样：会话的 _rival_actor 生成个体、Config.arena() 的场地、真实对战核心和战术 AI。
## 用法：Godot --headless --path . -s res://tools/test/battle_species_sim.gd -- <等级> <每对局数> <输出文件> [第几份/共几份] [场地参数=值 ...]
##   每对局数：种子 1～N，单数种子前一只在左、双数换边。
##   第几份/共几份：把全部配对分成几份，各开一个进程同时跑（例如 0/2 和 1/2），输出文件各写各的，再用 tools/test/battle_species_report.py 汇总。
##   only=虫名|虫名：只跑和这几种有关的配对。
##   场地参数=值：临时改 Config.battle_options() 里的数（试调用，例如 hp_scale=3.0；ratio_curve=1 pace_open=1 pace_late_rate=0 是关掉指数和节奏）。
## 输出每行：虫甲 虫乙 甲胜 乙胜 平 平均秒数 打满 60 秒的局数 最短秒数 最长秒数。
const Session = preload("res://runtime/game_session.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0]) if args.size() > 0 else 7
	var seeds := int(args[1]) if args.size() > 1 else 2
	var out_path := str(args[2]) if args.size() > 2 else "user://battle_species_sim.tsv"
	var part := 0; var parts := 1
	var options: Dictionary = Config.battle_options()
	var only := [] # only=虫名|虫名：只跑和这几种有关的配对（调某几种虫时用）
	for i in range(3, args.size()):
		var a := str(args[i])
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split("|"))
		elif "/" in a and not "=" in a:
			part = int(a.get_slice("/", 0)); parts = maxi(1, int(a.get_slice("/", 1)))
		elif "=" in a:
			options[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var s = Session.new(); s.configure_map("clear_farm")
	var fighters := {}; var names := {}; var meta := [] # meta：每种虫的名字、系、体型、星级、种类，汇总脚本用
	for id in s.InsectLife.species():
		var m = s.InsectLife.metadata(id)
		if not m.get("adult", false): continue
		var made = s._rival_actor(str(id), level, "showcase", "showcase|a")
		if made.is_empty(): continue
		fighters[str(id)] = made.actor; names[str(id)] = str(m.get("name", id))
		meta.append("%s	%s	%.2f	%d	%s" % [str(m.get("name", id)), str(made.actor.element), float(s.Config.insect_size(str(m.get("name", "")))), int(m.get("stars", 0)),
			"远古" if m.get("ancient", false) else ("传说" if m.get("legendary", false) else "普通")])
	var ids := fighters.keys(); ids.sort()
	if part == 0: _write(out_path.get_basename() + ".meta.tsv", meta)
	var lines := []; var games := 0; var index := 0
	var start := Time.get_ticks_msec()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			index += 1
			if index % parts != part: continue
			if not only.is_empty() and not names[ids[i]] in only and not names[ids[j]] in only: continue
			var wins := [0, 0, 0]; var secs := 0.0; var full := 0; var lo := 999.0; var hi := 0.0
			for seed in range(1, seeds + 1):
				var swap := seed % 2 == 0
				var a = fighters[ids[j] if swap else ids[i]].duplicate(true); var b = fighters[ids[i] if swap else ids[j]].duplicate(true)
				a.id = "L"; b.id = "R"
				var arena = Arena.new()
				if not arena.configure(a, b, options, seed).ok: continue
				var res := {}
				for step in int(options.get("time_limit", 60.0)) + 20:
					res = arena.advance(1.0).result
					if not res.is_empty(): break
				var w := str(res.get("winner", "draw"))
				var first_won := (w == "L") != swap
				if w == "draw": wins[2] += 1
				elif first_won: wins[0] += 1
				else: wins[1] += 1
				var t := float(res.get("seconds", 60.0))
				secs += t; lo = minf(lo, t); hi = maxf(hi, t)
				full += int(str(res.get("reason", "")) == "timeout")
				games += 1
			lines.append("%s\t%s\t%d\t%d\t%d\t%.1f\t%d\t%.1f\t%.1f" % [names[ids[i]], names[ids[j]], wins[0], wins[1], wins[2], secs / maxi(1, seeds), full, lo, hi])
			if lines.size() % 200 == 0: _write(out_path + ".part", ["进行中 %d 对 %d 局 %d 秒" % [lines.size(), games, (Time.get_ticks_msec() - start) / 1000]])
	_write(out_path, lines)
	print("SIM_DONE %s：%d 种 %d 对 %d 局，用时 %d 秒" % [out_path, ids.size(), lines.size(), games, (Time.get_ticks_msec() - start) / 1000])
	quit(0)

func _write(path: String, lines: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n"); f.close()
