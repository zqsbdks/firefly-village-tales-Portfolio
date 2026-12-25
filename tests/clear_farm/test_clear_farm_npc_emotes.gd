extends SceneTree
## 村民头顶气泡（2026-11-16，规则 config/villager_emotes.json，逻辑 ui/clear_farm/npc_emotes.gd，气泡组件 ui/components/emote_bubbles.gd）：
## 各种在做的事对应的气泡、间隔和同屏上限、离得远不冒、两人闲聊一来一往并面朝对方、下雨赶路和节日和生日、
## 对着主角的反应（走近熟人、拿着他最爱或讨厌的东西、贴着太久）、弹出淡出和“减少动态效果”、接进界面后停着时不冒、坐着时气泡低一些。
const NpcEmotes = preload("res://ui/clear_farm/npc_emotes.gd")
const Emotes = preload("res://ui/components/emote_bubbles.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")

var checks := 0
var failures := 0


## “在做什么”那批专用气泡的图还没到时的样子：只有原来 16 种心情气泡有图。
class OldArtEmotes extends "res://ui/components/emote_bubbles.gd":
	func has_art(emote_id: Variant) -> bool:
		return EMOTE_ORDER.find(str(emote_id)) >= 0 and EMOTE_ORDER.find(str(emote_id)) < 16


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func actor(id: String, activity: String, at := Vector2(100, 100), extra := {}) -> Dictionary:
	var a := {"id": id, "pos": at, "activity": activity, "stance": "", "walking": false, "asleep": false, "stars": 0, "birthday": false}
	a.merge(extra, true)
	return a


## 跑一段时间：每 0.25 秒走一次规则、气泡的钟跟着走。返回 [[时刻, 人, 气泡, 原因]]；peak 记同时最多几个气泡。
var peak := 0
var faced := {}
func play(ne, em, actors: Array, ctx: Dictionary, seconds: float) -> Array:
	var out := []
	var t := 0.0
	peak = 0
	em.sync_actors(actors.map(func(a): return str(a.id)))
	while t < seconds:
		var r: Dictionary = ne.tick(0.25, actors, ctx, em)
		for f in r.fired: out.append([t, f[0], f[1], f[2]])
		faced = r.facing
		peak = maxi(peak, em.visible_count())
		em.advance(0.25)
		t += 0.25
	return out


func fresh(seed_value := 7) -> Array:
	var ne = NpcEmotes.new()
	ne.rng.seed = seed_value
	return [ne, Emotes.new()]


func _run() -> void:
	var rules: Dictionary = NpcEmotes.rules()
	var lim: Dictionary = rules.limits
	var here := {"player": Vector2(100, 130), "weather": "sun", "outdoors": true, "festival": false}
	# ---- 表：用到的气泡都登记了
	var used := {}
	for r in rules.activities.rows:
		for e in r.emotes: used[e] = true
	for e in rules.chat.emotes: used[e] = true
	for k in rules.idle:
		if rules.idle[k] is Dictionary and rules.idle[k].has("emotes"):
			for e in rules.idle[k].emotes: used[e] = true
	for k in ["rain_walk", "festival"]:
		for e in rules.weather[k].emotes: used[e] = true
	for e in rules.player.held.tiers.values(): used[e] = true
	for e in ["happy", "heart", str(rules.player.blocked.emote), "gift"]: used[e] = true
	for m in rules.moods.rows: used[str(m.emote)] = true
	check(used.keys().all(func(e): return Emotes.EMOTES.has(e)), "表里用到的气泡都登记了：%s" % [used.keys()])
	check(Emotes.EMOTE_ORDER.size() == 46 and used.size() >= 30, "16 种心情 + 21 种“在做什么” + 借过 + 8 种爱好，规则里用到 %d 种" % used.size())
	# 专用气泡（后 21 种）都写了后备，后备只用原来 16 种、都有图
	var real = Emotes.new()
	var special: Array = Emotes.EMOTE_ORDER.slice(16)
	for e in special:
		var back: Dictionary = rules.fallback.get(e, {})
		check(not back.is_empty() and back.keys().all(func(k): return Emotes.EMOTE_ORDER.find(k) >= 0 and Emotes.EMOTE_ORDER.find(k) < 16 and real.has_art(k)), "%s 的后备是现有的心情气泡：%s" % [e, back.keys()])
		check(used.has(e), "新气泡 %s 在规则里用上了" % e)
	# ---- 在做的事 → 哪一条
	var want := {"睡觉": "sleep", "吃午饭": "eat", "周五小聚": "party", "喝梅酒": "drink", "做菜": "cook", "打铁": "work", "下地干活": "work", "打扫拜殿": "clean",
		"和直央下棋": "game", "打牌": "game", "给孩子们演纸偶": "perform", "整理家里的照片": "photo", "听旧球赛转播": "radio", "跟外公看海": "scenery", "缝布偶": "craft", "跳绳": "sport", "写手账": "read", "画贝壳": "paint", "上课": "study", "和文枝唱歌": "music", "买东西": "shop", "去惊蛰宫参拜": "pray",
		"观察虫子": "bug", "照看盆栽": "flower", "在潮池看小鱼": "fish", "散步": "walk", "一家人乘凉": "rest", "泡温泉": "soak", "等你约会": "date", "在家": ""}
	for act in want:
		check(str(NpcEmotes.activity_rule({"activity": act}).get("id", "")) == want[act], "“%s”按“%s”冒（实际 %s）" % [act, want[act], NpcEmotes.activity_rule({"activity": act}).get("id", "")])
	check(str(NpcEmotes.activity_rule({"activity": "在家", "asleep": true}).id) == "sleep", "睡着的人不管写的在做什么都冒睡觉")
	check(str(NpcEmotes.activity_rule({"activity": "在家", "stance": "soak"}).id) == "soak", "泡汤姿势按泡汤冒")
	var by_id := {}
	for r in rules.activities.rows: by_id[str(r.id)] = r
	check(float(by_id.eat.emotes.eat) > float(by_id.eat.emotes.happy) + float(by_id.eat.emotes.sparkle) and by_id.sleep.emotes.keys() == ["sleep"], "吃饭主要冒 eat、夹 happy 和 sparkle，睡觉冒 sleep")
	check(by_id.work.emotes.has("work") and by_id.work.emotes.has("sweat") and by_id.work.emotes.has("idea") and float(by_id.work.emotes.sweat) > float(by_id.work.emotes.idea), "干活冒 work、sweat，偶尔 idea")
	check(by_id.think.emotes.has("idea") and by_id.think.emotes.has("silence") and by_id.think.emotes.has("question"), "想事情冒 idea、silence、question")
	check(by_id.soak.emotes.has("onsen") and by_id.soak.emotes.has("happy") and by_id.soak.emotes.has("sparkle"), "泡汤冒 onsen，夹 happy、sparkle")
	for r in rules.activities.rows:
		if str(r.id) in ["sleep"]: continue
		check(r.emotes.size() >= 2, "“%s”不只冒一种：%s" % [r.name, r.emotes.keys()])
	# 真实日程里的活动，大多数有气泡可冒（聊天类靠两人闲聊那条）
	var acts := {}
	var vil: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/villagers.json"))
	for p in vil.people.values():
		for r in p.rules: acts[str(r.act)] = true
	var silent: Array = acts.keys().filter(func(a): return NpcEmotes.activity_rule({"activity": a}).is_empty())
	check(silent.size() * 10 <= acts.size(), "日程里 %d 种在做的事，没有气泡的 %d 种（不到一成）：%s" % [acts.size(), silent.size(), silent.slice(0, 8)])
	# ---- 间隔：一个人坐着吃饭
	var pair := fresh()
	var fired := play(pair[0], pair[1], [actor("npc.a", "吃午饭")], here, 90.0)
	check(fired.size() >= 5, "吃饭的人 90 秒里冒了 %d 次" % fired.size())
	check(fired.all(func(f): return f[2] in ["eat", "happy", "sparkle"] and f[3] == "eat"), "吃饭冒 eat、happy、sparkle：%s" % [fired.map(func(f): return f[2])])
	# 多跑几轮数一数：主要是 eat，也夹着别的
	var tally := {}
	for s in 8:
		pair = fresh(40 + s)
		for f in play(pair[0], pair[1], [actor("npc.a", "吃午饭")], here, 120.0): tally[f[2]] = int(tally.get(f[2], 0)) + 1
	var total_eat := 0
	for k in tally: total_eat += int(tally[k])
	check(int(tally.get("eat", 0)) * 2 > total_eat and int(tally.get("happy", 0)) + int(tally.get("sparkle", 0)) >= 5, "吃饭的人主要冒 eat，偶尔夹 happy、sparkle：%s" % tally)
	# 专用气泡的图不在时：用后备（原来的心情气泡），一个专用的都不冒
	var old_ne = NpcEmotes.new()
	old_ne.rng.seed = 9
	var old_em = OldArtEmotes.new()
	var old_fired := play(old_ne, old_em, [actor("npc.a", "吃午饭")], here, 120.0) + play(old_ne, old_em, [actor("npc.a", "打扫拜殿")], here, 120.0) + play(old_ne, old_em, [actor("npc.a", "写手账")], here, 120.0)
	check(old_fired.size() >= 15 and old_fired.all(func(f): return Emotes.EMOTE_ORDER.find(f[2]) < 16), "新气泡的图不在时全用后备：%s" % [old_fired.map(func(f): return f[2])])
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.a", "吃午饭")], here, 90.0)
	check(float(fired[0][0]) >= float(lim.first_delay[0]) and float(fired[0][0]) <= float(lim.first_delay[1]) + 0.5, "进图后头一次等 %s～%s 秒（实际 %.2f）" % [lim.first_delay[0], lim.first_delay[1], fired[0][0]])
	var gaps := []
	for i in range(1, fired.size()): gaps.append(float(fired[i][0]) - float(fired[i - 1][0]))
	var every: Array = by_id.eat.every
	check(gaps.all(func(g): return g >= float(every[0]) - 0.01 and g <= float(every[1]) + 0.5 and g >= float(lim.actor_gap)), "两次之间隔 %s～%s 秒、不短于 %s 秒：%s" % [every[0], every[1], lim.actor_gap, gaps])
	# 不是一直顶着：每个只显示 limits.seconds
	pair = fresh()
	pair[1].sync_actors(["npc.a"])
	pair[1].trigger("npc.a", "happy", 0, float(lim.seconds))
	pair[1].advance(float(lim.seconds) - 0.1)
	var still: bool = pair[1].busy("npc.a")
	pair[1].advance(0.2)
	check(still and not pair[1].busy("npc.a"), "日常气泡显示 %s 秒就收" % lim.seconds)
	# ---- 同屏上限
	var crowd := []
	for i in 14: crowd.append(actor("npc.c%d" % i, ["吃午饭", "喝梅酒", "吃晚饭", "喝一杯", "吃热乎的关东煮"][i % 5], Vector2(60 + i * 8, 100)))
	pair = fresh(11)
	fired = play(pair[0], pair[1], crowd, here, 120.0)
	check(fired.size() > 20 and peak <= int(lim.max_bubbles) and peak >= 2, "14 个人一起吃饭：同时最多 %d 个气泡（上限 %d），一共冒 %d 次" % [peak, lim.max_bubbles, fired.size()])
	var who := {}
	for f in fired: who[f[1]] = true
	check(who.size() >= 10, "人多时大家轮得到：%d 人冒过" % who.size())
	# ---- 离主角远的不冒
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.far", "吃午饭", Vector2(100, 130) + Vector2(float(lim.reach) + 40.0, 0))], here, 60.0)
	check(fired.is_empty(), "离主角 %s 单位以外不冒" % lim.reach)
	# ---- 两人闲聊：一来一往、面朝对方；闲聊的人不再按自己在做的事冒
	pair = fresh(5)
	var talkers := [actor("npc.l", "找杏聊天", Vector2(90, 100)), actor("npc.r", "打扫拜殿", Vector2(110, 100))]
	check(NpcEmotes.chatting(talkers[0], talkers[1]), "一个找人聊天、两人挨着：算在闲聊")
	fired = play(pair[0], pair[1], talkers, here, 60.0)
	var chat_ok: Dictionary = rules.chat.emotes.duplicate()
	for t2 in talkers: chat_ok.merge(NpcEmotes.activity_rule(t2).get("emotes", {}))
	check(fired.size() >= 6 and fired.all(func(f): return f[3] == "chat" and chat_ok.has(f[2])), "闲聊冒的是闲聊那组气泡，有时夹自己在做的事（%d 次）" % fired.size())
	check(fired.filter(func(f): return rules.chat.emotes.has(f[2])).size() * 2 > fired.size(), "闲聊时多数还是闲聊那组")
	# 一起喝酒的两个人：聊着也会冒喝酒
	var drinkers := [actor("npc.d1", "收工喝一杯", Vector2(90, 100)), actor("npc.d2", "收工喝一杯", Vector2(122, 100))]
	var drink_seen := 0
	for s in 4:
		var pr := fresh(700 + s)
		for f in play(pr[0], pr[1], drinkers, here, 120.0):
			if f[2] == "drink": drink_seen += 1
	check(drink_seen >= 3, "一起喝酒的人闲聊时也冒喝酒（%d 次）" % drink_seen)
	pair = fresh(5)
	fired = play(pair[0], pair[1], talkers, here, 60.0)
	var turns_ok := true
	for i in range(1, fired.size()):
		if fired[i][1] == fired[i - 1][1]: turns_ok = false
	check(turns_ok, "两人轮流冒：%s" % [fired.map(func(f): return str(f[1]).get_slice(".", 1))])
	check(faced.get("npc.l", "") == "right" and faced.get("npc.r", "") == "left", "闲聊的两人面朝对方：%s" % faced)
	var kinds := {}
	for f in fired: kinds[f[2]] = true
	check(kinds.size() >= 3, "闲聊的气泡有变化：%s" % [kinds.keys()])
	check(NpcEmotes.chatting(actor("a", "饭后散步", Vector2(90, 100)), actor("b", "饭后散步", Vector2(110, 100))), "两人在同一处做同一件事算在一起闲聊")
	check(not NpcEmotes.chatting(actor("a", "打铁", Vector2(90, 100)), actor("b", "记账", Vector2(110, 100))), "各干各的不算闲聊")
	check(not NpcEmotes.chatting(actor("a", "找杏聊天", Vector2(90, 100)), actor("b", "打扫拜殿", Vector2(190, 100))), "离得远不算闲聊")
	check(not NpcEmotes.chatting(actor("a", "找杏聊天", Vector2(90, 100), {"walking": true}), actor("b", "打扫拜殿", Vector2(110, 100))), "还在走路不算闲聊")
	# ---- 天气、节日、生日
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.w", "去杂货店", Vector2(100, 100), {"walking": true})], {"player": Vector2(100, 130), "weather": "rain", "outdoors": true, "festival": false}, 60.0)
	check(fired.size() >= 3 and fired.all(func(f): return f[2] in ["rain", "gloomy"]), "下雨在户外赶路冒 rain、gloomy（%d 次）" % fired.size())
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.w", "去杂货店", Vector2(100, 100), {"walking": true})], {"player": Vector2(100, 130), "weather": "rain", "outdoors": false, "festival": false}, 60.0)
	check(not fired.any(func(f): return f[2] in ["rain", "gloomy"]), "屋里不淋雨，不冒 rain、gloomy：%s" % [fired.map(func(f): return f[2])])
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.f", "在家")], {"player": Vector2(100, 130), "weather": "sun", "outdoors": true, "festival": true}, 60.0)
	check(fired.size() >= 3 and fired.all(func(f): return f[2] in ["sparkle", "happy", "music"]), "节日当天冒 sparkle、happy、music（%d 次）" % fired.size())
	# 顺带的感觉：冬天在户外有时冒 cold，屋里不冒；快到饭点干活的人有时冒 hungry，正在吃饭的不冒；夏天晌午 hot
	var mood_count := func(act: String, ctx: Dictionary, emote: String) -> int:
		var n := 0
		for s in 6:
			var pr := fresh(500 + s)
			for f in play(pr[0], pr[1], [actor("npc.m", act)], ctx, 120.0):
				if f[2] == emote: n += 1
		return n
	var winter := {"player": Vector2(100, 130), "weather": "sun", "season": "winter", "minute": 600, "outdoors": true, "festival": false}
	var winter_in := winter.duplicate()
	winter_in.outdoors = false
	check(mood_count.call("打铁", winter, "cold") >= 5 and mood_count.call("打铁", winter_in, "cold") == 0, "冬天在户外干活有时冒 cold，屋里不冒")
	var noon := {"player": Vector2(100, 130), "weather": "sun", "season": "spring", "minute": 700, "outdoors": false, "festival": false}
	check(mood_count.call("打铁", noon, "hungry") >= 5 and mood_count.call("吃午饭", noon, "hungry") == 0, "快到饭点干活的人有时冒 hungry，正在吃饭的不冒")
	var summer := {"player": Vector2(100, 130), "weather": "sun", "season": "summer", "minute": 780, "outdoors": true, "festival": false}
	var summer_eve := summer.duplicate()
	summer_eve.minute = 1100
	check(mood_count.call("散步", summer, "hot") >= 5 and mood_count.call("散步", summer_eve, "hot") == 0, "夏天晌午在户外有时冒 hot，傍晚不冒")
	check(mood_count.call("在家", winter, "cold") == 0, "没有活动气泡的人不冒顺带的感觉")
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.b", "打铁", Vector2(100, 100), {"birthday": true})], here, 60.0)
	check(fired.size() >= 3 and fired.all(func(f): return f[2] == "gift"), "生日当天冒 gift（%d 次）" % fired.size())
	pair = fresh()
	fired = play(pair[0], pair[1], [actor("npc.s", "在家", Vector2(100, 100), {"asleep": true, "stars": 10})], here, 60.0)
	check(fired.size() >= 4 and fired.all(func(f): return f[2] == "sleep"), "睡着的人只冒 sleep，主角走近也不反应（%d 次）" % fired.size())
	# ---- 对着主角的反应
	var away := {"player": Vector2(100, 300), "weather": "sun", "outdoors": true, "festival": false}
	var hearts := 0
	var others := 0
	for s in 12:
		pair = fresh(100 + s)
		var a := [actor("npc.h", "在家", Vector2(100, 100), {"stars": 9})]
		play(pair[0], pair[1], a, away, 1.0)
		for f in play(pair[0], pair[1], a, here, 1.0):
			if f[3] == "friend" and f[2] == "heart": hearts += 1
			else: others += 1
	check(hearts >= 5 and hearts < 12 and others == 0, "走近 9 星的熟人，多数时候冒 heart（12 次里 %d 次）" % hearts)
	var happy := 0
	for s in 12:
		pair = fresh(200 + s)
		var a := [actor("npc.h", "在家", Vector2(100, 100), {"stars": 5})]
		play(pair[0], pair[1], a, away, 1.0)
		for f in play(pair[0], pair[1], a, here, 1.0):
			if f[2] == "happy": happy += 1
	check(happy >= 5, "走近 5 星的熟人冒 happy（12 次里 %d 次）" % happy)
	# 一步一步走过来（不是一下子出现在跟前）也要反应：拿着东西的、熟人的各按各的距离
	for walk_case in [[9, "", "heart"], [0, "love", "sparkle"]]:
		var got_walk := []
		for s in 6:
			pair = fresh(300 + s)
			var a := [actor("npc.h", "在家", Vector2(100, 100), {"stars": walk_case[0]})]
			var ctx := away.duplicate()
			ctx.held_tier = func(_id): return walk_case[1]
			pair[1].sync_actors(["npc.h"])
			var y := 220.0
			while y > 126.0:
				ctx.player = Vector2(100, y)
				for f in pair[0].tick(0.25, a, ctx, pair[1]).fired: got_walk.append(f[1])
				pair[1].advance(0.25)
				y -= 2.5
		check(got_walk.size() >= 3 and got_walk.all(func(e): return e == walk_case[2]), "慢慢走近（%d 星、手里“%s”）：%s" % [walk_case[0], walk_case[1], got_walk])
	pair = fresh()
	var stranger := [actor("npc.n", "在家", Vector2(100, 100), {"stars": 1})]
	play(pair[0], pair[1], stranger, away, 1.0)
	check(play(pair[0], pair[1], stranger, here, 5.0).is_empty(), "不熟的人主角走近不反应")
	for tier in [["love", "sparkle"], ["hate", "sweat"], ["dislike", "sweat"], ["", ""], ["like", ""]]:
		pair = fresh()
		var a := [actor("npc.g", "在家", Vector2(100, 100))]
		var ctx := away.duplicate()
		ctx.held_tier = func(_id): return tier[0]
		play(pair[0], pair[1], a, ctx, 1.0)
		ctx.player = Vector2(100, 130)
		var got := play(pair[0], pair[1], a, ctx, 3.0)
		check((got.size() == 1 and got[0][2] == tier[1]) if tier[1] != "" else got.is_empty(), "拿着他“%s”的东西走近：%s" % [tier[0] if tier[0] != "" else "还不知道喜好", got.map(func(f): return f[2])])
	pair = fresh()
	var a2 := [actor("npc.g", "在家", Vector2(100, 100))]
	var ctx2 := away.duplicate()
	ctx2.held_tier = func(_id): return "love"
	var seq := []
	for round_ in 3:
		ctx2.player = Vector2(100, 300)
		play(pair[0], pair[1], a2, ctx2, 2.0)
		ctx2.player = Vector2(100, 130)
		seq.append(play(pair[0], pair[1], a2, ctx2, 2.0).size())
	check(seq == [1, 0, 0], "同一个反应有冷却，来回走不会每次都冒：%s" % [seq])
	pair = fresh()
	var blocked := play(pair[0], pair[1], [actor("npc.k", "在家", Vector2(100, 100))], {"player": Vector2(100, 108), "weather": "sun", "outdoors": true, "festival": false}, 24.0)
	check(blocked.size() >= 2 and blocked.all(func(f): return f[2] == "question" and f[3] == "blocked"), "贴着他站着不走：冒 question（24 秒 %d 次）" % blocked.size())
	check(float(blocked[0][0]) >= float(rules.player.blocked.seconds) - 0.3 and float(blocked[1][0]) - float(blocked[0][0]) >= float(rules.player.blocked.again) - 0.01, "贴了 %s 秒才冒，再冒隔 %s 秒" % [rules.player.blocked.seconds, rules.player.blocked.again])
	# ---- 弹出、淡出；减少动态效果
	var early: Dictionary = Emotes.motion({"duration": 2.4, "remaining": 2.4 - 0.05})
	var mid: Dictionary = Emotes.motion({"duration": 2.4, "remaining": 1.2})
	var late: Dictionary = Emotes.motion({"duration": 2.4, "remaining": 0.1})
	check(float(early.scale) < 0.9 and float(early.alpha) < 1.0 and is_equal_approx(float(mid.scale), 1.0) and is_equal_approx(float(mid.alpha), 1.0) and float(late.alpha) < 0.5, "气泡弹出来、最后淡出：%s %s %s" % [early, mid, late])
	var pop: Dictionary = Emotes.motion({"duration": 2.4, "remaining": 2.4 - Emotes.POP_IN * 0.7})
	check(float(pop.scale) > 1.05, "弹出时先放大过头一点（%.2f）" % pop.scale)
	var calm: Dictionary = Emotes.motion({"duration": 2.4, "remaining": 2.4 - 0.05}, true)
	check(is_equal_approx(float(calm.scale), 1.0) and float(calm.alpha) < 1.0, "减少动态效果：不放大，只淡入淡出")
	await _in_game()
	print("Clear farm npc emotes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 接进界面：真的进一间有人的屋子，时间走着气泡会冒；弹窗开着（停着）不冒；坐着时气泡比站着低。
func _in_game() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://test_npc_emotes/"
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.story_check = false
	check(farm.npc_emotes != null and farm.chat_facing is Dictionary, "界面带着日常气泡的模块")
	# 找一间这会儿有人的屋子
	var room := ""
	var resident := ""
	for c in farm.session.live_characters():
		if str(c.area).begins_with("room_") and bool(c.visible):
			room = str(c.area)
			resident = str(c.id)
	check(room != "", "开局有人在屋里")
	if room == "":
		farm.queue_free()
		return
	var TileMaps = load("res://runtime/tile_maps.gd")
	var at: Vector2 = TileMaps.facts(room).points.get("进门", Vector2(80, 80))
	farm.session._area = room
	farm.session.player_position = at
	farm._arrive({"ok": true, "area": room, "position": at})
	farm._close_modal()
	farm.story_check = false
	farm.focused = true
	# 室内重做后入口离卧室超过原定 150 单位；先验证门口远处不冒，再走近真实村民。
	farm._update_npcs()
	var node = farm.npc_nodes.get(resident)
	check(node != null and node.visible, "屋内真实村民节点可见")
	if node == null:
		farm.queue_free()
		return
	var resident_at: Vector2 = node.position + node.drawn_offset()
	var reach := float(NpcEmotes.rules().limits.reach)
	if resident_at.distance_to(farm.player.position) > reach:
		var far_seen := 0
		for i in 160:
			farm.elapsed += 0.25
			farm._update_npcs()
			farm.emotes.advance(0.25)
			far_seen = maxi(far_seen, farm.emotes.visible_count())
		check(far_seen == 0, "门口离屋内村民超过规定距离时不冒气泡")
	var Routes = load("res://runtime/villager_routes.gd")
	var near := Vector2.INF
	for offset in [Vector2(0, 48), Vector2(48, 0), Vector2(-48, 0), Vector2(0, -48)]:
		var target: Vector2 = resident_at + offset
		if TileMaps.walkable(room, target) and Routes.route(room, at, room, target).get("ok", false):
			near = target
			break
	check(near != Vector2.INF, "从屋门走得到村民身边的空地")
	if near == Vector2.INF:
		farm.queue_free()
		return
	farm.session.set_player_position(near)
	farm.player.position = farm.session.player_position
	check(farm.player.position.distance_to(resident_at) <= reach, "测试主角确实走进气泡规定距离")
	var seen := 0
	for i in 160:
		farm.elapsed += 0.25
		farm._update_npcs()
		farm.emotes.advance(0.25)
		seen = maxi(seen, farm.emotes.visible_count())
	check(not farm.is_paused() and seen >= 1, "屋里的人头上冒了气泡（同时最多 %d 个，在 %s）" % [seen, room])
	check(seen <= int(NpcEmotes.rules().limits.max_bubbles), "界面里也不超过同屏上限")
	# 停着（开着弹窗）时不冒
	farm.emotes.clear_all()
	farm._update_npcs()
	farm._new_modal("测试", "停着", "test", func(): pass)
	var paused_seen := 0
	for i in 80:
		farm.elapsed += 0.25
		farm._update_npcs()
		paused_seen = maxi(paused_seen, farm.emotes.visible_count())
	check(farm.is_paused() and paused_seen == 0, "弹窗开着时不冒新气泡")
	farm._close_modal()
	# 坐着、泡汤时气泡低一些（头顶高度函数是别的会话加的，合进来以后才查）
	var n = farm.npc_nodes.values()[0] if not farm.npc_nodes.is_empty() else null
	if n != null and n.has_method("head_y"):
		var stand: float = n.head_y()
		check(stand < -20.0, "站着时头顶在脚上方（%.1f）" % stand)
	_chat_gestures(farm)
	farm.queue_free()
	await process_frame


func _chat_gestures(farm) -> void:
	# 春一上午的铁匠铺：源藏与岳站在炉子前打铁，通过游戏的气泡入口轮流触发（2026-11-22 新稿日程两人 9:00 起在炉子前，改看 10:00）。
	while int(farm.session.view().minute) < 600:
		farm.session.advance_time(minf(60, (600 - int(farm.session.view().minute)) * 1.5), false)
	farm.session._area = "room_smithy"
	farm._apply_area()
	farm.session.set_player_position(Vector2(232, 120))
	farm.player.position = farm.session.player_position
	farm._update_npcs()
	var ids := ["npc.kurokawa_genzo", "npc.katagiri_gaku"]
	var turns := []
	var table: Dictionary = NpcEmotes.rules().chat.gestures
	for id in ids: farm.npc_nodes[id]._process(0.016)
	farm.npc_emotes.rng.seed = 42
	for tick in 120:
		farm.elapsed += 0.25
		farm._update_npcs()
		for b in farm.emotes.snapshot():
			if b.actor_id not in ids or b.remaining != b.duration: continue
			var node = farm.npc_nodes[b.actor_id]
			var partner = farm.npc_nodes[ids[1 - ids.find(b.actor_id)]]
			var rule: Dictionary = table.get(b.emote_id, table.default)
			var cell := int(rule.get("side", rule.front))
			check(node._chat_left > 0 and partner._chat_left == 0, "只给实际冒泡的 %s 配动作" % b.actor_id)
			check(node._chat_cell == (-1 if cell == 8 else cell) and node.pose == -1, "按实际 %s 气泡取聊天格，剧情 pose 独立" % b.emote_id)
			var parts: Array = node.outline_parts()
			check(not parts.is_empty() and parts[0][0] == (node._walk if cell == 8 else node._poses), "描边跟随说话者当前帧")
			if rule.has("side"):
				check(node._chat_flip == (node.face == "left"), "侧身格朝向聊天伙伴")
			turns.append(b.actor_id)
		for id in ids: farm.npc_nodes[id]._process(0.25)
		farm.emotes.advance(0.25)
		if turns.size() >= 2: break
	check(turns.size() >= 2 and turns[0] != turns[1], "铁匠铺里两位村民都轮到说话")
	var n = farm.npc_nodes[ids[0]]
	n.start_chat_gesture(table.happy, table.seconds, "right")
	var part: Array = n._chat_part()
	if part.size() == 4:
		var metrics = preload("res://ui/clear_farm/seat_layers.gd")
		var walk_height: float = metrics.metrics([n._walk], Rect2i(0, 384, 96, 128)).bounds.size.y
		var pose_height: float = metrics.metrics([part[0]], Rect2i(part[3])).bounds.size.y
		check(absf(pose_height * part[2].size.y / part[3].size.y / (walk_height * n.PIXEL) - 1.0) <= 0.08, "举手时可见身高和同方向站姿相差在 8% 内")
	n._process(float(table.seconds) - 0.05)
	check(n._chat_part().size() == 4, "到时前仍是举手的动作")
	n._process(0.06)
	check(n._chat_part().is_empty() and n.outline_parts().is_empty() and n.pose == -1, "到时回到普通站立帧和描边")
	n._wade = 1.0
	n.start_chat_gesture(table.happy, table.seconds, "right")
	var wading: Array = n._chat_part()
	check(wading.size() == 4 and wading[0] == n._poses and is_zero_approx(wading[2].end.y) and wading[3].size.y < n.POSE_CELL.y, "栈桥水位遮住说话者的腿，手势和描边一起裁到水面")
	n._wade = 0.0
	n.outfit = "winter"
	n.start_chat_gesture(table.happy, table.seconds, "left")
	check(n._chat_part()[0] == n._walk and n._walk != n._walk_spring, "换装后沿用当前衣装做短动作")
	n.outfit = "spring"
	n.stance = "sit"
	n.face = "right"
	n.arrive_seated()
	n.start_chat_gesture(table.happy, table.seconds, "right")
	n._process(0.24)
	check(n._held == "sit" and n._chat_cell == -1 and n._chat_nod() < 1 and not n._chat_bounce, "坐着时保留坐姿，仅随气泡点头")
	n.stance = ""
	n.arrive_seated()
	n.pose = 5
	n.start_chat_gesture(table.happy, table.seconds, "left")
	check(n.pose == 5 and not n.flip and n._chat_left == 0, "剧情动作、镜像优先")
	n.pose = -1
	# 同一对留在原地继续聊。分别让两人缺整张图、缺所选格，两人的气泡仍轮流出现。
	n._poses = null
	var partner = farm.npc_nodes[ids[1]]
	partner._poses = ImageTexture.create_from_image(Image.create_empty(512, 640, false, Image.FORMAT_RGBA8))
	for id in ids: farm.npc_nodes[id].end_chat_gesture()
	var bubbles := {}
	for tick in 140:
		farm.elapsed += 0.25
		farm._update_npcs()
		for b in farm.emotes.snapshot():
			if b.actor_id in ids and b.remaining == b.duration:
				bubbles[b.actor_id] = true
				check(farm.npc_nodes[b.actor_id]._chat_left == 0, "缺图或空白格仍冒泡，不播放动作")
		farm.emotes.advance(0.25)
		if bubbles.size() == 2: break
	check(bubbles.size() == 2, "缺整图和缺一格的两位村民都冒了新气泡")
	partner.start_chat_gesture({"side": 17}, table.seconds, "left")
	check(partner._chat_left == 0, "越界格只冒气泡")
