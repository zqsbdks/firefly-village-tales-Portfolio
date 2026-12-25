extends SceneTree
## 斗虫平衡模拟（用户 2026-11-01）：可野外捕捉的成虫两两对打（同等级，多个种子、互换左右），
## 统计各打法胜率、对局时长、超时、背击与暴击占比、定身次数、各行动出现比例和每局换招次数。
## 用法：Godot --headless --path . -s tools/test/battle_balance.gd -- [等级=5] [每对局数=4] [styles]
## 加 styles 只做对照实验：所有虫用同一组平均属性和同样的技能，只换打法，看 AI 本身是否偏向某种打法。
## 加 sizes 只看体型：同一只虫复制成五种体型两两对打（属性、技能、打法都一样），看体型本身差多少。
const SIZE_NAMES = {0.55: "特小", 0.75: "小", 1.0: "中", 1.25: "大", 1.5: "特大"}
const Session = preload("res://runtime/game_session.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")
const Tactics = preload("res://core/battle_tactics.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0]) if args.size() > 0 else 5
	var rounds := int(args[1]) if args.size() > 1 else 4
	var s = Session.new(); s.configure_map("clear_farm")
	var pool := []
	for id in s.InsectLife.species():
		var m = s.InsectLife.metadata(id)
		if m.get("adult", false) and not m.get("legendary", false) and not m.get("ancient", false) and m.get("acquisition_kind", "") == "wild_capture": pool.append(str(id))
	pool.sort()
	var fighters := {}
	for id in pool:
		var rival = s._rival_actor(id, level, "balance", "balance|" + id)
		if not rival.is_empty(): fighters[id] = rival.actor
	if args.size() > 2 and args[2] == "sizes":
		_sizes(fighters, rounds)
		quit()
		return
	if args.size() > 2 and args[2] == "styles":
		_styles(fighters, rounds)
		quit()
		return
	var style_games := {}; var style_wins := {}; var species_wins := {}; var species_games := {}
	var size_games := {}; var size_wins := {} # "小对大" → 局数、小的一方赢的局数
	var seconds := 0.0; var games := 0; var timeouts := 0; var hits := 0; var backs := 0; var crits := 0; var holds := 0
	var intents := {}; var switches := 0; var moves := {}
	var cuts := 0; var flips := 0
	var turned := 0.0; var orbited := 0.0; var orbit_by := {}
	var by_style := {} # 打法 → {行动: 次数} # 每只虫朝向转过的角度、绕着对方走过的角度（弧度）
	var ids := fighters.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			for r in rounds:
				var left = fighters[ids[i]].duplicate(true); var right = fighters[ids[j]].duplicate(true)
				if r % 2 == 1: var swap = left; left = right; right = swap
				left.id = "L"; right.id = "R"
				var arena = Arena.new()
				if not arena.configure(left, right, Config.arena(), 1000 + r * 7919 + i * 31 + j).ok: continue
				var last := ["", ""]
				var prev = arena.snapshot()
				while arena.snapshot().result.is_empty():
					for e in arena.advance(0.1).events:
						if float(e.get("damage", 0.0)) > 0.0:
							hits += 1; backs += int(e.get("back", false)); crits += int(e.get("critical", false))
						if e.has("hold"): holds += 1
						if e.has("sever"): cuts += 1
						if e.has("flip"): flips += 1
						moves[e.get("move", "bite")] = int(moves.get(e.get("move", "bite"), 0)) + 1
					var now_snap = arena.snapshot()
					for k in 2:
						var a0 = prev.actors[k]; var a1 = now_snap.actors[k]
						turned += absf(angle_difference(a0.heading, a1.heading))
						var r0 = (Vector2(a0.position[0], a0.position[1]) - Vector2(prev.actors[1 - k].position[0], prev.actors[1 - k].position[1])).angle()
						var r1 = (Vector2(a1.position[0], a1.position[1]) - Vector2(now_snap.actors[1 - k].position[0], now_snap.actors[1 - k].position[1])).angle()
						orbited += absf(angle_difference(r0, r1))
						var why: String = "held" if a1.ai.held > 0.0 else a1.ai.intent
						orbit_by[why] = float(orbit_by.get(why, 0.0)) + absf(angle_difference(r0, r1))
					prev = now_snap
					for k in 2:
						var ai = arena.snapshot().actors[k].ai
						var now: String = "held" if ai.held > 0.0 else ai.intent
						if not by_style.has(ai.style): by_style[ai.style] = {}
						by_style[ai.style][now] = int(by_style[ai.style].get(now, 0)) + 1
						intents[now] = int(intents.get(now, 0)) + 1
						if now != last[k]: switches += 1; last[k] = now
				var result = arena.snapshot().result
				games += 1; seconds += result.seconds; timeouts += int(result.reason == "timeout")
				var ls := float(left.get("size", 1.0)); var rs := float(right.get("size", 1.0))
				if ls != rs:
					var key := "%s对%s" % [SIZE_NAMES.get(minf(ls, rs), "?"), SIZE_NAMES.get(maxf(ls, rs), "?")]
					size_games[key] = int(size_games.get(key, 0)) + 1
					if result.winner == ("L" if ls < rs else "R"): size_wins[key] = int(size_wins.get(key, 0)) + 1
				var a_style: String = arena.snapshot().actors[0].ai.style; var b_style: String = arena.snapshot().actors[1].ai.style
				for side in [[left, a_style, "L"], [right, b_style, "R"]]:
					var sp: String = ids[i] if (side[0] == left) == (r % 2 == 0) else ids[j]
					species_games[sp] = int(species_games.get(sp, 0)) + 1
					if result.winner == side[2]: species_wins[sp] = int(species_wins.get(sp, 0)) + 1
				if a_style != b_style:
					for pair in [[a_style, "L"], [b_style, "R"]]:
						style_games[pair[0]] = int(style_games.get(pair[0], 0)) + 1
						if result.winner == pair[1]: style_wins[pair[0]] = int(style_wins.get(pair[0], 0)) + 1
	print("每局断肢 %.2f 次、翻倒 %.2f 次" % [float(cuts) / maxi(1, games), float(flips) / maxi(1, games)])
	print("转圈：每只虫平均每秒转身 %.0f°、绕对方 %.0f°" % [rad_to_deg(turned / maxf(1.0, seconds * 2.0)), rad_to_deg(orbited / maxf(1.0, seconds * 2.0))])
	var parts := "绕圈来源："
	for k in orbit_by: parts += " %s %.0f%%" % [Tactics.LABELS.get(k, k), 100.0 * orbit_by[k] / maxf(0.001, orbited)]
	print(parts)
	print("等级 %d · %d 种虫 · %d 局 · 平均 %.1f 秒 · 超时 %.1f%% · 背击 %.1f%% · 暴击 %.1f%% · 定身 %d 次 · 每局换招 %.1f 次" % [level, ids.size(), games, seconds / maxi(1, games), 100.0 * timeouts / maxi(1, games), 100.0 * backs / maxi(1, hits), 100.0 * crits / maxi(1, hits), holds, float(switches) / maxi(1, games)])
	var line := "打法胜率（不同打法对局）："
	for style in Tactics.STYLES: line += " %s %.0f%%(%d)" % [Tactics.STYLES[style].name, 100.0 * int(style_wins.get(style, 0)) / maxi(1, int(style_games.get(style, 0))), int(style_games.get(style, 0))]
	print(line)
	var total := 0
	for k in intents: total += int(intents[k])
	line = "行动占比："
	for k in intents: line += " %s %.0f%%" % [Tactics.LABELS.get(k, k), 100.0 * int(intents[k]) / maxi(1, total)]
	print(line)
	for style in by_style:
		var sum := 0
		for k in by_style[style]: sum += int(by_style[style][k])
		var row := "  %s：" % Tactics.STYLES[style].name
		var keys: Array = by_style[style].keys()
		keys.sort_custom(func(x, y): return by_style[style][x] > by_style[style][y])
		for k in keys: row += " %s %.0f%%" % [Tactics.LABELS.get(k, k), 100.0 * by_style[style][k] / maxi(1, sum)]
		print(row)
	line = "出招手法："
	for k in moves: line += " %s %d" % [k, int(moves[k])]
	print(line)
	var ranking := ids.duplicate()
	ranking.sort_custom(func(x, y): return float(species_wins.get(x, 0)) / maxi(1, int(species_games.get(x, 0))) > float(species_wins.get(y, 0)) / maxi(1, int(species_games.get(y, 0))))
	line = "体型（小的一方胜率）："
	var size_keys := size_games.keys(); size_keys.sort()
	for k in size_keys: line += " %s %.0f%%(%d)" % [k, 100.0 * int(size_wins.get(k, 0)) / maxi(1, int(size_games[k])), int(size_games[k])]
	print(line)
	line = "虫种胜率："
	for id in ranking: line += " %s %.0f%%" % [s.InsectLife.metadata(id).name, 100.0 * int(species_wins.get(id, 0)) / maxi(1, int(species_games.get(id, 0)))]
	print(line)
	quit()

func _sizes(fighters: Dictionary, rounds: int) -> void:
	var sizes := SIZE_NAMES.keys(); sizes.sort()
	for base_id in fighters:
		var base = fighters[base_id]
		var line := "%s（%s）各体型对打，左列小的一方胜率：" % [base_id, base.get("style", "")]
		for i in sizes.size():
			for j in range(i + 1, sizes.size()):
				var wins := 0; var games := 0; var draws := 0
				for r in rounds:
					var small = base.duplicate(true); var big = base.duplicate(true)
					small.size = sizes[i]; big.size = sizes[j]
					var left = small if r % 2 == 0 else big; var right = big if r % 2 == 0 else small
					left.id = "L"; right.id = "R"
					var arena = Arena.new()
					if not arena.configure(left, right, Config.arena(), 3000 + r * 7919 + i * 31 + j).ok: continue
					while arena.snapshot().result.is_empty(): arena.advance(0.5)
					var res = arena.snapshot().result
					games += 1
					if res.winner == ("L" if r % 2 == 0 else "R"): wins += 1
					elif res.winner == "": draws += 1
				line += " %s对%s %.0f%%" % [SIZE_NAMES[sizes[i]], SIZE_NAMES[sizes[j]], 100.0 * wins / maxi(1, games)]
		print(line)

## 每种打法用本打法虫种的平均属性，再缩放到同样的总量（血量按五分之一计），看 AI 能否用好自己的长处；
## 另跑一遍全部用同一组平均属性的对照。
func _styles(fighters: Dictionary, rounds: int) -> void:
	var mean := {}
	for id in fighters:
		for attr in fighters[id].stats: mean[attr] = float(mean.get(attr, 0.0)) + fighters[id].stats[attr] / fighters.size()
	var profiles := {}
	for style in Tactics.STYLES:
		var group := fighters.keys().filter(func(id): return fighters[id].style == style)
		var avg := {}
		for id in group:
			for attr in fighters[id].stats: avg[attr] = float(avg.get(attr, 0.0)) + fighters[id].stats[attr] / group.size()
		if group.is_empty(): avg = mean.duplicate()
		var scale := _budget(mean) / _budget(avg)
		for attr in avg: avg[attr] *= scale
		profiles[style] = avg
	_round_robin(profiles, rounds, "按打法典型属性（同总量）")
	# 打法适配：同一组典型属性，本打法的 AI 对上其他打法的 AI，看本打法能否用好这组属性。
	var line := "打法适配（本打法 AI 用本打法典型属性，对其他 AI 用同样属性的胜率）："
	for x in profiles:
		var wins := 0; var games := 0
		for y in profiles:
			if x == y: continue
			for r in rounds:
				var arena = Arena.new()
				var mine := "L" if r % 2 == 0 else "R"
				var me = {"id": mine, "element": "甲", "stats": profiles[x].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": x, "temper": Tactics.temper_for("M%d" % r, x)}
				var them = {"id": "R" if mine == "L" else "L", "element": "甲", "stats": profiles[x].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": y, "temper": Tactics.temper_for("T%d" % r, y)}
				arena.configure(me if mine == "L" else them, them if mine == "L" else me, Config.arena(), 700 + r)
				while arena.snapshot().result.is_empty(): arena.advance(0.5)
				games += 1; wins += int(arena.snapshot().result.winner == mine)
		line += " %s %.0f%%" % [Tactics.STYLES[x].name, 100.0 * wins / maxi(1, games)]
	print(line)
	var same := {}
	for style in Tactics.STYLES: same[style] = mean.duplicate()
	if not OS.get_cmdline_user_args().has("matrix"): _round_robin(same, rounds, "同一组属性")

static func _budget(stats: Dictionary) -> float:
	return stats["攻击"] + stats["防御"] + stats["速度"] + stats["敏捷"] + stats["耐久"] + stats["血量"] / 5.0

func _round_robin(profiles: Dictionary, rounds: int, title: String) -> void:
	var names := Tactics.STYLES.keys()
	var line := title + "（行胜率）："
	for x in names:
		var wins := 0; var games := 0
		for y in names:
			if x == y: continue
			for r in rounds:
				var left = {"id": "L", "element": "甲", "stats": profiles[x].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": x, "temper": Tactics.temper_for("L%d" % r, x)}
				var right = {"id": "R", "element": "甲", "stats": profiles[y].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": y, "temper": Tactics.temper_for("R%d" % r, y)}
				if r % 2 == 1: left.id = "R"; right.id = "L"; var swap = left; left = right; right = swap
				var arena = Arena.new(); arena.configure(left, right, Config.arena(), 500 + r)
				while arena.snapshot().result.is_empty(): arena.advance(0.5)
				var mine := "L" if (r % 2 == 0) else "R"
				games += 1; wins += int(arena.snapshot().result.winner == mine)
		line += " %s %.0f%%" % [Tactics.STYLES[x].name, 100.0 * wins / maxi(1, games)]
	print(line)
	if OS.get_cmdline_user_args().has("matrix"): _matrix(profiles, rounds)

func _matrix(profiles: Dictionary, rounds: int) -> void:
	for x in profiles:
		var row := "  %s 对：" % Tactics.STYLES[x].name
		for y in profiles:
			if x == y: continue
			var wins := 0; var secs := 0.0
			for r in rounds:
				var arena = Arena.new()
				arena.configure({"id": "L", "element": "甲", "stats": profiles[x].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": x, "temper": Tactics.temper_for("L%d" % r, x)},
					{"id": "R", "element": "甲", "stats": profiles[y].duplicate(), "affection": 0, "passive": "none", "skills": [], "style": y, "temper": Tactics.temper_for("R%d" % r, y)}, Config.arena(), 900 + r)
				while arena.snapshot().result.is_empty(): arena.advance(0.5)
				wins += int(arena.snapshot().result.winner == "L"); secs += arena.snapshot().result.seconds
			row += " %s %.0f%%(%.0f秒)" % [Tactics.STYLES[y].name, 100.0 * wins / rounds, secs / rounds]
		print(row)
