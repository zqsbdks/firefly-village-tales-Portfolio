extends SceneTree
## 砍、敲、割的打击感（2026-11-15，ui/clear_farm/hit_feel.gd、ui/components/impact_fx.gd，数值表 config/hit_feel.json，
## 说明 docs/gameplay/工具交互规则.md“打击反馈”）：
## 表每一行齐全、最后一下比普通一下顿得久震得重、材料层音效每种有三个变体、碎屑兜底图都在；顿帧期间主角动作和特效停住、
## 设置“震屏”“减少动态效果”“减少闪烁”管得住；碎屑全是图、带重力落地；农场里砍树、敲石头、割草走这一套，最后一下倒下、裂开、被割开倒下。
const HitFeel = preload("res://ui/clear_farm/hit_feel.gd")
const ImpactFx = preload("res://ui/components/impact_fx.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const HitFx = preload("res://ui/components/hit_fx.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	test_table()
	test_feel_logic()
	test_chip_art()
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/hit_feel_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_farm_hits()
	test_hero_frozen()
	test_tool_bounce()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm hit feel: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_table() -> void:
	var cfg := HitFeel.cfg()
	var targets: Dictionary = cfg.get("targets", {})
	check(targets.size() >= 8, "表里有树、树桩、小树、树枝、小苗、石头、大石头、草这几类")
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json"))
	for id in targets:
		var r: Dictionary = targets[id]
		for f in ["hitstop", "shake", "recoil", "sound", "sound_db"]:
			check(r.get(f, []) is Array and (r.get(f, []) as Array).size() == 2, "%s 的 %s 是 [普通, 最后]" % [id, f])
		check(int(r.hitstop[0]) >= 2 and int(r.hitstop[0]) <= 4, "%s 普通一下顿 2～4 帧" % id)
		check(int(r.hitstop[1]) >= int(r.hitstop[0]) and float(r.shake[1]) >= float(r.shake[0]), "%s 最后一下顿得不比普通短、震得不比普通轻" % id)
		check((r.get("chips", []) as Array).size() == 3 and str(r.chips[0]) in ["wood", "stone", "grass"], "%s 的碎屑写了种类和片数" % id)
		for s in r.sound:
			for v in ["", "_1", "_2"]:
				check(manifest.sfx.has(str(s) + v), "材料层音效 %s%s 在声音清单里（每种三个变体）" % [s, v])
	for id in ["tree", "stump", "rock", "boulder"]:
		check(int(targets[id].hitstop[1]) > int(targets[id].hitstop[0]) and str(targets[id].sound[1]) != str(targets[id].sound[0]), "%s 最后一下顿得更久、换更重的声音" % id)
	check(manifest.sfx.has(str(cfg.fell.land_sound)), "树落地的声音在清单里")
	# 能用工具打的地上物件、野树每个阶段都认得
	for kind in ["weeds", "tallgrass", "pebble", "twig", "sapling", "big_stump", "log", "tree_stump", "tree_sprout", "tree_young", "oak", "maple", "cedar"]:
		check(HitFeel.target_of(kind) != "", "认得 %s" % kind)
	for stage in ["sprout", "sapling", "young", "tree", "stump"]:
		check(HitFeel.target_of(stage) != "", "认得野树阶段 %s" % stage)
	check(HitFeel.target_of("pebble") == "rock" and HitFeel.target_of("tallgrass") == "grass" and HitFeel.target_of("oak") == "tree", "种类对到表里的类")


func test_feel_logic() -> void:
	var settings = load("res://ui/clear_farm/game_settings.gd").new()
	var f = HitFeel.new(null, settings)
	check(not f.live, "无界面运行不顿帧")
	f.hit("tree", false, Vector2.RIGHT)
	check(f.hitstop == 0.0 and not ImpactFx.held(), "无界面运行打中也不停")
	f.live = true
	f.hit("tree", false, Vector2.RIGHT)
	var fps := float(HitFeel.cfg().fps)
	check(is_equal_approx(f.hitstop, 3.0 / fps), "砍树普通一下顿 3 帧：%s" % f.hitstop)
	check(ImpactFx.held(), "顿帧期间特效停住")
	check(f.recoil_offset().x > 0.0, "顿帧时工具往前压")
	var normal_shake: float = f.impact
	check(normal_shake > 0.0 and f.shake_offset() != Vector2.ZERO, "开着震屏会震")
	check(f.tick(0.02), "顿帧中 tick 返回停着")
	f.tick(0.04)
	check(not f.tick(0.016), "顿完了接着播")
	check(f.recoil_offset().x < 0.0, "顿完工具往回弹")
	f.tick(0.2)
	check(f.recoil_offset() == Vector2.ZERO, "回弹完回原位")
	var g = HitFeel.new(null, settings)
	g.live = true
	g.hit("tree", true, Vector2.RIGHT)
	check(g.hitstop > 3.0 / fps and g.impact > normal_shake, "最后一下顿得更久、震得更重")
	g.tick(1.0)
	g.landed()
	check(g.impact > 0.0 and bool(g.last.get("landed", false)), "树落地一震")
	# 设置
	settings.set_value("screen_shake", false)
	var h = HitFeel.new(null, settings)
	h.hit("rock", true, Vector2.DOWN)
	check(h.impact == 0.0 and h.shake_offset() == Vector2.ZERO, "关掉震屏不震")
	settings.set_value("screen_shake", true)
	UiMotion.reduced = true
	h = HitFeel.new(null, settings)
	h.live = true
	h.hit("rock", true, Vector2.DOWN)
	check(h.impact == 0.0 and h.recoil == 0.0 and h.hitstop > 0.0, "减少动态效果：不震不回弹，顿帧照留")
	UiMotion.reduced = false
	check(h.flash_on(), "默认被打的东西闪白")
	settings.set_value("reduce_flash", true)
	check(not h.flash_on(), "减少闪烁：不闪白")
	settings.set_value("reduce_flash", false)
	# 等顿帧过去，别影响后面
	ImpactFx._hold_until = 0


func test_chip_art() -> void:
	for kind in ["wood", "stone", "grass", "spark", "dust", "needle"]:
		var a := ImpactFx.art(kind)
		check(not a.is_empty() and a.tex is Texture2D and (a.rects as Array).size() > 0, "%s 碎屑有图（新图或兜底）" % kind)
		for r in a.get("rects", []):
			check(Rect2(Vector2.ZERO, a.tex.get_size()).encloses(r), "%s 兜底区域在图里面" % kind)
	# 叶子：有新图用新图，没有就用花瓣图（leaves 里每片要么带图要么有花瓣行）
	var holder := Node2D.new()
	root.add_child(holder)
	ImpactFx.leaves(holder, Rect2(0, -20, 10, 10), 0.0, ImpactFx.leaf_look("pine", "summer"), 4)
	var fx = holder.get_child(0)
	check(fx.bits.all(func(b): return b.has("art")), "针叶用图，不画程序线")
	ImpactFx.chips(holder, Vector2(0, -5), "wood", 6, 1.0, 5.0, 1.0)
	var chips = holder.get_child(1)
	check(chips.bits.size() == 6 and chips.bits.all(func(b): return b.has("art") and b.land >= 4.0), "木屑全是图、落地线在地面上")
	ImpactFx._hold_until = Time.get_ticks_msec() + 10000
	chips._process(0.1)
	check(chips.time == 0.0, "顿帧时碎屑不动")
	ImpactFx._hold_until = 0
	for i in 60: chips._process(0.02)
	check(chips.bits.all(func(b): return b.rest > 0.0), "1.2 秒内碎屑都落地停住")
	check(chips.bits.all(func(b): return absf(b.p.y - b.land) < 0.01), "停在落地线上")
	holder.queue_free()


## 农场开局的东西：kinds 里的一种，人站到它左边一格朝右，返回格子（找不到 (-1,-1)）。
func _stand_at(kinds: Array) -> Vector2i:
	for tile in farm.obstacle_props:
		if not str(Map.obstacle_at(tile, farm.cleared)) in kinds: continue
		var pos: Vector2 = Map.tile_center(tile) + Vector2(-16, 0)
		farm.session.set_player_position(pos)
		farm.player.position = pos
		farm.player.facing = Vector2.RIGHT
		return tile
	return Vector2i(-1, -1)


func _fx_modes(parent: Node) -> Array:
	var out := []
	for c in parent.get_children():
		if c.get_script() == ImpactFx: out.append(c.mode)
	return out


func test_farm_hits() -> void:
	farm.state["stamina"] = 300
	# 斧头砍开局的树：每下晃、掉木屑、落叶，最后一下倒下
	var tile := _stand_at(["oak", "maple", "cedar"])
	check(tile.x >= 0, "农场上有开局的树")
	if tile.x >= 0:
		farm.tool = 0
		var parent: Node = farm.obstacle_props[tile].get_parent()
		var prop = farm.obstacle_props[tile]
		var root: Vector2 = prop.position - prop.anchor + MapObject.root_of(prop.texture) / 4.0
		check(root.distance_to(Map.tile_center(tile)) <= 2.0, "开局的树的树根在格子中心（%s）" % (root - Map.tile_center(tile)))
		var first: Dictionary = farm.act(tile)
		check(first.get("ok", false), "砍了一下：%s" % first.get("error", ""))
		# 2026-11-15 返工：打在树干下半截（离树根约 10 单位）、往人这边偏；工具特效只剩闪光，碎片只由碎屑出
		var hit: Dictionary = farm._impact_hit.duplicate()
		check(not hit.is_empty() and absf(root.y - hit.at.y - 10.0) <= 1.0 and absf(hit.at.x - root.x) <= 3.0 and hit.at.x < root.x, "打中点在树干下半截、朝人那面（%s）" % (hit.get("at", Vector2.ZERO) - root))
		var holder: Node = farm.player.get_parent()
		OS.delay_msec(200)  # 模拟机器忙：打中到出反馈之间隔 0.2 秒也必须只出闪光（2026-11-18 全量回归偶发失败）
		farm._hit_feedback("axe")
		var tool_fx := []
		for c in holder.get_children():
			if c.get_script() == HitFx: tool_fx.append([c.kind, c.position])
		check(tool_fx.size() == 1 and tool_fx[0][0] == "flash" and tool_fx[0][1] == hit.at, "打中树只出一张冲击闪光（不叠斧头的木屑图），出在打中点：%s" % [tool_fx])
		check(farm.hit_feel != null and farm.hit_feel.last.get("target", "") == "tree" and not farm.hit_feel.last.get("final", true), "第一下按普通一下打树")
		check(str(farm.hit_feel.last.get("sound", "")) == "hit_wood", "叠木头闷响")
		check("chips" in _fx_modes(parent) and "leaves" in _fx_modes(parent), "砍一下出木屑和落叶")
		var done := false
		for i in 20:
			farm.state["stamina"] = 300
			var r: Dictionary = farm.act(tile)
			if not r.get("ok", false): break
			if farm.hit_feel.last.get("final", false):
				done = true
				break
		check(done and str(farm.hit_feel.last.sound) == "fin_wood", "砍倒那一下是最后一下、木头断开的声音")
		var fell = null
		for c in parent.get_children():
			if c.get_script() == ImpactFx and c.mode == "fell": fell = c
		check(fell != null, "树倒下")
		var stump = farm.farm_stump_props.get(tile)
		check(stump != null and (stump.position - stump.anchor + MapObject.root_of(stump.texture) / 4.0).distance_to(root) <= 2.0, "砍倒后的树桩和树根同一点")
		if fell != null:
			# 断口按这种树当季树桩图的切口高度（2026-11-15 各树种树桩图到了）
			var want_cut: float = farm._stump_cut_px(str(farm.Map.objects().get(tile, {}).get("kind", "oak")))
			check(want_cut > 8.0 and absf(float(fell.get_meta("cut", 0.0)) - want_cut) < 0.01, "倒下的只是树桩断口以上那段（断口离树根 %s 源像素，树桩图切口 %s）" % [fell.get_meta("cut", 0.0), want_cut])
			fell._process(1.0)
			check(bool(farm.hit_feel.last.get("landed", false)) and str(farm.hit_feel.last.sound) == "land_thud", "倒到地上放落地闷响")
	# 镐子敲石头：最后一下裂开
	tile = _stand_at(["pebble"])
	check(tile.x >= 0, "农场上有小石头")
	if tile.x >= 0:
		farm.tool = 1
		var parent: Node = farm.obstacle_props[tile].get_parent()
		var r: Dictionary = farm.act(tile)
		check(r.get("ok", false), "敲了石头：%s" % r.get("error", ""))
		check(farm.hit_feel.last.get("target", "") == "rock" and farm.hit_feel.last.get("final", false), "小石头一下就碎，按最后一下打")
		check("shatter" in _fx_modes(parent), "石头裂成几块")
	# 割草：被割开倒下
	tile = _stand_at(["weeds", "tallgrass"])
	check(tile.x >= 0, "农场上有杂草")
	if tile.x >= 0:
		farm.tool = 2
		var parent: Node = farm.obstacle_props[tile].get_parent()
		var r: Dictionary = farm.act(tile)
		check(r.get("ok", false), "除了草：%s" % r.get("error", ""))
		check(farm.hit_feel.last.get("target", "") == "grass", "按草打")
		check("topple" in _fx_modes(parent), "草被割开倒下")
	# 每天补的杂物也走这一套（原来没特效没声音）：造一块小石头
	var key := "farm|%d|%d" % [3, 3]
	var target: Dictionary = farm._impact_target("debris_hit", {"key": key, "tool_id": "pickaxe"})
	check(target.has("stage"), "杂物打得到目标")
	farm._impact_fx("debris_hit", {"ok": true, "result": {"debris": {"kind": "pebble"}}}, {"node": null, "stage": "pebble"})
	check(farm.hit_feel.last.get("target", "") == "rock" and farm.hit_feel.last.get("final", false), "敲每天补的小石头按最后一下打")
	check(farm._impact_target("debris_hit", {"key": key, "tool_id": "hand"}).is_empty(), "用手捡的不算打")


func test_hero_frozen() -> void:
	# 顿帧期间主角动作不往前播（farm._process 里看 hit_feel.tick）
	farm.hit_feel.live = true
	farm.tool = 0
	check(farm.player.play_action("axe", 0), "播斧头动作")
	farm.hit_feel.hit("tree", true, Vector2.RIGHT)
	var t0: float = farm.player.action_time
	farm._process(0.03)
	check(farm.player.action_time == t0, "顿帧时主角动作停住")
	for i in 10: farm._process(0.03)
	check(farm.player.action_time > t0, "顿完接着播")
	farm.finish_hero_action()
	farm.hit_feel.live = false
	ImpactFx._hold_until = 0


## 工具等级不够（2026-11-16 用户照星露谷）：开局斧头砍大树桩——照常挥、弹回（顿一下、往回弹、人抖）、闷的反震声，
## 树桩不掉血、不出碎屑，头顶冒“工具＋向上箭头”，第一次说一句要几级，体力照扣。
func test_tool_bounce() -> void:
	var tile := _stand_at(["big_stump"])
	check(tile.x >= 0, "农场上有大树桩")
	if tile.x < 0: return
	farm.state["stamina"] = 300
	farm.state.get("tool_levels", {})["axe"] = 0
	farm._hold_item("axe")
	farm._sync_held(true)
	farm.mouse_target = false
	farm._weak_said = false
	farm.message = ""
	var parent: Node = farm.obstacle_props[tile].get_parent()
	var fx_before := _fx_modes(parent).size()
	var plot := Map.plot_id(tile)
	var hurt_before := int(farm.state.get("obstacle_damage", {}).get(plot, 0))
	var stamina_before := float(farm.session.view().get("stamina", 0))
	var r: Dictionary = farm._swing_hit("axe", tile, 0)
	check(str(r.get("error", "")) == "tool_too_weak", "开局斧头砍大树桩：等级不够（%s）" % r.get("error", ""))
	check(farm.hit_feel != null and farm.hit_feel.last.get("bounce", false) and not farm.hit_feel.last.get("hard", true), "按弹回出反馈，木头算不硬的")
	check(str(farm.hit_feel.last.get("sound", "")) == str(HitFeel.cfg().bounce.sound.wood), "弹回用闷的反震声")
	check(farm.hit_feel._bounce_t >= 0.0 and float(farm.hit_feel.last.get("hitstop", -1.0)) >= 0.0, "开始往回弹（无界面时不顿帧）")
	farm.hit_feel.hitstop = 0.0
	farm.hit_feel.tick(0.05)
	check(farm.hit_feel.bounce_offset() != Vector2.ZERO, "弹回时干活图偏开（工具弹回、人抖）")
	farm.hit_feel.tick(1.0)
	check(farm.hit_feel.bounce_offset() == Vector2.ZERO, "抖完回原位")
	check(int(farm.state.get("obstacle_damage", {}).get(plot, 0)) == hurt_before and Map.obstacle_at(tile, farm.cleared) == "big_stump", "树桩不掉血")
	check(_fx_modes(parent).size() == fx_before, "不出木屑")
	check(not farm._weak_icon.is_empty() and str(farm._weak_icon.tool) == "axe", "头顶冒斧头加向上箭头的气泡")
	check(farm.message != "", "第一次说一句要几级的斧头：%s" % farm.message)
	check(float(farm.session.view().get("stamina", 0)) < stamina_before, "体力照扣（星露谷砍不动也扣）")
	farm.message = ""
	farm._swing_hit("axe", tile, 0)
	check(farm.message == "", "第二次不再说，只冒气泡")
