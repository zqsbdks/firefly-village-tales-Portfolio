extends "res://tools/test/battle_depth_sim.gd"
## 每项喂养加成上限的扫描（2026-11-10，主管定“保留每点 = 本种中间值的 2%，另加每项同一个上限”）。
## 做法照斗虫深度模拟的喂养模板对比（battle_depth_sim.gd 的 feeding）：7 级、属性总量 185、喂 30 点；
## 每项最多喂 cap 点，喂法里超出上限的点挪到其余几项平均分（每项也不超过上限）。代表虫的对手也按同一上限喂。
## 用法：Godot --headless --path . -s tools/test/feed_cap_sim.gd -- <上限点数> [每对局数] [输出文件]
const SAMPLE := ["锯锹形虫", "日本独角仙", "大紫蛱蝶", "大胡蜂", "大刀螳螂", "蝇虎", "七星瓢虫"]
const ALL_ATTRS := ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cap := float(args[0]) if args.size() > 0 else 30.0
	var rounds := int(args[1]) if args.size() > 1 else 2
	var file := args[2] if args.size() > 2 else ""
	s = Session.new(); s.configure_map("clear_farm")
	var t0 := Time.get_ticks_msec()
	_capped_feeding(cap, rounds)
	say("（用时 %.0f 秒）" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if file != "":
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_string("\n".join(out_lines) + "\n")
	quit()

## 按上限改喂法：每项最多 cap 点，多出的平均挪到没到上限的其余几项。
static func capped(feed: Dictionary, cap: float) -> Dictionary:
	var out := {}
	var left := 0.0
	for attr in feed:
		out[attr] = minf(float(feed[attr]), cap)
		left += float(feed[attr]) - out[attr]
	var rest := ALL_ATTRS.filter(func(a): return not feed.has(a))
	while left > 0.001 and not rest.is_empty():
		var share := left / rest.size()
		var full := []
		for attr in rest:
			var add := minf(share, cap - float(out.get(attr, 0.0)))
			out[attr] = float(out.get(attr, 0.0)) + add
			left -= add
			if float(out[attr]) >= cap - 0.001: full.append(attr)
		rest = rest.filter(func(a): return not a in full)
		if full.is_empty(): break
	return out

func _capped_feeding(cap: float, rounds: int) -> void:
	var pool := []
	for kind in ARCHETYPES:
		for name in ARCHETYPES[kind].species:
			var f := fighter(name, capped(ARCHETYPES[kind].feed, cap), kind)
			if not f.is_empty(): pool.append(f)
	say("## 每项喂养上限 %.0f 点（%.0f%%）：喂养模板对比（%d 级、总量 %.0f、喂 %d 点；对手同一上限；每对 %d×2 局）" % [cap, cap * 2.0, LEVEL, BUDGET, FEEDS, rounds])
	say("")
	var tnames := TEMPLATES.keys()
	say("| 虫 | " + " | ".join(tnames) + " | 最好的喂法 |")
	say("|---|" + "---|".repeat(tnames.size() + 1))
	var best_count := {}
	for name in SAMPLE:
		var row := "| %s |" % name
		var best := ""; var top := -1.0
		for tname in tnames:
			var me := fighter(name, capped(TEMPLATES[tname], cap), "test")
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
	say("喂法实际加点：" + "；".join(tnames.map(func(t): var c := capped(TEMPLATES[t], cap); return t + " " + "、".join(ALL_ATTRS.filter(func(a): return float(c.get(a, 0.0)) > 0.0).map(func(a): return "%s %.1f" % [a, float(c[a])])))))
