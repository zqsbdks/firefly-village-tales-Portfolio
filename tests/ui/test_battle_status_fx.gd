extends SceneTree
## 斗虫：状态在虫身上的效果（2026-11-16 用户：“这只虫子中毒了，身上有没有中毒的效果？……只是一个图标吗？”）。
## 每种状态身上有对应的效果、状态结束后清掉、几种状态同时有时染色只取最要紧的一种且粒子各放各的位置、
## “减少闪烁”“减少动态效果”打开时只留染色和不动的标记、小虫身上的效果不会小到看不见、只改表现不改对局结果。
const Show = preload("res://ui/battle/battle_show.gd")
const Arena = preload("res://core/battle_arena.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Plate = preload("res://ui/battle/battle_plate.gd")
const FX_ART := "res://assets/minigames/battle/fx/"
var checks := 0
var failures := 0
var show
var base: Dictionary


func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: " + label)


func _initialize() -> void: call_deferred("run")


func run() -> void:
	UiMotion.reduced = false
	await setup()
	art_exists()
	poison()
	slow()
	debuff()
	held()
	buff()
	guard()
	evade()
	tired()
	flipped()
	priority()
	cleared()
	calm_modes()
	small_bug()
	downed()
	show.queue_free()
	await process_frame
	await same_result()
	UiMotion.reduced = false
	print("BATTLE_STATUS_FX ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func fighters() -> Array:
	var stats := {"血量": 60, "攻击": 14, "防御": 10, "速度": 20, "敏捷": 30, "耐久": 10}
	return [{"id": "mine", "element": "甲", "stats": stats, "affection": 600, "passive": "none", "skills": []},
		{"id": "theirs", "element": "刃", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}]


func setup() -> void:
	var pair := fighters()
	var arena = Arena.new()
	check(arena.configure(pair[0], pair[1], preload("res://runtime/game_config.gd").arena(), 11).ok, "对局配置成功")
	show = Show.new(); show.size = Vector2(1280, 720); show.sound_enabled = false
	root.add_child(show)
	show.set_venue("practice")
	show.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "螳螂"}, "rigs": {}})
	base = arena.snapshot()
	show.present("battle", base, false, [])
	show.skip_intro()
	for k in 200:
		show._process(0.05)
		if show.phase == "fight" and show.sim_scale() > 0.0: break
	check(show.phase == "fight" and show.rigs.size() == 2, "开打了，两只虫在台上")
	await process_frame


## 给第 side 只虫加上这些状态（effects、ai 里的字段、actor 上的字段），放 frames 帧。
func play(effects: Dictionary = {}, ai: Dictionary = {}, extra: Dictionary = {}, frames: int = 2, side: int = 0) -> void:
	var snap: Dictionary = base.duplicate(true)
	snap.actors[side].effects = effects.duplicate(true)
	for key in ai: snap.actors[side].ai[key] = ai[key]
	for key in extra: snap.actors[side][key] = extra[key]
	for k in frames:
		show.present("battle", snap, false, [])
		show._process(0.05)


func kinds(side: int = 0) -> Array:
	return show._status_marks.get(side, []).map(func(m): return str(m.kind))


## 减速的螺旋、拖影线美术在画，到了几张（2026-11-16 起减速不再放水渍，图到之前只有染色和放慢）。
func slow_art() -> int:
	return ["status_slow", "status_slow_trail"].filter(func(n): return ResourceLoader.exists(FX_ART + n + ".png")).size()


func names(side: int = 0) -> Array:
	return show._status_marks.get(side, []).map(func(m): return str(m.name))


func st(side: int = 0) -> Dictionary: return show._status_state.get(side, {})


func eff(seconds: float = 6.0, multiplier: float = 1.0) -> Dictionary: return {"remaining": seconds, "multiplier": multiplier}


func art_exists() -> void:
	# 2026-11-16 换成美术画的专用图（7 张），不再借招式特效的图。
	for name in ["status_spark", "status_drip", "status_poison", "status_down", "status_bind_silk", "status_bind_jaw", "status_web", "status_shell"]:
		check(ResourceLoader.exists(FX_ART + name + ".png") and load(FX_ART + name + ".png") is Texture2D, "身上效果用的图在、加载得出来：" + name)
		var sheet: Texture2D = load(FX_ART + name + ".png")
		check(sheet != null and sheet.get_width() == sheet.get_height() * 6, "一排 6 帧方格：" + name)
	for name in show.STATUS_STILL: check(int(show.STATUS_STILL[name]) < 6, "不动时停的那一帧在 6 帧以内：" + name)


func poison() -> void:
	play({"poison": eff()})
	var wash: Color = st().wash
	check(show._status_look[0].poison and show._status_look[0].tint == "poison", "中毒：认出来了，染色取中毒")
	check(wash.a >= 0.2 and wash.b > wash.g and wash.r > wash.g, "中毒：虫身盖一层紫 " + str(wash))
	check(names() == ["status_poison", "status_poison"] and kinds().count("poison") == 2, "中毒：身上两处冒紫色毒泡（同一张专用图） " + str(names()))
	var lows := [1.0]; var highs := [0.0]; var jolted := [false]
	var before := int(show.fx.counts.get("poison", 0))
	for k in 60:
		play({"poison": eff()}, {}, {}, 1)
		var a: float = (st().wash as Color).a
		lows[0] = minf(lows[0], a); highs[0] = maxf(highs[0], a)
		if float(st().jolt) > 0.0 and (st().shake as Vector2).length() > 0.01: jolted[0] = true
	check(highs[0] - lows[0] > 0.05, "中毒：紫色缓缓明暗 %.2f～%.2f" % [lows[0], highs[0]])
	check(int(show.fx.counts.get("poison", 0)) >= before + 2, "中毒：毒伤每隔一会儿跳一下，毒泡迸开")
	check(jolted[0], "中毒：毒伤跳那一下虫抖一下")
	check(is_equal_approx(show.fx.last_extra_db, show.POISON_TICK_DB) and show.POISON_TICK_DB <= -6.0, "中毒：毒伤跳那一下的音效轻一半")


func slow() -> void:
	play({"速度": eff(6.0, 0.7)})
	var look: Dictionary = show._status_look[0]
	var wash: Color = st().wash
	check(look.slow and not look.debuff and look.tint == "slow", "减速：从减益里单独出来")
	check(wash.a >= 0.2 and wash.b > wash.r, "减速：虫身偏蓝灰 " + str(wash))
	# 2026-11-16 用户：身后那滩水渍看着像一滩水、看不出“慢”，不再放；换成背上方的螺旋 status_slow、身后的拖影线 status_slow_trail（美术在画，图在才放）。
	var slow_marks: Array = show._status_marks[0].filter(func(m): return str(m.kind) == "slow")
	check(not names().has("status_drag"), "减速：不再放身后那滩水渍")
	var want := []
	for name in ["status_slow", "status_slow_trail"]:
		if ResourceLoader.exists(FX_ART + name + ".png"): want.append(name)
	check(slow_marks.map(func(m): return str(m.name)) == want, "减速：螺旋、拖影线图在才放（现在有 %s）" % str(want))
	var rig = show.rigs[0]
	var back := -Vector2.from_angle(rig.rotation - PI * 0.5)
	for m in slow_marks:
		if str(m.name) == "status_slow": check((m.at as Vector2).y < rig.position.y, "减速：螺旋在背上方")
		else: check(((m.at as Vector2) - rig.position).dot(back) > 0.0 and bool(m.get("under", false)), "减速：拖影线在身后脚下")
	check(is_equal_approx(show._status_pace(0), show.SLOW_PACE) and is_equal_approx(show._status_pace(1), 1.0), "减速：步子和招式动作放慢，对面那只不受影响")
	show._set_act(0, "bite"); show._set_act(1, "bite")
	play({"速度": eff(6.0, 0.7)}, {}, {}, 2)
	check(float(show._act[0].age) < float(show._act[1].age) - 0.001, "减速：同一招的动作进度比对面慢")


func debuff() -> void:
	play({"攻击": eff(6.0, 0.8), "防御": eff(6.0, 0.8), "敏捷": eff(6.0, 0.8)})
	var marks: Array = show._status_marks[0].filter(func(m): return str(m.kind) == "debuff")
	check(marks.size() == 3 and marks.all(func(m): return str(m.name) == "status_down"), "减益：往下的小箭头跟着虫，降几项几组")
	check(marks.all(func(m): return m.tint == show.DOWN_COLORS[str(m.key)]), "减益：箭头是白的，直接乘这一项的颜色")
	var tints := {}
	var spots := {}
	for m in marks:
		tints[(m.tint as Color).to_html()] = true; spots[m.at] = true
		check(m.tint == show._down_tint(str(m.key)) and (m.tint as Color).to_html(false) != "ffffff", "减益：%s 用它自己的颜色" % str(m.key))
	check(tints.size() == 3 and spots.size() == 3, "减益：三项颜色各不相同、位置各不相同")
	check(show._status_look[0].tint == "debuff" and float(st().tint_k) > 0.0 and (st().wash as Color).a == 0.0, "减益：只有减益时身子略发暗")
	play({"精力": eff()})
	check(names() == ["status_drip"], "减益：精力往下掉是水滴 " + str(names()))


func held() -> void:
	play({}, {"held": 1.0, "held_by": 1, "held_move": "clamp"})
	check(show._status_look[0].held == "jaw" and names() == ["status_bind_jaw"], "定身：被夹住，一对颚一直夹在身上 " + str(names()))
	var jaw: Dictionary = show._status_marks[0][0]
	var from_rival: Vector2 = show.rigs[0].position - show.rigs[1].position
	check(Vector2.DOWN.rotated(float(jaw.rot)).dot(from_rival.normalized()) > 0.99, "定身：颚从夹它的那只那边伸过来（颚尖背着对方）")
	check(bool(jaw.get("solid", false)) and not jaw.has("frame") and float(jaw.w) < float(show._status_marks_of(0, show.rigs[0], {"buff": Color(0, 0, 0, 0), "poison": false, "down": [], "slow": false, "held": "silk", "web": false, "guard": false})[0].w), "定身：颚一紧一松一直循环，比缠丝画得小一点")
	var shook := [false]
	for k in 6:
		play({}, {"held": 1.0, "held_by": 1, "held_move": "clamp"}, {}, 1)
		if (st().shake as Vector2).length() > 0.01: shook[0] = true
		check(names() == ["status_bind_jaw"] and show._status_frame(show._status_marks[0][0], 6) >= 0, "定身：颚每一帧都在")
	check(shook[0], "定身：虫挣扎着抖")
	check(Plate.statuses(show.state.actors[0]).any(func(x): return str(x.kind) == "held"), "定身：状态栏也挂定身图标")
	play({}, {"held": 1.0, "held_by": 1, "held_move": "silk"})
	check(show._status_look[0].held == "silk" and names() == ["status_bind_silk"] and bool(show._status_marks[0][0].get("solid", false)), "定身：被丝缠住，一圈丝一直绕在身上")
	check((st().wash as Color).a > 0.0, "定身：丝缠着身子发白")
	play({"速度": eff(3.0, 0.5)}, {}, {"webbed": true})
	check(show._status_look[0].web and show._status_look[0].held == "" and show._status_look[0].tint == "slow", "粘在网里：核心里是减速，不算定身，染色照减速")
	check(names().has("status_web") and show._status_marks[0].filter(func(m): return str(m.kind) == "web")[0].get("under", false), "粘在网里：脚下多一张网")
	for move in ["still", "dead"]:
		play({}, {"held": 2.0, "held_by": -1, "held_move": move})
		check(show._status_look[0].held == "" and names().is_empty(), "静伏、装死是自己不动，身上不算被定住：" + move)
		check(not Plate.statuses(show.state.actors[0]).any(func(x): return str(x.kind) == "held"), "静伏、装死：状态栏也不挂定身图标：" + move)
	play({}, {"held": 0.0, "held_by": -1, "held_move": ""})
	check(names().is_empty() and (st().shake as Vector2) == Vector2.ZERO, "挣脱以后颚、丝收掉，不抖了")


func buff() -> void:
	play({"攻击": eff(6.0, 1.3)})
	check(names() == ["status_spark", "status_spark"], "强化：两处往上的光点")
	check(show._status_marks[0].all(func(m): return (m.at as Vector2).y < show.rigs[0].position.y), "强化：光点在身子上方")
	var glow: Array = show._glow.get(0, [])
	check(glow.size() == show.GLOW_COPIES and glow.all(func(g): return g.visible), "强化：轮廓外一圈光")
	var ring: Color = (glow[0].material as ShaderMaterial).get_shader_parameter("glow")
	var want: Color = (show.BUFF_COLORS["攻击"] as Color).lerp(Color.WHITE, show.GLOW_LIFT)
	check(is_equal_approx(ring.r, want.r) and is_equal_approx(ring.g, want.g) and is_equal_approx(ring.b, want.b), "强化：那圈光按属性染色")
	play({"防御": eff(6.0, 1.3)})
	var other: Color = (show._glow[0][0].material as ShaderMaterial).get_shader_parameter("glow")
	check(not is_equal_approx(other.g, ring.g), "强化：换一项属性换一种颜色")


func guard() -> void:
	play({"护壳": eff(3.0, 0.6)})
	var shell: Array = show._glow.get("shell0", [])
	check(show._status_look[0].guard and shell.size() == show.GLOW_COPIES and shell.all(func(g): return g.visible), "护壳：轮廓一道壳的描边")
	var cover: Dictionary = show._status_marks[0][0]
	check(names() == ["status_shell"] and not bool(cover.get("under", false)) and is_equal_approx((cover.tint as Color).a, show.SHELL_ALPHA), "护壳：身上罩一层半透明的壳罩")
	var loop_frames := {}
	for k in 40:
		show._real += 0.05
		loop_frames[show._status_frame(cover, 6)] = true
	check(loop_frames.size() == show.SHELL_LOOP_FRAMES and not loop_frames.has(5) and not loop_frames.has(-1), "护壳：壳罩只循环前 5 帧、中间不空 " + str(loop_frames.keys()))
	check(absf(float(st().sheen)) <= 1.3, "护壳：甲壳上有一道反光")
	var plain: Color = (shell[0].material as ShaderMaterial).get_shader_parameter("glow")
	var off0: float = (shell[0].position - show.rigs[0].position).length()
	show._hurt[0] = 0.25
	play({"护壳": eff(3.0, 0.6)}, {}, {}, 1)
	var lit: Color = (shell[0].material as ShaderMaterial).get_shader_parameter("glow")
	check(plain.b > plain.r + 0.1, "护壳：描边是青白色 " + str(plain))
	check(lit.r > plain.r + 0.05 and (shell[0].position - show.rigs[0].position).length() > off0, "护壳：挨打时描边亮一下、变粗")
	var struck: Dictionary = show._status_marks[0][0]
	check(show._status_frame(struck, 6) == 5 and (struck.tint as Color).a > show.SHELL_ALPHA, "护壳：挨打那一下壳罩换成第 6 帧、亮一截")
	for key in ["缩壳", "卷球"]:
		play({key: eff()})
		check(show._status_look[0].guard, "护壳：%s 也算" % key)


func evade() -> void:
	play({"闪避": eff(4.0, 0.3)})
	var gs: Array = show.ghosts[0]
	var rig = show.rigs[0]
	check(show._status_look[0].evade and gs[0].visible and gs[1].visible, "闪躲：身子两侧各带一只残影")
	var side := Vector2.from_angle(rig.rotation)
	check((gs[0].position - rig.position).dot(side) > 1.0 and (gs[1].position - rig.position).dot(side) < -1.0, "闪躲：残影一左一右")
	var faint: float = gs[0].modulate.a
	show._trail_until[0] = show._anim + 5.0
	play({"闪避": eff(4.0, 0.3)}, {}, {}, 1)
	check(gs[0].modulate.a > faint + 0.05, "闪躲：闪开那一下残影更明显")
	show._trail_until[0] = -1.0; show._trail[0] = []
	play({}, {}, {}, 8)
	check(not gs[0].visible and not gs[1].visible and is_equal_approx(gs[0].modulate.a, faint), "闪躲结束：残影收掉")


func tired() -> void:
	play({}, {}, {}, 12)
	var rig = show.rigs[0]
	var full: float = rig.scale.x
	play({}, {}, {"energy": 0.0}, 12)
	check(show._status_look[0].tired and float(st().sink) > 0.9, "累了：认出来了")
	check(rig.scale.x < full * 0.97, "累了：虫身缩下去一点 %.3f → %.3f" % [full, rig.scale.x])
	check(is_equal_approx(show._status_pace(0), show.TIRED_PACE), "累了：动作变慢")
	check(show._status_look[0].tint == "tired" and float(st().tint_k) > 0.0, "累了：没有别的染色时略发暗")
	play({"poison": eff()}, {}, {"energy": 0.0}, 2)
	check(show._status_look[0].tint == "poison", "累了又中毒：染色取中毒")
	play({}, {}, {}, 12)
	check(is_equal_approx(rig.scale.x, full) and is_equal_approx(show._status_pace(0), 1.0), "缓过来以后恢复原样")


func flipped() -> void:
	play({"poison": eff()}, {"flipped": 1.5})
	check(show._status_look[0].tint == "dizzy" and (st().wash as Color).a == 0.0 and float(st().tint_k) == 0.0, "翻倒：照旧不染色（翻倒排在中毒前面）")
	check(kinds().count("poison") == 2, "翻倒时中毒的泡照冒")
	play({}, {"flipped": 0.0}, {}, 30)


func priority() -> void:
	var all := {"poison": eff(), "速度": eff(6.0, 0.7), "攻击": eff(6.0, 0.8), "防御": eff(6.0, 1.3), "护壳": eff(3.0, 0.6)}
	play(all, {"held": 1.0, "held_by": 1, "held_move": "silk"})
	check(show._status_look[0].tint == "held", "几种状态同时有：染色先取定身")
	var found := {}
	for kind in kinds(): found[kind] = true
	var kinds_want := ["buff", "poison", "debuff", "held", "guard"]
	if ResourceLoader.exists(FX_ART + "status_slow.png") or ResourceLoader.exists(FX_ART + "status_slow_trail.png"): kinds_want.append("slow")
	check(found.size() == kinds_want.size() and found.has_all(kinds_want), "几种状态同时有：每种的标记都在（减速的图到了才有它的标记） " + str(found.keys()))
	# 粒子各放各的位置：不同状态的小标记不叠在同一处（丝、壳罩是罩在整个身子上的，不算）。
	var marks: Array = show._status_marks[0]
	var r: float = float(marks.filter(func(m): return str(m.kind) == "held")[0].w) / 3.0
	var crowded := []
	for a in marks.size():
		for b in range(a + 1, marks.size()):
			if str(marks[a].kind) == str(marks[b].kind) or bool(marks[a].get("under", false)) != bool(marks[b].get("under", false)): continue
			if str(marks[a].kind) in ["held", "guard"] or str(marks[b].kind) in ["held", "guard"]: continue
			if (marks[a].at as Vector2).distance_to(marks[b].at) < r * 0.5: crowded.append([marks[a].kind, marks[b].kind])
	check(crowded.is_empty(), "几种状态同时有：粒子各放各的位置 " + str(crowded))
	play({"poison": eff(), "速度": eff(6.0, 0.7), "攻击": eff(6.0, 0.8)})
	check(show._status_look[0].tint == "poison" and (st().wash as Color).r > (st().wash as Color).g, "中毒和减速同时有：染紫")
	play({"速度": eff(6.0, 0.7), "攻击": eff(6.0, 0.8)})
	check(show._status_look[0].tint == "slow", "减速和减益同时有：染蓝灰")
	# 斗志不归这里管：照旧当作淡黄的强化光。
	play({"斗志": eff(10.0, 0.8)})
	var spirit: Color = show._status_look[0].buff
	check(spirit.a > 0.0 and is_equal_approx(spirit.r, (show.BUFF_COLORS["斗志"] as Color).r), "斗志照旧")


func cleared() -> void:
	play({"poison": eff(), "速度": eff(6.0, 0.7), "攻击": eff(6.0, 1.3), "防御": eff(6.0, 0.8), "护壳": eff(3.0, 0.6), "闪避": eff(4.0, 0.3)}, {"held": 1.0, "held_by": 1, "held_move": "clamp"})
	check(show._status_marks[0].size() >= 7 + slow_art(), "状态都在时标记都摆着")
	play({}, {"held": 0.0, "held_by": -1, "held_move": ""}, {}, 12)
	var s := st()
	check(show._status_marks[0].is_empty(), "状态结束：身上的标记清掉")
	check((s.wash as Color).a == 0.0 and float(s.tint_k) == 0.0 and float(s.sheen) < -2.0, "状态结束：染色、反光清掉")
	check((s.shake as Vector2) == Vector2.ZERO and float(s.jolt) == 0.0, "状态结束：不抖了")
	check(show._glow.get(0, []).all(func(g): return not g.visible) and show._glow.get("shell0", []).all(func(g): return not g.visible), "状态结束：光圈、描边收掉")
	check(show.ghosts[0].all(func(g): return not g.visible), "状态结束：残影收掉")
	check(is_equal_approx(show._status_pace(0), 1.0), "状态结束：动作快慢恢复")


func calm_modes() -> void:
	var all := {"poison": eff(), "速度": eff(6.0, 0.7), "攻击": eff(6.0, 1.3), "防御": eff(6.0, 0.8), "护壳": eff(3.0, 0.6), "闪避": eff(4.0, 0.3)}
	var grip := {"held": 1.0, "held_by": 1, "held_move": "clamp"}
	for mode in ["减少动态效果", "减少闪烁"]:
		UiMotion.reduced = mode == "减少动态效果"
		show.flash_scale = 0.15 if mode == "减少闪烁" else 1.0
		play({}, {"held": 0.0, "held_by": -1}, {}, 3)
		play(all, grip, {}, 10) # 先放几帧：试探期的侧移虚扑一被夹住就收回去，等两只虫站定了再看
		var before := int(show.fx.counts.get("poison", 0))
		var washes := {}; var sheens := {}; var spots := {}; var rings := {}; var ghost_at := {}
		var moved := [false]
		for k in 40:
			show._hurt[0] = 0.25
			play(all, grip, {}, 1)
			washes[[(st().wash as Color).a, float(st().tint_k)]] = true; sheens[float(st().sheen)] = true
			if (st().shake as Vector2) != Vector2.ZERO: moved[0] = true
			spots[str(show._status_marks[0].map(func(m): return [m.frame if m.has("frame") else -9, m.get("rot", 0.0)]))] = true
			rings[str((show._glow["shell0"][0].material as ShaderMaterial).get_shader_parameter("glow")) + str((show._glow[0][0].material as ShaderMaterial).get_shader_parameter("glow"))] = true
			ghost_at[(show.ghosts[0][0].position - show.rigs[0].position).snappedf(0.01)] = true
		check(show._status_marks[0].size() >= 7 + slow_art() and show._status_marks[0].all(func(m): return m.has("frame")), mode + "：标记都在，序列帧停在一帧上")
		check(spots.size() == 1, mode + "：标记不换帧、不转")
		check(washes.size() == 1 and float(washes.keys()[0][1]) > 0.0, mode + "：染色还在，不明暗")
		check(sheens.size() == 1 and rings.size() == 1, mode + "：反光不扫、描边和光圈不闪（挨打也不闪）")
		check(not moved[0], mode + "：虫不抖")
		check(ghost_at.size() == 1 and show.ghosts[0][0].visible, mode + "：残影在，不晃")
		check(int(show.fx.counts.get("poison", 0)) == before, mode + "：毒伤不迸泡")
		play({"poison": eff()}, {"held": 0.0, "held_by": -1, "held_move": ""}, {}, 1)
		var w1: float = (st().wash as Color).a
		play({"poison": eff()}, {}, {}, 7)
		check(w1 > 0.2 and is_equal_approx((st().wash as Color).a, w1), mode + "：中毒的紫还在，不明暗")
	UiMotion.reduced = false; show.flash_scale = 1.0
	play({}, {"held": 0.0, "held_by": -1}, {}, 12)


func small_bug() -> void:
	play({"poison": eff()}, {}, {"size": 0.25})
	var zoom := maxf(1.0, show.camera.total_zoom())
	var smallest := [9999.0]
	for m in show._status_marks[0]: smallest[0] = minf(smallest[0], float(m.w) * zoom)
	check(smallest[0] >= show.STATUS_MIN_R * 1.5 and smallest[0] >= 48.0, "很小的虫：身上的效果在屏幕上至少 %.0f 像素宽" % smallest[0])
	play({"poison": eff()}, {}, {"size": 1.6})
	var big := [0.0]
	for m in show._status_marks[0]: big[0] = maxf(big[0], float(m.w) * zoom)
	check(big[0] > smallest[0] * 1.5, "大虫身上的效果跟着体型放大")
	play({}, {}, {}, 2)


## 倒下的虫身上不留状态（放在最后：一倒下这一对就收尾了）。
func downed() -> void:
	play({"poison": eff(), "护壳": eff()}, {}, {"hp": 0.0}, 3, 1)
	check(show._status_marks.get(1, []).is_empty() and not show._status_look[1].poison, "倒下的虫身上不留状态")
	check(show._glow.get("shell1", []).all(func(g): return not g.visible), "倒下的虫不留描边")


## 只改表现，不改结算：同一个种子，带着画面打（两只身上一直挂着状态）和不带画面打，每一步的快照、最后的结果一模一样；
## 画面也不改交给它的快照。
func same_result() -> void:
	var opts: Dictionary = preload("res://runtime/game_config.gd").arena()
	var plain = Arena.new(); var shown = Arena.new()
	var pair := fighters()
	plain.configure(pair[0].duplicate(true), pair[1].duplicate(true), opts, 20261116)
	shown.configure(pair[0].duplicate(true), pair[1].duplicate(true), opts, 20261116)
	for arena in [plain, shown]:
		arena._actors[0].effects["poison"] = {"remaining": 9.0, "multiplier": 1.0}
		arena._actors[0].effects["速度"] = {"remaining": 9.0, "multiplier": 0.7}
		arena._actors[0].effects["护壳"] = {"remaining": 9.0, "multiplier": 0.6}
		arena._actors[1].effects["攻击"] = {"remaining": 9.0, "multiplier": 1.3}
		arena._actors[1].effects["防御"] = {"remaining": 9.0, "multiplier": 0.8}
		arena._actors[1].effects["闪避"] = {"remaining": 9.0, "multiplier": 0.3}
	var view = Show.new(); view.size = Vector2(1280, 720); view.sound_enabled = false
	root.add_child(view)
	view.set_venue("practice")
	view.set_content_visuals({"names": {"mine": "锹形虫", "theirs": "螳螂"}, "rigs": {}})
	view.present("battle", shown.snapshot(), false, [])
	view.skip_intro()
	for k in 200:
		view._process(0.05)
		if view.phase == "fight" and view.sim_scale() > 0.0: break
	var same := true; var untouched := true; var saw_status := false
	for k in 3000:
		var a: Dictionary = plain.advance(0.05)
		var b: Dictionary = shown.advance(0.05)
		var snap: Dictionary = shown.snapshot()
		var copy: Dictionary = snap.duplicate(true)
		view.present("battle", snap, false, b.events)
		view._process(0.05)
		if not view._status_marks.get(0, []).is_empty(): saw_status = true
		if snap != copy: untouched = false
		if plain.snapshot() != shown.snapshot() or str(a.events) != str(b.events): same = false
		if not plain.snapshot().get("result", {}).is_empty(): break
	check(saw_status, "这一局打的时候身上的状态效果在放")
	check(untouched, "画面不改交给它的快照")
	check(same, "带画面和不带画面：每一步的快照和事件都一样")
	check(not plain.snapshot().get("result", {}).is_empty() and plain.snapshot().result == shown.snapshot().result, "带画面和不带画面：结果一样 " + str(plain.snapshot().get("result", {})))
	view.queue_free()
	await process_frame
