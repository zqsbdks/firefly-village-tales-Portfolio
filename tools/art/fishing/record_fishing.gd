extends SceneTree
## 钓鱼录像（2026-11-11，主管）：开新档，录下抛竿、浮漂试探、咬钩“！”、拉竿进小游戏、拉扯、结果。
## 2026-11-11 钓鱼打磨后改：农场池塘、流萤商店街的河、潮音海滩的海各钓一两竿（PLAN），镜头拉近一档（看得清主角拿竿、举鱼），
## 最后一竿故意不拉竿，看错过咬钩鱼跑掉的样子。拉扯照测试里的自动玩家：张力低于六成就按住，方向跟着鱼游的方向。
## 2026-11-14 用户看录像：快捷栏选中的是镐子却在钓鱼（原来走测试用的旧入口 start_fishing 直接抛竿）。改成照正常玩法：
## 先在快捷栏切到鱼竿那一格（画面上看得到选中的是竿），停约半秒，再按用工具键（farm._use_pressed，和左键、C 键同一条路）抛竿。
## 录像：Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/fishing/record_fishing.gd
## 原片放 .test_runs/，不进仓库。只录不改任何玩法。
## 2026-11-14 钓鱼手感第二轮：自动拉线原来张力低于六成才按，录不到张力高时四边泛红、顶在满格竿抖、断线停帧；
## 一二星鱼收得快，光拉狠张力也涨不到八成五：第 2、4 竿拉了 1.5 秒后先双键乱按（精准收线按错时机，每下张力 +0.1，竿嘎吱），
## 第 2 竿顶到九成就照常收（录四边泛红再退掉），第 4 竿顶到九成五后一直拉着不松手（录顶在满格竿抖、过载、断线停帧）；第 5 竿八成才松手。
## PLAN 第四项是张力到多少松手，第五项是先乱按到多少（0 不按）。泛红、停帧、鱼拽第一次出现时打印帧号，方便抽帧核对。
## 2026-11-14 第三轮（水花换新图）：抛竿、咬钩、拉竿、顶在满格也打印帧号（抽地图落水、真咬水花，全屏上钩水花、红边最浓那几帧）。
## 2026-11-15 第四轮：录钓起那一段（全屏里鱼跃出水、最高点停一下、被提起，再淡出回地图）和背景水的小动静——农场池塘（气泡）、
## 伏流洞 underground_stream（地下河滴水）；云上温泉地图上没有登记水面（水格 0），钓不了，热气另用探针截图。
## 第 1 竿池塘一直拉着不松手（一星鱼一场六七秒，张力到不了八成五）；第 2 竿蝉时雨森林的溪流（春天早上全是二、三星鱼）像新手那样
## 张力到九成二才松手，看自然泛红再钓上来；最后一竿钓起后 0.3 秒按一下键（C）跳过钓起那一段。不再乱按双键。
## 抛竿时打印上钩的是什么鱼、几星；钓起开演、回地图、跳过也打印帧号。PLAN 第六项：钓起后按键跳过。
## 2026-11-15 第五轮（用户看第四轮录像：竿永远偏右，鱼往右冲竿该往左；麻雀太多、伏流洞里也是麻雀）：竿跟着拉的方向往左、往右压，
## 没按方向键时指向鱼，换边时摆过去。第 1 竿流萤商店街的河（村子，岸边可能落一小群麻雀）一直拉着不松手，竿只跟着鱼换方向左右摆；
## 第 2 竿蝉时雨森林的河（11-15 起这里的水认作 river，原来的 stream 钓点找不到）张力到九成才松手，第 3 竿伏流洞（一只麻雀都没有，常上四星鱼）
## 八成五松手：松手后等张力降三成再拉（RELAX），松着的那一阵竿摆回指向鱼。竿换边、竿压在一边而鱼在另一边（较劲）第一次出现时打印帧号，方便抽帧截图。
## 2026-11-15 第六轮：背着鱼拉时画 rod_<竿>_counter（竿梢弯回鱼那边），竿图换套时打印帧号；钓法照第五轮。

const World = preload("res://runtime/clear_world.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const PLAN := [["shop_street", "river", true, 1.5, 0.0, false], ["cicada_forest", "river", true, 0.9, 0.0, false],
	["underground_stream", "cave", true, 0.85, 0.0, false]]  # [地图, 水的种类, 咬钩时拉不拉, 张力到多少松手, 先乱按到多少, 钓起后跳过]
const RELAX := 0.3  ## 第五轮：松手后张力降这么多再拉（松着的那一阵看得到竿摆回指向鱼）
var resting := false
const ZOOM := 2.0

var farm
var spots := {}       # "地图|水的种类" → [站的位置, 面朝哪边]
var step := -1
var phase := ""
var wait := 0
var bite_frames := 0
var frames := 0
var plan_size := 99
var marks := {}       # 打印过的帧号（泛红、停帧、鱼拽）
var last_feel = null  # 最近一竿的手感反馈（fishing_feel.gd）
var fight_frames := 0 # 这一竿拉了几帧
var mashed := false   # 这一竿乱按到头了没有
var showing := false  # 钓起那一段正在演
var show_frames := 0  # 钓起那一段演了几帧


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_fishing/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	# 加 -- female 录女主角（核对女主角的钓鱼动作图）；加 -- short 只钓前两竿
	if "female" in OS.get_cmdline_user_args(): farm.player.set_hero_gender("female")
	if "short" in OS.get_cmdline_user_args(): plan_size = 2
	_empty_bag()
	farm._set_zoom(ZOOM)
	for p in PLAN:
		if not spots.has(p[0] + "|" + p[1]): _find_spots(p[0])
	print("RECORD 钓点 ", spots)
	process_frame.connect(_tick)
	_next()


## 在这张图上找能站、面前有水的格子，每种水（池塘、小河、海）取一处，挑离图中间近的。
func _find_spots(area: String) -> void:
	_go(area, farm.player.position)
	var f: Dictionary = TileMaps.facts(area)
	var size: Vector2i = f.size
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			# 2026-11-12 起抛竿只往正前方：挑上下左右里抛竿距离内有水、能钓的那一面
			var dir := Vector2.ZERO
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if dir == Vector2.ZERO and farm._cast_spot(d) != Vector2.INF and World.fishing_site_near(area, pos, d) != "": dir = d
			if dir == Vector2.ZERO: continue
			if World.fishing_site_near(area, pos, dir) == "" or World.water_kind_at(area, pos + dir * 14.0) == "": continue  # 挑紧挨水边的格
			var key: String = area + "|" + World.fishing_scene_near(area, pos, dir)
			var mid := Vector2(size) * 8.0
			if not spots.has(key) or pos.distance_to(mid) < spots[key][0].distance_to(mid): spots[key] = [pos, dir]


func _go(area: String, pos: Vector2) -> void:
	if farm.session.current_area() != area:
		farm.session._area = area
		farm.session.player_position = pos
		farm._arrive({"ok": true, "area": area, "position": pos})
	farm.player.position = pos
	farm.session.set_player_position(pos)
	farm._update_camera()


## 只留工具和鱼饵（开局背包是满的、每竿又多一两件，几竿就装不下了；只是录像用，不进存档）。
func _empty_bag() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = doc.state.slots.filter(func(slot): return slot != null and (str(slot.id) in ["hoe", "watering_can", "axe", "pickaxe", "rod", "net", "bait"]))
	# 2026-11-12 起开局不给竿（第 2 天渔具摊送），录像先补一根竹竿（同 record_fishing_step2.gd）
	if doc.state.slots.filter(func(slot): return str(slot.id) == "rod").is_empty(): doc.state.slots.append({"id": "rod", "quantity": 1, "quality": 0})
	var candidate = s._ledger()
	print("RECORD 腾背包 ", candidate.load_json(JSON.stringify(doc)).get("ok", false))
	s.ledger = candidate
	farm._sync_view()


func _spot() -> Array:
	return spots.get(PLAN[step][0] + "|" + PLAN[step][1], spots.values()[0])


func _place(area: String, _kind: String) -> void:
	_go(area, _spot()[0])
	farm.player.facing = _spot()[1]


## 快捷栏切到鱼竿那一格（竿在这一行就选那格，不在就挪到当前格，同 farm._hold_item）。
func _hold_rod() -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] == null or not farm._is_rod(str(slots[i].id)): continue
		if i / 12 == farm.hotbar_row: farm._select_slot(i % 12)
		else:
			farm._hold_item(str(slots[i].id))
			farm._sync_held(true)
		return


func _next() -> void:
	step += 1
	_keys(false, false)
	if step >= mini(plan_size, PLAN.size()):
		print("RECORD 录完，帧数 ", frames)
		quit()
		return
	if step > 0: _empty_bag()  # 每竿之前腾背包：钓到的鱼和宝箱里的东西几竿就把 12 格占满
	fight_frames = 0
	mashed = false
	resting = false
	_place(PLAN[step][0], PLAN[step][1])
	phase = "stand"
	wait = 30


func _keys(left: bool, right: bool) -> void:
	if left: farm.held_keys[KEY_A] = true
	else: farm.held_keys.erase(KEY_A)
	if right: farm.held_keys[KEY_D] = true
	else: farm.held_keys.erase(KEY_D)


func _tick() -> void:
	frames += 1
	farm.focused = true  # 窗口放在屏幕外录像时可能拿不到焦点，失焦会让钓鱼停住
	# 第五轮：地图上的麻雀变了就打印（几只、在哪张图）
	var map = farm.tile_maps.get(farm.session.current_area())
	var amb = map.get_node_or_null("动静") if map != null else null
	if amb != null and amb._sparrows.size() != int(marks.get("birds", -1)):
		marks["birds"] = amb._sparrows.size()
		print("RECORD 麻雀 ", amb._sparrows.size(), " 只 在 ", farm.session.current_area(), " 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
	# 停帧（提竿、断线、钓起）：收竿后 farm 放手了，全屏画面淡出时还拿着同一个，接着看
	if farm.fishing_feel != null: last_feel = farm.fishing_feel
	elif not is_instance_valid(farm.fishing_canvas): last_feel = null  # 全屏画面关了：旧的手感对象没人推时钟，停帧不会自己结束
	if last_feel != null and last_feel.frozen() and not marks.has("stop%d" % (frames / 10)):
		marks["stop%d" % (frames / 10)] = frames
		print("RECORD 第 ", step + 1, " 竿停帧 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
	if frames > 30 * 240:
		print("RECORD 超时")
		quit()
		return
	# 钓起那一段（第四轮）：开演、跳过、回地图打印帧号
	if not farm._catch_wait.is_empty():
		show_frames += 1
		if not showing:
			showing = true
			print("RECORD 第 ", step + 1, " 竿钓起那一段开演 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
		if PLAN[step][5] and show_frames == 9:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_C
			e.keycode = KEY_C
			e.pressed = true
			farm._unhandled_input(e)  # 和真按键同一条路（移动键以外的键都跳过）
			print("RECORD 第 ", step + 1, " 竿按键跳过 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
	elif showing:
		showing = false
		print("RECORD 第 ", step + 1, " 竿回地图 帧 ", frames, "（演了 ", show_frames, " 帧）")
		show_frames = 0
	if wait > 0:
		wait -= 1
		return
	match phase:
		"stand":
			_hold_rod()
			phase = "aim"
			wait = 18   # 停约半秒：看得清快捷栏选中的是鱼竿
		"aim":
			farm.player.facing = _spot()[1]
			farm.mouse_target = false
			farm._use_pressed()
			var ok: bool = not farm.fishing_id.is_empty()
			print("RECORD 第 ", step + 1, " 竿 抛竿 ", ok, " 手里 ", farm.held_id, " 在 ", PLAN[step][0], " ", PLAN[step][1], " 帧 ", frames)
			if not ok:
				_next()
				return
			var sp := str(farm.session.fishing_encounter_view().get("species", ""))
			var row: Dictionary = FarmFishing.ecology().species.get(sp, {})
			print("RECORD 第 ", step + 1, " 竿上钩的是 ", row.get("original_name", sp), " ", int(row.get("difficulty_stars", 1)), " 星")
			phase = "wait_bite"
			bite_frames = 0
		"wait_bite":
			if farm.session.fishing_session == null or farm.fishing_id.is_empty():
				phase = "result"
				wait = 60
				return
			var snap: Dictionary = farm.session.fishing_session.snapshot()
			if str(snap.get("state", "")) == "BITE":
				bite_frames += 1
				if bite_frames == 1: print("RECORD 第 ", step + 1, " 竿咬钩 帧 ", frames)
				if PLAN[step][2] and bite_frames == 10:   # 看到“！”约 0.3 秒后拉竿
					farm._pull_hook()
					print("RECORD 第 ", step + 1, " 竿拉竿 帧 ", frames)
					phase = "fight"
		"fight":
			if farm.session.fishing_session == null or not is_instance_valid(farm.fishing_canvas):
				_keys(false, false)
				phase = "result"
				wait = 120   # 鱼飞出水、举过头顶的那段留 4 秒
				return
			var fs: Dictionary = farm.session.fishing_session.snapshot()
			fight_frames += 1
			var mash := float(PLAN[step][4])
			if mash > 0.0 and fight_frames > 45 and not mashed:
				if float(fs.get("tension", 0.0)) >= mash: mashed = true
				var both := not mashed and fight_frames % 5 < 2
				_keys(both, both)
			else:
				var tension := float(fs.get("tension", 0.0))
				if tension >= float(PLAN[step][3]): resting = true
				elif tension < float(PLAN[step][3]) - RELAX: resting = false
				var pull := not resting
				var d: float = float(fs.get("swim_direction", 0.0))
				_keys(pull and d >= 0.0, pull and d < 0.0)
			_mark_rod(fs)
			var feel = farm.fishing_feel
			if feel != null:
				if feel.danger > 0.5 and not marks.has("danger%d" % step):
					marks["danger%d" % step] = frames
					print("RECORD 第 ", step + 1, " 竿四边泛红 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
				if feel.overloaded and not marks.has("over%d" % step):
					marks["over%d" % step] = frames
					print("RECORD 第 ", step + 1, " 竿顶在满格 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
				if int(fs.get("tug", {}).get("event", {}).get("id", 0)) != int(marks.get("jerk%d" % step, 0)):
					marks["jerk%d" % step] = int(fs.tug.event.id)
					if str(fs.tug.event.get("kind", "")) != "jerk" or int(fs.tug.event.id) % 5 == 1:
						print("RECORD 第 ", step + 1, " 竿 ", str(fs.tug.event.kind), " 帧 ", frames, "（", "%.1f" % (frames / 30.0), " 秒）")
		"result":
			print("RECORD 第 ", step + 1, " 竿结束：", farm.message_text() if farm.has_method("message_text") else "")
			_next()


## 第五轮：竿换边（摆过竖直）、竿压在一边而鱼在另一边（较劲）时打印帧号；地图上有麻雀时打印几只。
func _mark_rod(fs: Dictionary) -> void:
	var c = farm.fishing_canvas
	if not is_instance_valid(c) or c.get("_rod_side") == null: return
	var side: float = c._rod_sign()
	var key := "side%d" % step
	var t := "%.1f" % (frames / 30.0)
	if marks.has(key) and float(marks[key]) != side:
		print("RECORD 第 ", step + 1, " 竿 竿换到", "左" if side < 0.0 else "右", "边 帧 ", frames, "（", t, " 秒）按着", "左" if c.input_left else ("右" if c.input_right else "没按"), "，鱼往", "右" if int(fs.get("swim_direction", 0)) > 0 else "左", "游")
	marks[key] = side
	# 第六轮：竿图换套（bend ↔ 背着鱼拉的 counter）时打印帧号
	if c.get("_rod_counter") != null:
		var set_key := "set%d" % step
		var now_set: bool = c._rod_counter
		if marks.has(set_key) and bool(marks[set_key]) != now_set:
			print("RECORD 第 ", step + 1, " 竿 竿图换成", "counter" if now_set else "bend", "（", "翻转" if c._rod_flip() < 0.0 else "原图", "） 帧 ", frames, "（", t, " 秒）按着", "左" if c.input_left else ("右" if c.input_right else "没按"), "，鱼在竿根", "右" if c._rod_aim > 0.0 else "左", "边")
		marks[set_key] = now_set
	var x := float(fs.get("x", 0.0))
	for want in [-1.0, 1.0]:
		var tag := "tug%s%d" % ["L" if want < 0.0 else "R", step]
		if marks.has(tag) or c._rod_side != want: continue
		if (want < 0.0 and c.input_left and x > 0.25) or (want > 0.0 and c.input_right and x < -0.25):
			marks[tag] = frames
			print("RECORD 第 ", step + 1, " 竿 竿往", "左" if want < 0.0 else "右", "压、鱼在", "右" if want < 0.0 else "左", "边（较劲） 帧 ", frames, "（", t, " 秒）张力 ", "%.2f" % float(fs.get("tension", 0.0)))
