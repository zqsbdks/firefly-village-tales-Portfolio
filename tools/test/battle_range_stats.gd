extends SceneTree
## 斗虫距离和远程招统计（2026-11-12 用户看视频后发现“基本都是近身对拼”）：每种成虫 7 级野生个体，和抽到的几只对手各打一局，
## 每 0.1 秒记一次两只之间的距离（按出手距离的倍数分档），记每局用了几次远程招、放了几次投射物（粪球、狐火）和臭气团，按 16 类汇总。
## 用法：Godot --headless --path . -s res://tools/test/battle_range_stats.gd -- [每种打几局] [输出文件] [场地参数=值 ...]
const Session = preload("res://runtime/game_session.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const BANDS := [1.0, 1.6, 2.4, 3.5] ## 距离分档（出手距离的倍数）：贴身、近、中、远、很远

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var per := int(args[0]) if args.size() > 0 else 6
	var out_path := str(args[1]) if args.size() > 1 else "user://battle_range_stats.txt"
	var options: Dictionary = Config.battle_options()
	for i in range(2, args.size()):
		var a := str(args[i])
		if "=" in a: options[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var s = Session.new(); s.configure_map("clear_farm")
	var fighters := {}
	for id in s.InsectLife.species():
		var m = s.InsectLife.metadata(id)
		if not m.get("adult", false): continue
		var made = s._rival_actor(str(id), 7, "showcase", "showcase|a")
		if not made.is_empty(): fighters[str(m.get("name", id))] = made.actor
	var names: Array = fighters.keys(); names.sort()
	var fam := {} ## 类别 → {bands:[5], ranged, shots, games, secs}
	for n in names.size():
		var me: String = names[n]
		var family := str(fighters[me].get("family", "?"))
		var row: Dictionary = fam.get(family, {"bands": [0, 0, 0, 0, 0], "ranged": 0, "shots": 0, "games": 0, "secs": 0.0, "ranged_known": 0, "pokes": 0})
		for skill in fighters[me].get("skills", []):
			if Tactics.ranged(skill) or str(skill.get("special", "")) in ["roll_ball", "foxfire", "stink_cloud", "web"]: row.ranged_known += 1
		for k in per:
			var foe: String = names[(n * 7 + k * 13 + 5) % names.size()]
			if foe == me: foe = names[(n + 1) % names.size()]
			var a = fighters[me].duplicate(true); var b = fighters[foe].duplicate(true); a.id = "L"; b.id = "R"
			var arena = Arena.new()
			if not arena.configure(a, b, options, 100 + n * 31 + k).ok: continue
			var res := {}
			var seen_shot := false
			for step in 600:
				var r = arena.advance(0.1)
				for e in r.events:
					if int(e.get("attacker", -1)) == 0 and str(e.get("skill", "")) == "basic" and Tactics.MOVES.get(str(e.get("move", "")), {}).get("ranged", false): row.pokes += 1
					if int(e.get("attacker", -1)) == 0 and e.has("skill"):
						var sid := str(e.skill)
						for sk in arena._actors[0].get("skills", []):
							if str(sk.get("id", "")) == sid and (Tactics.ranged(sk) or str(sk.get("special", "")) in ["roll_ball", "foxfire", "stink_cloud", "web"]): row.ranged += 1
				var la: Dictionary = arena._actors[0]; var lb: Dictionary = arena._actors[1]
				if la.has("shots") and not seen_shot: row.shots += 1
				seen_shot = la.has("shots")
				var d := Vector2(la.position[0], la.position[1]).distance_to(Vector2(lb.position[0], lb.position[1])) / float(options.melee_range)
				var band := 0
				while band < BANDS.size() and d > BANDS[band]: band += 1
				row.bands[band] += 1
				res = r.result
				if not res.is_empty(): break
			row.games += 1; row.secs += float(res.get("seconds", 60.0))
		fam[family] = row
	var lines := ["类别\t局数\t平均秒\t贴身(≤1)\t近(1～1.6)\t中(1.6～2.4)\t远(2.4～3.5)\t很远(>3.5)\t每局远程招\t每局远程普攻\t每局投射物\t会的远程招种数"]
	var keys: Array = fam.keys(); keys.sort()
	for f in keys:
		var r: Dictionary = fam[f]
		var total := 0
		for v in r.bands: total += int(v)
		var pct: Array = r.bands.map(func(v): return "%.0f%%" % (100.0 * float(v) / maxf(1.0, total)))
		lines.append("%s\t%d\t%.1f\t%s\t%.2f\t%.2f\t%.2f\t%d" % [str(Tactics.FAMILIES.get(f, {}).get("name", f)), int(r.games), float(r.secs) / maxf(1, int(r.games)), "\t".join(pct), float(r.ranged) / maxf(1, int(r.games)), float(r.pokes) / maxf(1, int(r.games)), float(r.shots) / maxf(1, int(r.games)), int(r.ranged_known)])
	var file := FileAccess.open(out_path, FileAccess.WRITE); file.store_string("\n".join(lines) + "\n"); file.close()
	print("RANGE_DONE ", out_path)
	quit(0)
