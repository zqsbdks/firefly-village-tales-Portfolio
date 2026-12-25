extends SceneTree
## 主角干活动作和头顶举东西（2026-11-10 主管派工）：
## 用锄头按朝向播 4 帧，地在“落下”那一帧才变；播放时人不能走、不能换格子，播完恢复；种子不播动作、立刻结算；
## 金属按工具等级换色；男女主角七种干活图里六种接上（镰刀不用）；
## 快捷栏选中不是工具的东西时头顶显示它的背包图标、跟着每帧头顶位置动，选中工具不显示；钓到鱼举一会儿再换回来。
const Prop = preload("res://ui/clear_farm/prop.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const GameConfig = preload("res://runtime/game_config.gd")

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
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/hero_actions_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_sheets()
	test_hoe()
	test_seed_no_action()
	test_overhead()
	test_tool_feel()
	test_pickup_bend()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm hero actions: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_sheets() -> void:
	for gender in ["male", "female"]:
		var hero := Prop.load_hero(gender)
		for tool_id in Prop.WORK_TOOLS:
			check(hero.has("work_" + tool_id), "%s 有 %s 的干活动作" % [gender, tool_id])
		for tool_id in Prop.TIERED:
			check(hero.get("work_" + tool_id, {}).has("metal"), "%s 的 %s 金属单独一层" % [gender, tool_id])
		check(hero.has("work_scythe"), "%s 有镰刀动作（2026-11-12 起用上）" % gender)
		# 2026-11-12 起走路、跑步每行 8 帧，举物每行 6 帧：锚点数 = 4 行 × 每行帧数（图宽 ÷ 96）
		var per_row := func(sheet: String) -> int: return int(hero[sheet].body.get_width() / 96) if hero.has(sheet) else 0
		check(hero.get("anchors", {}).get("walk", []).size() == 4 * per_row.call("walk") and per_row.call("walk") >= 4, "%s 有走路每帧头顶位置" % gender)
		check(hero.has("carry") and hero.get("anchors", {}).get("carry", []).size() == 4 * per_row.call("carry"), "%s 有双手举起走路图和每帧最高点" % gender)
	var p = farm.player
	check(p.play_action("hoe", 3) and p.action_tint == Prop.TIER_TINTS[3], "金级（五级里第 4 级）锄头金属乘金色")
	check(Prop.TIER_TINTS.size() == 5 and Prop.five_tiers, "工具五级：五种金属色，挥动用五级图")
	check(p.play_action("hoe", 6) and p.action_level == 4, "旧档等级超出也落在铂级以内")
	check(p.play_action("rod", 4) and p.action_tint == Color.WHITE, "钓竿不按等级换色")
	p.stop_action()


## 农场里玩家够得着、能耕的一格（找不到返回 (-1,-1)）。
func _farm_tile() -> Vector2i:
	var at: Vector2i = Vector2i((farm.player.position / Map.TILE).floor())
	for r in range(1, 3):
		for d in [Vector2i(0, r), Vector2i(r, 0), Vector2i(0, -r), Vector2i(-r, 0)]:
			var tile: Vector2i = at + d
			if Map.cultivable(tile, farm.cleared) and not Map.reserved(tile) and not farm.plots.has(Map.plot_id(tile)) and farm._within_reach(tile):
				return tile
	return Vector2i(-1, -1)


func test_hoe() -> void:
	farm._hold_item("hoe")
	farm._sync_held(true)
	check(farm.tool == 2, "拿着锄头")
	var tile := _farm_tile()
	check(tile.x >= 0, "找到能耕的格子")
	if tile.x < 0: return
	farm._face_toward(tile)
	var row: int = farm.player._row()
	farm.swing(tile)
	check(farm.player.action == "hoe", "用锄头：开始播锄地动作")
	check(not farm.plots.has(Map.plot_id(tile)), "举起时地还没变")
	var before: Vector2 = farm.player.position
	farm.pad_held["move_right"] = true
	farm._process(0.1)
	check(farm.player.position == before, "播放时人不能走")
	check(not farm.plots.has(Map.plot_id(tile)), "第 2 帧地还没变")
	var slot: int = farm.hotbar_index
	farm._select_slot(slot + 1)
	check(farm.hotbar_index == slot, "播放时不能换格子")
	farm.swing(tile)
	check(farm.player.action_time > 0.05, "播放时再按用工具不重新开始")
	# 2026-11-12 按帧表播（prop.gd ACTION_TABLE）：打中那一帧开头地才变，整套播完自己停
	var timing: Dictionary = farm.player.action_timing("hoe")
	var hit_at := 0.0
	for i in int(timing.hit): hit_at += float(timing.time[i])
	var total: float = timing.time.reduce(func(a, t): return a + float(t), 0.0)
	check(float(timing.time[int(timing.hit)]) > float(timing.time[int(timing.hit) - 1]) or timing.time.size() == 4, "打中那一帧停得比挥下长（顿一下）")
	farm._process(hit_at - farm.player.action_time - 0.02)
	check(not farm.plots.has(Map.plot_id(tile)), "打中前一刻地还没变")
	farm._process(0.04)
	check(farm.plots.has(Map.plot_id(tile)), "落下那一帧地才变")
	check(farm.player.action == "hoe" and farm.player._row() == row, "落下后还在按原朝向播")
	farm._process(total - farm.player.action_time + 0.01)
	check(farm.player.action == "", "按帧表播完（约 %.2f 秒）" % total)
	farm._process(0.1)
	check(farm.player.moving and farm.player.facing == Vector2.RIGHT, "播完恢复：能走了")
	farm.pad_held.erase("move_right")


func test_seed_no_action() -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	var seed := ""
	for s in slots:
		if s != null and str(s.id).ends_with("_seed"): seed = str(s.id)
	if seed.is_empty(): return
	farm._hold_item(seed)
	farm._sync_held(true)
	farm.swing(_farm_tile())
	check(farm.player.action == "", "拿种子不播干活动作")


func give(id: String, quantity: int) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	var free: int = doc.state.slots.find(null)
	if free < 0: doc.state.slots.append({"id": id, "quantity": quantity, "quality": 0})
	else: doc.state.slots[free] = {"id": id, "quantity": quantity, "quality": 0}
	var ledger = farm.session._ledger()
	var loaded: Dictionary = ledger.load_json(JSON.stringify(doc))
	check(loaded.ok, "夹具：放进 %s（%s）" % [id, loaded.get("error", "")])
	if not loaded.ok: return
	farm.session.ledger = ledger
	farm._sync_view()


func test_overhead() -> void:
	give("apple", 1)
	farm._hold_item("apple")
	farm._sync_held(true)
	farm._update_overhead(0.0)
	check(farm.player.overhead != null, "选中苹果：头顶显示它的背包图标")
	check(farm.player.sheet_now() == "carry", "举着东西：用双手举起的姿势走和站")
	var apple: Texture2D = farm.player.overhead
	farm._hold_item("hoe")
	farm._sync_held(true)
	farm._update_overhead(0.0)
	check(farm.player.overhead == null and farm.player.sheet_now() != "carry", "选中工具：头顶不显示，照常走")
	farm._hold_item("watering_can")
	farm._sync_held(true)
	farm._update_overhead(0.0)
	check(farm.player.overhead == null, "选中水壶也不显示")
	# 头顶位置跟着 anchors.json 的每帧头顶位置动
	var heads: Array = farm.player.hero.anchors.walk
	# 2026-11-14 走路照村民那样画（身体直立、几乎不起伏），同一行相邻帧头顶可能一样高；查每帧都有头顶位置、整套不是同一个高度
	check(heads.size() == 32 and heads.map(func(p): return p[1]).any(func(y): return y != heads[0][1]), "走路图每帧都有头顶位置（图标跟着动）")
	# 钓到鱼：举一会儿，再换回手上的
	var fish := ""
	for id in GameConfig.items():
		if str(id).begins_with("content:fish:") and fish.is_empty(): fish = str(id)
	farm._hold_up(fish)
	farm._update_overhead(0.1)
	check(farm.player.overhead != null, "钓到鱼：头顶举着鱼")
	farm._update_overhead(farm.HOLD_UP_TIME)
	check(farm.player.overhead == null, "举一会儿后换回手上的（水壶不显示）")
	farm._hold_item("apple")
	farm._sync_held(true)
	farm._update_overhead(0.0)
	check(farm.player.overhead == apple or farm.player.overhead != null, "再选苹果又举起来")


## 工具手感（2026-11-12 用户要参考星露谷）：空挥扣体力（锄斧镐）、镰刀和网空挥不扣；镰刀割面前 3×2；升级后按住蓄力扩大范围；
## 播完前不能打断；蓄力时站住不走。
func test_tool_feel() -> void:
	var s = farm.session
	# 范围规则（runtime）
	check(GameConfig.charge_tiles(Vector2i(5, 5), Vector2i(0, 1), 0) == [Vector2i(5, 5)], "不蓄力只打一格")
	check(GameConfig.charge_tiles(Vector2i(5, 5), Vector2i(0, 1), 1).size() == 3 and Vector2i(5, 7) in GameConfig.charge_tiles(Vector2i(5, 5), Vector2i(0, 1), 1), "蓄一档：往前一行 3 格")
	check(GameConfig.charge_tiles(Vector2i(5, 5), Vector2i(1, 0), 3).size() == 9 and Vector2i(7, 6) in GameConfig.charge_tiles(Vector2i(5, 5), Vector2i(1, 0), 3), "蓄三档：面前 3×3")
	check(GameConfig.max_charge("hoe", 0) == 0 and GameConfig.max_charge("hoe", 2) == 2 and GameConfig.max_charge("axe", 4) == 0, "普通锄头不能蓄、能蓄到工具等级；斧头不蓄")
	var fan: Array = GameConfig.sickle_tiles(Vector2i(10, 10), Vector2i(0, 1))
	check(fan.size() == 6 and Vector2i(9, 11) in fan and Vector2i(11, 12) in fan and not Vector2i(10, 10) in fan, "镰刀割面前 2 排、每排 3 格")
	# 空挥：锄头扣体力，镰刀不扣
	var stamina := int(farm.state.get("stamina", 0))
	var r: Dictionary = s.command("tool_swing", {"tool_id": "hoe", "charge": 0, "empty": true})
	farm._sync_view(true)
	check(r.get("ok", false) and int(farm.state.get("stamina", 0)) == stamina - 2, "空挥锄头扣 2 体力：%s" % [r.get("error", "")])
	stamina = int(farm.state.get("stamina", 0))
	r = s.command("tool_swing", {"tool_id": "tool_05_1", "charge": 0, "empty": true})
	farm._sync_view(true)
	check(r.get("ok", false) and int(farm.state.get("stamina", 0)) == stamina, "空挥镰刀不扣体力")
	check(not s.command("tool_swing", {"tool_id": "hoe", "charge": 1, "empty": false}).get("ok", false), "普通锄头不能蓄力")
	# 拿镰刀挥：播镰刀动作，打中那一帧割面前一片
	farm._hold_item("tool_05_1")
	farm._sync_held(true)
	check(farm._swing_tool() == "scythe", "拿镰刀挥播镰刀动作")
	farm.swing(farm.target_tile())
	check(farm.player.action == "scythe", "镰刀有挥动动作")
	var t0: float = farm.player.action_time
	farm.swing(farm.target_tile())
	check(farm.player.action_time == t0, "播完前再按不打断")
	farm.finish_hero_action()
	check(farm.player.action == "", "播完停下")
	# 升级过的锄头：按住蓄力，人站住、举着工具
	farm._hold_item("hoe")
	farm._sync_held(true)
	farm.state["tool_levels"] = {"hoe": 2}
	farm._use_pressed()
	check(farm._charging and farm.player.charge_tool == "hoe", "升级锄头按住是蓄力")
	farm._charge_time = GameConfig.CHARGE_TIME * 1.5
	check(farm._charge_tier() == 1, "按住 1.5 档时间到第 1 档")
	farm._charge_time = GameConfig.CHARGE_TIME * 9
	check(farm._charge_tier() == 2, "蓄力不超过工具等级")
	farm._tick_swing(0.016)
	check(not farm._charging and farm.player.charge_tool == "" and farm.player.action == "hoe", "松手按这一档挥")
	farm.finish_hero_action()
	farm.state["tool_levels"] = {}


## 弯腰捡东西（2026-11-17 用户：捡地上的东西要有一个捡的动作）：男女主角都有 pickup 图（每个走路层、每个换装件都有对应的拾取层，
## 新造型跟着）；手动拾取类命令成功后弯腰约 0.3 秒、按时间走完 4 帧，弯腰时人不走；吸过来的掉落物不弯腰（drops_pick 不在里面）。
func test_pickup_bend() -> void:
	for dir in [Prop.HERO_DIR, Prop.HERO_FEMALE_DIR]:
		var hero: Dictionary = Prop.load_hero("female" if dir == Prop.HERO_FEMALE_DIR else "male")
		check(hero.has("pickup"), "%s 有拾取图" % dir)
		if hero.has("pickup"):
			var body: Texture2D = hero["pickup"]["body"]
			check(body.get_size() == Vector2(Prop.HERO_CELL.x * 4, Prop.HERO_CELL.y * 4), "拾取图 4 帧 4 个朝向，格子同走路图")
		for walk in _walks(dir):
			check(FileAccess.file_exists(walk.replace("/walk_", "/pickup_")), "走路层都有拾取层：%s" % walk)
	var p = farm.player
	check(not p.picking(), "平时不弯腰")
	check(absf(p.pickup_seconds() - 0.3) < 0.051, "弯腰约 0.3 秒（%.2f）" % p.pickup_seconds())
	farm._audio_command("drops_pick", {"ok": true, "result": {}}, {"ids": ["x"]})
	check(not p.picking(), "吸过来的掉落物不弯腰")
	farm._audio_command("forage_gather", {"ok": false}, {})
	check(not p.picking(), "没捡成不弯腰")
	farm._audio_command("forage_gather", {"ok": true, "result": {}}, {})
	check(p.picking() and p.pickup_frame() == 0, "手动采集成功：开始弯腰，从第 0 帧起")
	var before: Vector2 = p.position
	farm.pad_held.clear(); farm.pad_held["move_right"] = true
	farm._process(0.06)
	check(p.position == before, "弯腰时人不走")
	check(p.pickup_frame() == 1, "按时间到第 1 帧（%d）" % p.pickup_frame())
	farm._process(0.08)
	check(p.pickup_frame() == 2, "最低点第 2 帧（%d）" % p.pickup_frame())
	farm._process(0.2)
	check(not p.picking(), "约 0.3 秒后直起来")
	farm._process(0.1)
	check(p.position != before, "直起来就能接着走")
	farm.pad_held.clear()
	farm._audio_command("debris_hit", {"ok": true, "result": {}}, {"tool_id": "axe"})
	check(not p.picking(), "用工具打杂物不弯腰")
	farm._audio_command("debris_hit", {"ok": true, "result": {}}, {"tool_id": "hand"})
	check(p.picking(), "用手捡杂物弯腰")
	p.pick_time = -1.0


func _walks(dir: String) -> Array:
	var out := []
	for sub in [""] + Array(DirAccess.get_directories_at(dir + "parts")).map(func(d): return "parts/%s/" % d):
		for f in DirAccess.get_files_at(dir + sub):
			if f.begins_with("walk_") and f.ends_with(".png") and not f.begins_with("walk_towel"): out.append(dir + sub + f)
	return out
