extends SceneTree
## 斗虫策略深化的平衡模拟（2026-11-09）：同资源投入下各打法互打的胜率表、喂养模板对比、难度档标定、加速跳过一致性。
## 用法：Godot --headless --path . -s tools/test/battle_depth_sim.gd -- <实验> [每对局数] [输出文件]
##   archetypes：六种打法的代表虫，属性总量拉到同一水平（7 级、总量 185），各按本打法喂 30 次，跨打法两两对打（互换左右、多个种子）
##   feeding：同一只虫换五种喂法（攻击、防御血量、速度敏捷、耐久敏捷、平均），对打全部代表虫，看最好的喂法是不是因虫而异
##   tiers：刚抓的同种同级野虫对 1～10 档对手的胜率（对照档案里的标定目标）
##   chunks：同一场按 0.01、0.1、0.37、60 秒和随机步长推进，结果、战况统计和战后说明是否完全一样
##   sweep：1～5 档各试几个隐藏系数，按档案的标定目标挑系数
const Session = preload("res://runtime/game_session.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")
const Insight = preload("res://core/battle_insight.gd")
const LEVEL := 7
const BUDGET := 185.0
const FEEDS := 30
## 打法 → [代表虫种, 喂养分配（每点 = 这项 2%，两项各一半）]。按属性环分组（甲克刃、刃克翅、翅克毒、毒克甲），
## 同属性里再按体型、打法分出重甲和坚壳；每组的虫自带的被动、技能、打法、体型照原样。
const ARCHETYPES := {
	"重甲": {"species": ["日本独角仙", "锯锹形虫", "熔岩甲"], "feed": {"防御": 15, "血量": 15}},
	"坚壳": {"species": ["七星瓢虫", "盲眼甲虫", "日本丽金龟"], "feed": {"防御": 15, "血量": 15}},
	"刃虫": {"species": ["大刀螳螂", "铃虫", "灶马", "稻蝗"], "feed": {"攻击": 15, "敏捷": 15}},
	"灵翅": {"species": ["大紫蛱蝶", "无霸勾蜓", "水晶蝶"], "feed": {"速度": 15, "敏捷": 15}},
	"毒刺": {"species": ["大胡蜂", "日本蜜蜂", "盲蛛", "蝇虎", "晶石蝎"], "feed": {"耐久": 15, "敏捷": 15}},
}
const TEMPLATES := {"攻击流": {"攻击": 30}, "防御血量流": {"防御": 15, "血量": 15}, "速度敏捷流": {"速度": 15, "敏捷": 15},
	"耐久敏捷流": {"耐久": 15, "敏捷": 15}, "平均": {"血量": 5, "攻击": 5, "防御": 5, "耐久": 5, "速度": 5, "敏捷": 5}}
var s
var out_lines: Array[String] = []

func say(line: String) -> void:
	print(line); out_lines.append(line)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if args.size() > 0 else "archetypes"
	var rounds := int(args[1]) if args.size() > 1 else 4
	var file := args[2] if args.size() > 2 else ""
	s = Session.new(); s.configure_map("clear_farm")
	var t0 := Time.get_ticks_msec()
	match mode:
		"archetypes": _archetypes(rounds)
		"feeding": _feeding(rounds)
		"tiers": _tiers(rounds)
		"chunks": _chunks(rounds)
		"sweep": _sweep(rounds)
		"sensitivity": _sensitivity(rounds)
		"cycle": _cycle(rounds)
		"cycle_same":
			same_feed = true
			_cycle(rounds)
	say("（用时 %.0f 秒）" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if file != "":
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_string("\n".join(out_lines) + "\n")
	quit()

static func budget(stats: Dictionary) -> float:
	return float(stats["血量"]) * 0.2 + float(stats["攻击"]) + float(stats["防御"]) + float(stats["耐久"]) + float(stats["速度"]) + float(stats["敏捷"])

## 一只代表虫：本种 7 级、属性总量拉到 BUDGET，再按喂法加点（每点 = 这项 2%）。
func fighter(name: String, feed: Dictionary, tag: String) -> Dictionary:
	var id := str(s.InsectLife.Catalog.species_id(name))
	var made = s._rival_actor(id, LEVEL, "depth", "depth|" + name)
	if made.is_empty(): return {}
	var actor: Dictionary = made.actor
	var k := BUDGET / budget(actor.stats)
	var base := {}
	for attr in actor.stats: base[attr] = float(actor.stats[attr]) * k
	for attr in base: actor.stats[attr] = base[attr] * (1.0 + 0.02 * float(feed.get(attr, 0)))
	actor["name"] = name; actor["tag"] = tag
	return actor

func play(left: Dictionary, right: Dictionary, seed_value: int) -> Dictionary:
	var a := left.duplicate(true); var b := right.duplicate(true)
	a.id = "L"; b.id = "R"
	for x in [a, b]: x.erase("name"); x.erase("tag")
	var arena = Arena.new()
	var setup = arena.configure(a, b, Config.arena(), seed_value)
	if not setup.ok:
		push_error("configure " + str(setup.error)); return {}
	while arena.snapshot().result.is_empty(): arena.advance(0.5)
	return arena.snapshot()

## 打 rounds×2 局（互换左右），返回 left 的胜场、局数和汇总统计。
func series(left: Dictionary, right: Dictionary, rounds: int, salt: int, agg: Dictionary) -> Array:
	var wins := 0.0; var games := 0
	for r in rounds:
		for swap in [false, true]:
			var snap := play(right if swap else left, left if swap else right, 7001 + r * 7919 + salt)
			if snap.is_empty(): continue
			var mine := 1 if swap else 0
			var winner := str(snap.result.winner)
			games += 1
			if winner == "draw": wins += 0.5
			elif winner == ("R" if swap else "L"): wins += 1.0
			agg.games = int(agg.get("games", 0)) + 1
			agg.seconds = float(agg.get("seconds", 0.0)) + float(snap.result.seconds)
			agg.timeouts = int(agg.get("timeouts", 0)) + (1 if snap.result.reason == "timeout" else 0)
			for side in 2:
				var t: Dictionary = snap.tally[side]
				for key in ["hits", "backs", "crits", "flips", "severs", "evaded", "blinded", "whiffs", "attacks"]: agg[key] = float(agg.get(key, 0.0)) + float(t[key])
				agg.poison = float(agg.get("poison", 0.0)) + float(t.poison) / float(snap.actors[1 - side].stats["血量"])
				for p in t.passives: agg["p_" + p] = int(agg.get("p_" + p, 0)) + int(t.passives[p])
			if int(agg.get("samples", 0)) < 6 and salt % 5 == 0:
				agg.samples = int(agg.get("samples", 0)) + 1
				var names := [str(left.name), str(right.name)] if not swap else [str(right.name), str(left.name)]
				var r2 := Insight.report(snap, 0, names)
				agg["sample_%d" % agg.samples] = Insight.report_text(r2).replace("\n", " ／ ")
	return [wins, games]

func _archetypes(rounds: int) -> void:
	var pool := []
	for kind in ARCHETYPES:
		for name in ARCHETYPES[kind].species:
			var f := fighter(name, ARCHETYPES[kind].feed, kind)
			if not f.is_empty(): pool.append(f)
	var kinds := ARCHETYPES.keys()
	var cell := {}; var total := {}; var by_species := {}; var agg := {}; var vs := {}
	for i in pool.size():
		for j in range(i + 1, pool.size()):
			var a: Dictionary = pool[i]; var b: Dictionary = pool[j]
			if a.tag == b.tag: continue
			var r := series(a, b, rounds, i * 37 + j, agg)
			var wins: float = r[0]; var games: int = r[1]
			for pair in [[a, b, wins], [b, a, games - wins]]:
				var key: String = pair[0].tag + ">" + pair[1].tag
				cell[key] = [float(cell.get(key, [0.0, 0])[0]) + pair[2], int(cell.get(key, [0.0, 0])[1]) + games]
				total[pair[0].tag] = [float(total.get(pair[0].tag, [0.0, 0])[0]) + pair[2], int(total.get(pair[0].tag, [0.0, 0])[1]) + games]
				by_species[pair[0].name] = [float(by_species.get(pair[0].name, [0.0, 0])[0]) + pair[2], int(by_species.get(pair[0].name, [0.0, 0])[1]) + games]
				var vk: String = pair[0].name + ">" + pair[1].tag
				vs[vk] = [float(vs.get(vk, [0.0, 0])[0]) + pair[2], int(vs.get(vk, [0.0, 0])[1]) + games]
	say("## 同资源打法互打（%d 级、属性总量 %.0f、各喂 %d 次；每对 %d×2 局）" % [LEVEL, BUDGET, FEEDS, rounds])
	say("")
	say("| 行打列 | " + " | ".join(kinds) + " | 总胜率 |")
	say("|---|" + "---|".repeat(kinds.size() + 1))
	for x in kinds:
		var row := "| **%s** |" % x
		for y in kinds:
			if x == y: row += " — |"; continue
			var c: Array = cell.get(x + ">" + y, [0.0, 0])
			row += " %d%% |" % int(round(100.0 * c[0] / maxi(1, c[1])))
		var t: Array = total.get(x, [0.0, 0])
		row += " **%d%%** |" % int(round(100.0 * t[0] / maxi(1, t[1])))
		say(row)
	say("")
	var names := by_species.keys()
	names.sort_custom(func(p, q): return by_species[p][0] / maxf(1, by_species[p][1]) > by_species[q][0] / maxf(1, by_species[q][1]))
	say("各代表虫总胜率：" + "、".join(names.map(func(n): return "%s %d%%" % [n, int(round(100.0 * by_species[n][0] / maxf(1, by_species[n][1])))])))
	say("")
	say("| 代表虫对各打法 | " + " | ".join(kinds) + " |")
	say("|---|" + "---|".repeat(kinds.size()))
	for f in pool:
		var row := "| %s（%s） |" % [f.name, f.tag]
		for y in kinds:
			var c: Array = vs.get(f.name + ">" + y, [0.0, 0])
			row += (" — |" if c[1] == 0 else " %d%% |" % int(round(100.0 * c[0] / c[1])))
		say(row)
	_summary(agg)

func _summary(agg: Dictionary) -> void:
	var games := maxi(1, int(agg.get("games", 0)))
	var hits := maxf(1.0, float(agg.get("hits", 0.0)))
	say("")
	say("共 %d 局，平均 %.1f 秒，超时 %.1f%%；背击占命中 %.1f%%、暴击 %.1f%%；每局掀翻 %.2f 次、断肢 %.2f 次；出手落空 %.1f%%（扑空 %.1f%%、被闪开 %.1f%%、命中降低打偏 %.1f%%）；中毒平均每局掉 %.0f%% 血" % [
		games, float(agg.get("seconds", 0.0)) / games, 100.0 * int(agg.get("timeouts", 0)) / games, 100.0 * float(agg.get("backs", 0.0)) / hits,
		100.0 * float(agg.get("crits", 0.0)) / hits, float(agg.get("flips", 0.0)) / games, float(agg.get("severs", 0.0)) / games,
		100.0 * (float(agg.get("whiffs", 0.0)) + float(agg.get("evaded", 0.0)) + float(agg.get("blinded", 0.0))) / maxf(1.0, float(agg.get("attacks", 0.0))),
		100.0 * float(agg.get("whiffs", 0.0)) / maxf(1.0, float(agg.get("attacks", 0.0))), 100.0 * float(agg.get("evaded", 0.0)) / maxf(1.0, float(agg.get("attacks", 0.0))),
		100.0 * float(agg.get("blinded", 0.0)) / maxf(1.0, float(agg.get("attacks", 0.0))), 100.0 * float(agg.get("poison", 0.0)) / games])
	var fired := []
	for key in agg:
		if str(key).begins_with("p_"): fired.append("%s %.1f" % [Insight.passive_name(str(key).substr(2)), float(agg[key]) / games])
	say("被动每局触发次数：" + "、".join(fired))
	for n in int(agg.get("samples", 0)):
		say("战后说明样例 %d：%s" % [n + 1, str(agg.get("sample_%d" % (n + 1), ""))])

func _feeding(rounds: int) -> void:
	var pool := []
	for kind in ARCHETYPES:
		for name in ARCHETYPES[kind].species:
			var f := fighter(name, ARCHETYPES[kind].feed, kind)
			if not f.is_empty(): pool.append(f)
	say("## 喂养模板对比（%d 级、总量 %.0f、喂 %d 次；每只换喂法后对打全部代表虫，每对 %d×2 局）" % [LEVEL, BUDGET, FEEDS, rounds])
	say("")
	var tnames := TEMPLATES.keys()
	say("| 虫 | " + " | ".join(tnames) + " | 最好的喂法 |")
	say("|---|" + "---|".repeat(tnames.size() + 1))
	var best_count := {}
	for name in ["锯锹形虫", "日本独角仙", "大紫蛱蝶", "大胡蜂", "大刀螳螂", "蝇虎", "七星瓢虫"]:
		var row := "| %s |" % name
		var best := ""; var top := -1.0
		for tname in tnames:
			var me := fighter(name, TEMPLATES[tname], "test")
			var wins := 0.0; var games := 0; var agg := {}
			for j in pool.size():
				if pool[j].name == name: continue
				var r := series(me, pool[j], rounds, j * 13 + tname.length(), agg)
				wins += r[0]; games += r[1]
			var rate := wins / maxi(1, games)
			row += " %d%% |" % int(round(rate * 100.0))
			if rate > top: top = rate; best = tname
		best_count[best] = int(best_count.get(best, 0)) + 1
		say(row + " %s |" % best)
	say("")
	say("各喂法当“最好”的次数：" + "、".join(best_count.keys().map(func(k): return "%s %d" % [k, best_count[k]])))

func _tiers(rounds: int) -> void:
	say("## 难度档标定（刚抓的同种同级野虫 vs 该档对手；%d 级；每种 %d×2 局）" % [LEVEL, rounds])
	say("")
	var names := ["七星瓢虫", "铃虫", "菜粉蝶", "日本弓背蚁", "无霸勾蜓", "大刀螳螂", "日本独角仙", "蝇虎", "日本蜜蜂", "赤条蝽"]
	var line := "| 档 | 胜率 | 档案里的目标 |"
	say(line); say("|---|---|---|")
	var target := {1: "约 90%", 2: "约 70%", 3: "约 40%", 4: "约 20%", 5: "约 2%", 6: "打不过"}
	for tier in range(1, 11):
		var wins := 0.0; var games := 0
		for n in names.size():
			var id := str(s.InsectLife.Catalog.species_id(names[n]))
			var wild = s._rival_actor(id, LEVEL, "tier_wild", "tier_wild|%s" % names[n])
			var rival = s._duel_actor([id, LEVEL], tier, "tier|%s|%d" % [names[n], tier])
			if wild.is_empty() or rival.is_empty(): continue
			var me: Dictionary = wild.actor; me["name"] = names[n]; me["tag"] = "wild"
			var them: Dictionary = rival.actor; them["name"] = names[n]; them["tag"] = "tier"
			var r := series(me, them, rounds, tier * 101 + n, {})
			wins += r[0]; games += r[1]
		say("| %d | %d%% | %s |" % [tier, int(round(100.0 * wins / maxi(1, games))), target.get(tier, "打不过（要培养）")])

## 打法克制圈（用户 2026-11-09 改定的四种打法）：同一种虫练成四种打法、配对应的喂法，互相对打（系、被动、体型都一样）。
const CYCLE_BUILDS := {
	"稳守": {"tactic": "guard", "feed": {"防御": 15, "血量": 15}},
	"游击": {"tactic": "skirmish", "feed": {"速度": 15, "敏捷": 15}},
	"缠斗": {"tactic": "grapple", "feed": {"耐久": 30}},
	"猛攻": {"tactic": "assault", "feed": {"攻击": 15, "敏捷": 15}},
}
const CYCLE_SPECIES := ["日本独角仙", "锯锹形虫", "大刀螳螂", "铃虫", "大紫蛱蝶", "无霸勾蜓", "大胡蜂", "蝇虎", "七星瓢虫", "盲蛛", "鼠妇", "日本弓背蚁"]
var same_feed := false ## cycle_same：四种打法都按“平均”喂法，只看打法本身
func build(name: String, kind: String, tag: String) -> Dictionary:
	var f := fighter(name, TEMPLATES["平均"] if same_feed else CYCLE_BUILDS[kind].feed, tag)
	f["tactic"] = {"id": CYCLE_BUILDS[kind].tactic, "skill": 1.0}
	return f
func _cycle(rounds: int) -> void:
	var kinds := CYCLE_BUILDS.keys()
	var cell := {}; var total := {}; var agg := {}
	for n in CYCLE_SPECIES.size():
		var builds := {}
		for k in kinds: builds[k] = build(CYCLE_SPECIES[n], k, k)
		for i in kinds.size():
			for j in range(i + 1, kinds.size()):
				var r := series(builds[kinds[i]], builds[kinds[j]], rounds, n * 97 + i * 7 + j, agg)
				for pair in [[kinds[i], kinds[j], r[0]], [kinds[j], kinds[i], r[1] - r[0]]]:
					var key: String = pair[0] + ">" + pair[1]
					cell[key] = [float(cell.get(key, [0.0, 0])[0]) + pair[2], int(cell.get(key, [0.0, 0])[1]) + r[1]]
					total[pair[0]] = [float(total.get(pair[0], [0.0, 0])[0]) + pair[2], int(total.get(pair[0], [0.0, 0])[1]) + r[1]]
	say("## 打法克制圈（同种虫练成不同打法互打：%d 种虫 × 每对 %d×2 局；熟练度满，喂 30 次%s）" % [CYCLE_SPECIES.size(), rounds, "，四种打法喂法相同（平均）" if same_feed else "，各按本打法喂"])
	say("")
	say("| 行打列 | " + " | ".join(kinds) + " | 总胜率 |")
	say("|---|" + "---|".repeat(kinds.size() + 1))
	for x in kinds:
		var row := "| **%s** |" % x
		for y in kinds:
			if x == y: row += " — |"; continue
			var c: Array = cell.get(x + ">" + y, [0.0, 0])
			row += " %d%% |" % int(round(100.0 * c[0] / maxi(1, c[1])))
		var tt: Array = total.get(x, [0.0, 0])
		say(row + " **%d%%** |" % int(round(100.0 * tt[0] / maxi(1, tt[1]))))
	_summary(agg)

## 属性敏感度（2026-11-09 主管要的现状分析）：同一只虫对它自己（镜像），只把一方的某项改掉，看那一方胜率变多少。
const PROBE := ["七星瓢虫", "铃虫", "菜粉蝶", "日本弓背蚁", "无霸勾蜓", "大刀螳螂", "日本独角仙", "蝇虎", "日本蜜蜂", "锯锹形虫", "大胡蜂", "大紫蛱蝶"]
func _mirror(edit: Callable, rounds: int, salt: int) -> Dictionary:
	var wins := 0.0; var games := 0; var backs := 0.0; var hits := 0.0; var atk := [0.0, 0.0]; var whiff := [0.0, 0.0]
	for n in PROBE.size():
		var base := fighter(PROBE[n], {}, "a")
		var me: Dictionary = base.duplicate(true)
		var them: Dictionary = base.duplicate(true)
		edit.call(me, them)
		for r in rounds:
			for swap in [false, true]:
				var snap := play(them if swap else me, me if swap else them, 5003 + r * 7919 + n * 31 + salt)
				if snap.is_empty(): continue
				var mine := 1 if swap else 0
				games += 1
				var w := str(snap.result.winner)
				if w == "draw": wins += 0.5
				elif w == ("R" if swap else "L"): wins += 1.0
				var t: Dictionary = snap.tally[mine]; var u: Dictionary = snap.tally[1 - mine]
				backs += float(t.backs); hits += float(t.hits)
				atk[0] += float(t.attacks); atk[1] += float(u.attacks)
				whiff[0] += float(t.whiffs) + float(t.evaded); whiff[1] += float(u.whiffs) + float(u.evaded)
	return {"rate": wins / maxi(1, games), "games": games, "back": backs / maxf(1.0, hits), "pace": atk[0] / maxf(1.0, atk[1]),
		"my_miss": whiff[0] / maxf(1.0, atk[0]), "their_miss": whiff[1] / maxf(1.0, atk[1])}

func _sensitivity(rounds: int) -> void:
	say("## 属性敏感度（%d 级，%d 种虫各自镜像对打，每种 %d×2 局；只改一方）" % [LEVEL, PROBE.size(), rounds])
	say("")
	say("| 改动 | 改动方胜率 | 改动方背击占命中 | 出手次数比 | 改动方落空率 | 对方落空率 |")
	say("|---|---|---|---|---|---|")
	var row := func(label: String, r: Dictionary) -> void:
		say("| %s | %d%% | %.1f%% | %.2f | %.0f%% | %.0f%% |" % [label, int(round(100.0 * r.rate)), 100.0 * r.back, r.pace, 100.0 * r.my_miss, 100.0 * r.their_miss])
	row.call("不改（对照）", _mirror(func(m, t): pass, rounds, 0))
	for attr in ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]:
		row.call(attr + " +20%", _mirror(func(m, t): m.stats[attr] *= 1.2, rounds, attr.length()))
	for k in [1.05, 1.10, 1.14, 1.16, 1.20, 1.30, 1.50, 2.00]:
		row.call("速度 ×%.2f" % k, _mirror(func(m, t): m.stats["速度"] *= k, rounds, int(k * 100)))
	for k in [1.5, 2.0]:
		row.call("敏捷 ×%.1f" % k, _mirror(func(m, t): m.stats["敏捷"] *= k, rounds, int(k * 10) + 1))
		row.call("耐久 ×%.1f" % k, _mirror(func(m, t): m.stats["耐久"] *= k, rounds, int(k * 10) + 2))
	# 系别克制：改动方的系和所有属性招都换成克对方的系（对方的招打它 ×0.67，它的招打对方 ×1.5）。
	row.call("系别克制对方", _mirror(func(m, t):
		var beat := {"甲": "毒", "刃": "甲", "翅": "刃", "毒": "翅"}
		m.element = beat[t.element]
		for k in m.skills:
			if k.has("element") and k.element != "neutral": k.element = m.element, rounds, 77))
	row.call("被动换成无（对方照旧）", _mirror(func(m, t): m.passive = "none", rounds, 78))
	say("")
	say("## 五档体型（同一只虫复制成不同体型，行是小的一方）")
	say("")
	var sizes := [0.55, 0.75, 1.0, 1.25, 1.5]
	var names := {0.55: "特小", 0.75: "小", 1.0: "中", 1.25: "大", 1.5: "特大"}
	say("| 小 \\ 大 | " + " | ".join(sizes.slice(1).map(func(x): return names[x])) + " |")
	say("|---|" + "---|".repeat(sizes.size() - 1))
	for i in sizes.size() - 1:
		var line := "| %s |" % names[sizes[i]]
		for j in range(1, sizes.size()):
			if j <= i: line += " — |"; continue
			var small: float = sizes[i]; var big: float = sizes[j]
			line += " %d%% |" % int(round(100.0 * _mirror(func(m, t): m.size = small; t.size = big, rounds, i * 10 + j).rate))
		say(line)

## 难度档系数扫描：1～5 档各试几个系数（_duel_actor 的 factor 参数只给标定用），看刚抓的同种同级野虫的胜率落在哪。
const SWEEP := {1: [0.86, 0.89, 0.92], 2: [0.93, 0.96, 0.99], 3: [0.98, 1.01, 1.04, 1.06], 4: [1.03, 1.06, 1.09], 5: [1.13, 1.18, 1.22]}
func _sweep(rounds: int) -> void:
	say("## 难度档系数扫描（%d 级；16 种野虫各 %d×2 局）" % [LEVEL, rounds])
	say("")
	say("| 档 | 系数 | 野虫胜率 |"); say("|---|---|---|")
	var names := ["七星瓢虫", "铃虫", "菜粉蝶", "日本弓背蚁", "无霸勾蜓", "大刀螳螂", "日本独角仙", "蝇虎", "日本蜜蜂", "赤条蝽", "东亚飞蝗", "鼠妇", "油蝉", "盲蛛", "稻蝗", "星天牛"]
	for tier in SWEEP:
		for factor in SWEEP[tier]:
			var wins := 0.0; var games := 0
			for n in names.size():
				var id := str(s.InsectLife.Catalog.species_id(names[n]))
				var wild = s._rival_actor(id, LEVEL, "tier_wild", "tier_wild|%s" % names[n])
				var rival = s._duel_actor([id, LEVEL], tier, "tier|%s|%d" % [names[n], tier], factor)
				if wild.is_empty() or rival.is_empty(): continue
				var me: Dictionary = wild.actor; me["name"] = names[n]; me["tag"] = "wild"
				var them: Dictionary = rival.actor; them["name"] = names[n]; them["tag"] = "tier"
				var r := series(me, them, rounds, tier * 101 + n, {})
				wins += r[0]; games += r[1]
			say("| %d | %.2f | %d%% |" % [tier, factor, int(round(100.0 * wins / maxi(1, games)))])

func _chunks(rounds: int) -> void:
	say("## 加速、跳过与正常播放一致性（%d 场）" % rounds)
	var names := ["锯锹形虫", "大紫蛱蝶", "大胡蜂", "大刀螳螂", "蝇虎", "七星瓢虫", "熔岩甲", "稻蝗", "铃虫", "水晶蝶"]
	var same := 0
	for n in rounds:
		var a := fighter(names[n % names.size()], {}, "x"); var b := fighter(names[(n * 3 + 1) % names.size()], {}, "y")
		if a.name == b.name: b = fighter(names[(n + 5) % names.size()], {}, "y")
		var outs := []
		for step in [0.01, 0.1, 0.37, 60.0, -1.0]:
			var l := a.duplicate(true); var r := b.duplicate(true)
			l.id = "L"; r.id = "R"
			for x in [l, r]: x.erase("name"); x.erase("tag")
			var arena = Arena.new(); arena.configure(l, r, Config.arena(), 9000 + n)
			var rng := RandomNumberGenerator.new(); rng.seed = n
			var log := []
			while arena.snapshot().result.is_empty():
				var d: float = step if step > 0.0 else rng.randf_range(0.001, 0.25)
				log.append_array(arena.advance(d).events)
			var snap = arena.snapshot()
			outs.append(JSON.stringify([snap.result, snap.tally, snap.moments, log, Insight.report(snap)]))
		if outs.all(func(o): return o == outs[0]): same += 1
		else: say("不一致：第 %d 场 %s 对 %s" % [n, a.name, b.name])
	say("完全一致 %d / %d 场（结果、每一条事件、战况统计、关键时刻、战后说明逐字比较）" % [same, rounds])
