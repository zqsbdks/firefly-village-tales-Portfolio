extends Node
## 开场到流萤村以后（2026-11-12，分镜 docs/gameplay/开场动画分镜.md 第三节“流萤村”）：用游戏里的地图和小人演，镜头跟着走，对白用剧情对白框。
## C1 终点站：淡入时小巴已停好、玩家已站在车外，萤火虫从车窗飞走，小巴开走，村长从樱坂那边走来说话；C2 樱坂：跟着村长往东走，说起惊蛰宫；
## C3 农场门口（傍晚）：就是这儿了，递来奶奶的信；C4 家里（夜里）：在爷爷的旧书架（0 级家没有书桌，暂用书架）抽屉里找到新笔记本和缺页的旧笔记，
## 手记翻开到扉页（玩家体验会话的 farm.open_journal_intro），灯暗。演完调 farm._opening_end()（接标题卡，再进第 1 天早上）。
## 时间在演的时候停住（farm.focused = false），色调用一层半透明遮罩（傍晚、夜里），不走游戏时钟。
signal done

const MainStory = preload("res://runtime/main_story.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const MAYOR := "npc.fujino_sohei"
const Loc = preload("res://runtime/localization.gd")
## 奶奶的信的图标：暂用“给爷爷的信”那件遗物的图标（都是奶奶写的信），专门的图以后补
const NOTEBOOK_ICON := "res://assets/ui/ur_book_cover.png"  ## 村长交的新笔记本：暂用手记封面图，专门的小道具图以后补
const LETTER_ICON := "res://assets/items/keepsake/keepsake_letter_icon.png"
const BUS_ART := "res://assets/opening/layers/bus_bus_%s.png"
const WALK_SPEED := 78.0  # 演出固定步速 78 单位/秒、用走路图（2026-11-13 用户：一律慢走）；不跟 config/control_feel.json（2026-11-16 起游戏里跑 75、走 30），演出时长不变，迈步节奏在 _step_anim 里折算成游戏里慢走的步频
## 转场：黑一下就亮（主管：原来中间大块全黑）。
const CUT_OUT := 0.15
const CUT_IN := 0.2
## 路上远远的村民（樱坂）：两人站着说话，不跟着走。
const SAKURA_FOLKS := {"npc.kashiwagi_saho": Vector2(250, 690), "npc.tadokoro_hiyori": Vector2(268, 690)}
## 农场门口一路的荒草、旧木桩、旧推车（只在开场这一段摆，常驻要地图会话加进农场图）：[图, 位置, 缩放]
## 2026-11-14 荒草、树桩换成农场开局杂物同一套新图（原来是 village_v1 旧批次的 tall_grass、stump）；旧木桩、旧推车按重画清单重画（art_work/old_art_redraw_20261114/，画布和旧图一样大）。
const FARM_PROPS := [
	["res://assets/clear_farm/standard_v1/grass_2.png", Vector2(668, 344), 0.25],
	["res://assets/clear_farm/standard_v1/grass_3.png", Vector2(800, 372), 0.25],
	["res://assets/clear_farm/standard_v1/weeds.png", Vector2(708, 372), 0.25],
	["res://assets/clear_farm/standard_v1/weeds_2.png", Vector2(784, 340), 0.25],
	["res://assets/clear_farm/standard_v1/weeds.png", Vector2(652, 300), 0.25],
	["res://assets/clear_farm/standard_v1/old_stakes.png", Vector2(620, 368), 0.25],
	["res://assets/clear_farm/standard_v1/handcart.png", Vector2(684, 290), 0.25],
	["res://assets/clear_farm/standard_v1/stump.png", Vector2(828, 404), 0.25],
]

var farm
var shade: ColorRect
var tint: ColorRect
var layer: CanvasLayer
var bus: Sprite2D
## 手记扉页开着、等玩家按“开始记”或合上（录像脚本看它来点）。
var journal_open := false
## 现在放的村子曲（对白框开着时沿用它，不换成标题曲）。
var music_now := "op_village"
var lamp: Sprite2D
var book: Sprite2D
## 摆在剧情里、跟着村长一起刷新的其他村民（樱坂远处说话的两人）。
var extras := {}
## 村长现在站在哪（每段对白演完剧情会清空出场人物，这里自己记着，好接着摆）。
var mayor_pos := Vector2.ZERO
var sky: TextureRect
var dusk_tween: Tween  ## 傍晚色调的 12 秒补间；农场门口那段演完要停掉，不然第一晚屋里会被它盖成一整片粉色（2026-11-16 走查）
var props: Array = []
## 正在放的那段对白（录像脚本看它来点“继续”）；空是没在说话。
var talking := ""


func _prepare_stage(owner_farm) -> void:
	farm = owner_farm
	layer = CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	tint = ColorRect.new()
	tint.color = Color.TRANSPARENT
	shade = ColorRect.new()
	shade.color = Color.BLACK
	# 挂上画布层后再按视口铺满，第一帧和窗口改大小后都盖住整个画面。
	for cover: ColorRect in [tint, shade]:
		layer.add_child(cover)
		cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if farm.hud != null: farm.hud.visible = false
	farm.view_zoom = farm._user_zoom()


func run(owner_farm) -> void:
	_prepare_stage(owner_farm)
	# 虫子画风提醒等第 1 天早上醒来再问（翻开手记时游戏界面放出来，提醒会趁机弹）
	var ask_look: bool = farm.insect_look_due
	farm.insect_look_due = false
	var audio = _audio()
	if audio != null: audio.push_music("op_village")
	await _bus_stop()
	await _sakurazaka()
	await _farm_gate()
	await _first_night()
	if audio != null: audio.pop_music("op_village_night"); audio.pop_music("op_village"); audio.ambient([], 1.0)
	if is_instance_valid(lamp): lamp.queue_free()
	if is_instance_valid(book): book.queue_free()
	_clear_props()
	farm.canvas.visible = true
	farm.focused = true
	farm.insect_look_due = ask_look
	done.emit()
	farm._opening_end()  # 第 1 天早上 6:00 在家里床边醒来（2026-11-16 起不放标题卡）
	tint.color = Color(0, 0, 0, 0)
	tint.material = null
	await _fade(0.0, 1.4)
	farm.focused = true
	farm.canvas.visible = true
	if farm.hud != null: farm.hud.visible = true
	queue_free()


## 演的时候时间停住、游戏界面一直藏着（换图、刷新视图会把界面放回来）、镜头跟着人。
func _hold() -> void:
	farm.focused = false
	layer.visible = true  # 打开、合上手记时别的画布层会被收起来，色调和黑幕要一直在
	if farm.hud != null: farm.hud.visible = false
	if farm.canvas != null: farm.canvas.visible = false  # 地名、操作提示、时钟、工具栏全藏（2026-11-13 主管：樱坂那段露出来了）
	_hide_cursor()
	farm._update_camera()


## 对白开着时游戏算“聚焦”，脚下的选格框、作物框会冒出来（2026-11-13 抽帧看到），演出时藏起来。
func _hide_cursor() -> void:
	for n in ["grid_target", "crop_target", "greenhouse_target"]:
		var node = farm.get(n)
		if node != null and is_instance_valid(node): node.visible = false


func _audio() -> Node:
	return get_node_or_null("/root/Audio")


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		_hold()


func _fade(to: float, seconds: float) -> void:
	var from := shade.color.a
	var u := 0.0
	while u < 1.0:
		await get_tree().process_frame
		u = minf(1.0, u + get_process_delta_time() / seconds)
		shade.color.a = lerpf(from, to, u)
		_hold()


func _goto(area: String, at: Vector2, face: Vector2 = Vector2.DOWN) -> void:
	farm.story_actors = {}
	farm.session._area = area
	farm.session.set_player_position(at)
	farm._apply_area()
	farm.player.position = at
	farm.player.facing = face
	farm.player.moving = false
	farm._sync_view(true)
	farm._update_npcs()
	farm._update_camera()


func _point(area: String, name: String) -> Vector2:
	return Vector2(TileMaps.facts(area).points.get(name, Vector2.ZERO))


## 玩家走到 to（村长跟在 lead 偏移处走，lead 为空就不跟）；走路动画照常放。
func _walk(to: Vector2, lead: Vector2 = Vector2.INF, pace: float = 1.0) -> void:
	var p: Vector2 = farm.player.position
	while p.distance_to(to) > 1.0:
		await get_tree().process_frame
		var step := WALK_SPEED * pace * get_process_delta_time()
		var d := to - p
		var moved := minf(step, d.length())
		p += d.normalized() * moved
		_step_anim(moved)
		farm.player.position = p
		farm.player.facing = d.normalized()
		farm.player.moving = true
		farm.session.set_player_position(p)
		if lead != Vector2.INF: _cast({MAYOR: (p + lead).round()})
		_hold()
	farm.player.moving = false
	farm.player.queue_redraw()


## 主角走路帧按累计走过的路换（prop.gd walk_dist，平时由 farm 每帧加）；演出里自己挪位置，要自己加（2026-11-13 用户：一路腿不动）。
func _step_anim(moved: float) -> void:
	if not farm.player.moving: farm.player.walk_dist = 0.0
	farm.player.running = false  # 慢走：用 walk 图，不用 run 图
	# 演出走得比游戏里的慢走快（78 对 30），换帧按游戏里慢走的步频折算（每秒约 2.5 步），不然会变成每秒 6.5 步的小碎步（2026-11-16）
	farm.player.walk_dist += moved*farm._move_speed(true)/WALK_SPEED
	farm.player.queue_redraw()


func _cast(spots: Dictionary) -> void:
	if spots.has(MAYOR): mayor_pos = spots[MAYOR]
	var all := extras.duplicate()
	all.merge(spots, true)
	farm.story_actors = all
	farm._update_npcs()
	# 村民小人走路时画在“落后一点”的位置（_lag），演出里每帧挪得比它追得快，会越落越多、和主角叠在一起（11-13 主管）：限在 2 像素内
	for id in spots:
		var node = farm.npc_nodes.get(id)
		if node != null and is_instance_valid(node) and node._lag.length() > 2.0: node._lag = node._lag.normalized() * 2.0


func _talk(id: String, area: String, lines: Array, cast: Array = [MAYOR], walk_to: Vector2 = Vector2.INF, lead: Vector2 = Vector2.INF) -> void:
	# 2026-11-16 主管转用户：对白用屏幕下方的对话框（和村民说话同一个，farm.say_lines），不再用剧情演出那套黑幕对白框；
	# 说话的人照常站在地图上，镜头接着跟人。id、area、cast 留着给录像和测试认是哪一段。
	var name := str(HeartEvents.player_name)
	var entries := []
	for line in lines:
		var text := str(line.get("text", "")).replace("{name}", name)
		if str(line.get("t", "")) == "say":
			entries.append({"name": str(line.get("name", "")), "text": text, "face": farm.portrait(str(line.get("who", "")))})
		else:
			entries.append({"name": "", "text": text})
	talking = id
	var finished := [false]
	farm.say_lines(entries, func(): finished[0] = true)
	while not finished[0]:
		await get_tree().process_frame
		layer.visible = true
		farm.canvas.visible = true  # 对话框在 canvas 上
		if farm.hud != null: farm.hud.visible = false
		# 边走边说（主管：村长站在路中间连说几句太僵）：对白开着时两人接着往前走
		if walk_to != Vector2.INF:
			var p: Vector2 = farm.player.position
			var d := walk_to - p
			if d.length() > 1.0:
				var moved := minf(WALK_SPEED * 0.8 * get_process_delta_time(), d.length())
				p += d.normalized() * moved
				_step_anim(moved)
				farm.player.position = p
				farm.player.facing = d.normalized()
				farm.player.moving = true
				farm.session.set_player_position(p)
				if lead != Vector2.INF: _cast({MAYOR: (p + lead).round()})
			elif farm.player.moving:
				farm.player.moving = false
				farm.player.queue_redraw()
		_hide_cursor()
		farm._update_camera()
	talking = ""
	farm.canvas.visible = false
	farm.player.moving = false
	farm.focused = false


func _sfx(id: String, db: float = 0.0) -> void:
	var audio = _audio()
	if audio != null and audio.has_sfx(id): audio.sfx(id, db)


## 小巴车门（原图像素 280～372、112～290，见 tools/opening_film/make_bus_door.py）；门中间在车身中线右边 46 像素 = 世界 11.5。
const BUS_DOOR := Rect2(280, 112, 92, 178)
const BUS_DOOR_X := 11.5
var bus_door: Sprite2D

## 开门、关门：开门图里车门那块从中间往两边露出来（关门反过来），0.45 秒。
func _bus_door(open: bool) -> void:
	if bus == null or not ResourceLoader.exists(BUS_ART % "right_open"): return
	if bus_door == null:
		bus_door = Sprite2D.new()
		bus_door.texture = load(BUS_ART % "right_open")
		bus_door.region_enabled = true
		bus.add_child(bus_door)
	var cx := BUS_DOOR.position.x + BUS_DOOR.size.x * 0.5
	var u := 0.0
	while u < 1.0:
		await get_tree().process_frame
		u = minf(1.0, u + get_process_delta_time() / 0.45)
		var k := u * u * (3.0 - 2.0 * u)
		var w := BUS_DOOR.size.x * (k if open else 1.0 - k)
		bus_door.visible = w > 0.5
		bus_door.region_rect = Rect2(cx - w * 0.5, BUS_DOOR.position.y, maxf(w, 1.0), BUS_DOOR.size.y)
		# 子节点不跟父节点的 offset 走：贴回车门的位置（以车图中心为原点，再减去车图往上挪的半张）
		bus_door.position = Vector2(cx - bus.texture.get_width() * 0.5, BUS_DOOR.get_center().y - bus.texture.get_height())
		_hold()


## 萤火虫从车窗里飞出来：先在窗边晃一下，沿弧线飞过主角头顶，往村子（东北）方向飞出屏幕；主角的脸一路跟着它。
func _firefly_leaves() -> void:
	var player_pos: Vector2 = farm.player.position
	var h := 40.0 if bus == null else bus.texture.get_height() * 0.25
	var base: Vector2 = bus.position if bus != null else player_pos
	var p0 := base + Vector2(-6.0, -h * 0.62)  # 车窗
	var p1 := player_pos + Vector2(-14.0, -h * 0.9)
	var p2 := player_pos + Vector2(10.0, -50.0)  # 主角头顶
	var p3 := player_pos + Vector2(330.0, -280.0)  # 屏幕外（东北，村子方向）
	var fly := Node2D.new()
	fly.set_script(load("res://ui/clear_farm/opening_firefly.gd"))
	farm.area_roots[farm.area].add_child(fly)
	fly.position = p0
	_sfx("bus_door", -12.0)
	var total := 6.5
	var u := 0.0
	var prev := p0
	while u < 1.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		u = minf(1.0, u + dt / total)
		var k := u * u * (3.0 - 2.0 * u) * 0.5 + u * 0.5  # 起飞慢、中间匀速
		# 三段弧线用二次、三次贝塞尔接起来：车窗 → 头顶左上 → 头顶 → 东北
		var pos := p0.bezier_interpolate(p1, p2, p3, k)
		pos += Vector2(sin(u * 23.0) * 1.6, cos(u * 17.0) * 2.2) * (1.0 - u * 0.5)  # 轻微飘动
		fly.position = pos
		fly.flip = pos.x < prev.x
		prev = pos
		fly.tick(dt)
		# 主角抬头目送：脸朝萤火虫的方向（画四向，取偏多的那个轴）
		var pp: Vector2 = farm.player.position
		var d: Vector2 = pos - pp
		farm.player.facing = Vector2(signf(d.x), 0.0) if absf(d.x) > absf(d.y) * 1.6 else (Vector2.UP if d.y < 0.0 else Vector2.DOWN)
		farm.player.queue_redraw()
		_hold()
	fly.queue_free()
	farm.player.facing = Vector2.DOWN
	farm.player.queue_redraw()


## C1 终点站：淡入时小巴已停好、主角已站在车外；萤火虫从车窗飞走，小巴开走，村长走过来。
func _bus_stop() -> void:
	# 2026-11-19 用户：到站不再演开门下车。淡入时小巴已停在站旁、主角已站在车外；一只萤火虫从车窗飞出去，主角抬头目送，然后小巴关门开走。
	var sign := _point("bus_stop", "巴士站牌")
	var stop := Vector2(sign.x - 40.0, sign.y + 34.0)
	_goto("bus_stop", stop)
	var audio = _audio()
	if audio != null: audio.ambient(["amb_birds", "amb_wind"], 1.0)
	var door := Vector2(stop.x + BUS_DOOR_X, stop.y + 7.0)
	if ResourceLoader.exists(BUS_ART % "right"):
		bus = Sprite2D.new()
		bus.texture = load(BUS_ART % "right")
		bus.scale = Vector2(0.25, 0.25)
		bus.offset = Vector2(0, -bus.texture.get_height() / 2.0)
		bus.z_index = 5
		farm.area_roots[farm.area].add_child(bus)
		bus.position = Vector2(stop.x, stop.y + 6)
		# 主角已站在车门前的路上，面朝镜头
		farm.player.position = door + Vector2(0, 24)
	else:
		farm.player.position = stop + Vector2(0, 18)
	farm.player.facing = Vector2.DOWN
	farm.player.moving = false
	farm.player.visible = true
	farm.session.set_player_position(farm.player.position)
	await _wait(0.5)  # 黑场停一下（2026-11-13 用户：插画慢慢全黑 → 停约 0.5 秒 → 约 1 秒慢慢亮起）
	await _fade(0.0, 1.0)
	await _wait(0.6)
	await _firefly_leaves()
	await _wait(0.3)
	if bus != null:
		_sfx("bus_door", -4.0)  # 车门放气一下，小巴要走了
		await _wait(0.6)
		_sfx("bus_depart", -3.0)
		var x0 := bus.position.x
		var v := 0.0
		while bus.position.x < x0 + 900.0:
			await get_tree().process_frame
			v = minf(260.0, v + 160.0 * get_process_delta_time())
			bus.position.x += v * get_process_delta_time()
			farm.focused = false
			farm._update_camera()
		bus.queue_free()
	# 村长从樱坂那边（东边）走过来
	var me: Vector2 = farm.player.position
	farm.player.facing = Vector2.RIGHT
	var m := me + Vector2(150, -4)
	var waved := false
	while m.distance_to(me + Vector2(24, -4)) > 1.0:
		await get_tree().process_frame
		m = m.move_toward(me + Vector2(24, -4), WALK_SPEED * get_process_delta_time())
		_cast({MAYOR: m.round()})
		_hold()
		# 远远看见人，停下抬手招呼一下（动作表第 5 格挥手），再接着走过来（2026-11-16）
		if not waved and m.distance_to(me) < 80.0:
			waved = true
			farm.story_pose(MAYOR, 4, -1)
			await _wait(0.9)
			farm.story_pose(MAYOR, -1, -1)
	await _wait(0.5)
	var pname := str(HeartEvents.player_name)
	await _talk("opening.c1", "bus_stop", [
		MainStory._say(MAYOR, Loc.t("ui.opening.mayor_name"), Loc.t("ui.opening.c1_1", {"name": pname}) if pname != "" else Loc.t("ui.opening.c1_1_unnamed")),
		MainStory._say(MAYOR, Loc.t("ui.opening.mayor_name"), Loc.t("ui.opening.c1_2")),
	])
	# 2026-11-19 用户：村长别太急——先站在主角面前把开场白一句一句说完，说完才带着主角往农场那边走
	await _wait(0.4)
	farm.story_pose(MAYOR, -1, -1)
	await _walk(me + Vector2(110, 0), Vector2(24, -4), 0.8)
	await _fade(1.0, CUT_OUT)


## C2 樱坂：跟着村长往东走，村长说起惊蛰宫。
func _sakurazaka() -> void:
	var start := _point("sakurazaka", "从终点站来") + Vector2(24, 0)
	_goto("sakurazaka", start, Vector2.RIGHT)
	var audio = _audio()
	if audio != null: audio.ambient(["amb_birds", "amb_walk_gravel"], 1.0)
	extras = SAKURA_FOLKS.duplicate()
	_cast({MAYOR: (start + Vector2(30, -6)).round()})
	await _fade(0.0, CUT_IN)
	await _walk(start + Vector2(60, 0), Vector2(30, -6))
	# 停一下，村长抬手指北边山上（动作表第 15 格朝右举手），主角跟着朝北看（2026-11-16）
	farm.player.moving = false
	farm.player.facing = Vector2.UP
	farm.player.queue_redraw()
	farm.story_pose(MAYOR, 14, -1)
	await _wait(0.6)
	await _talk("opening.c2", "sakurazaka", [
		MainStory._say(MAYOR, Loc.t("ui.opening.mayor_name"), Loc.t("ui.opening.c2_1")),
	])
	farm.story_pose(MAYOR, -1, -1)
	await _walk(start + Vector2(170, 0), Vector2(30, -6))
	await _fade(1.0, CUT_OUT)
	extras = {}


## C3 农场门口（傍晚）：就是这儿了，奶奶的信。
func _farm_gate() -> void:
	var home := _point("farm", "家门口")
	var start := home + Vector2(-110, 120)  # 路程压短（2026-11-13 主管）：从离家不远处走过来
	_goto("farm", start, (home - start).normalized())
	# 2026-11-19 用户：到农场怎么变黄昏了——开场是春 1 日白天，农场门口不再盖傍晚色调（原来在这里盖粉橙色和天空渐变）
	_place_props()
	var audio = _audio()
	if audio != null: audio.ambient(["amb_wind", "amb_walk_gravel"], 1.0)
	_cast({MAYOR: (start + Vector2(20, 0)).round()})
	await _fade(0.0, CUT_IN)
	await _walk(home + Vector2(0, 40), Vector2(20, 0))  # 村长在主角右边隔一格多并排走
	_sfx("gate_creak", -4.0)
	await _talk("opening.c3", "farm", [
		MainStory._say(MAYOR, Loc.t("ui.opening.mayor_name"), Loc.t("ui.opening.c3_1")),
	])
	await _hand_over(load(LETTER_ICON) if ResourceLoader.exists(LETTER_ICON) else null, true)
	await _talk("opening.c3b", "farm", [
		MainStory._narr(Loc.wrap("ui.opening.grandma_letter", "信笺上是奶奶秀气的笔迹：“没能等到见你一面呢。门外这片田虽小，愿种啥全凭心意，过得宽心最要紧。屋里收着你爷爷的笔记，他这辈子光盯着小虫瞧。至于翻土浇水收拾园子那套粗活，全抄进另一本手记连着他的笔记收一处了，犯难时只管翻一翻。”")),
		# 2026-11-16 用户定（主管转第二版）：新笔记本不在第一晚抽屉里翻出，改成村长连同奶奶的信一起交，本子里夹着爷爷的纸条
		MainStory._say(MAYOR, "藤野宗平", Loc.wrap("ui.opening.mayor_notebook", "哦对，还有这册本子——是你爷爷早先交代下的，讲等哪天人来了，定要连那封信一道稳稳交到你手上！")),
	])
	await _hand_over(load(NOTEBOOK_ICON) if ResourceLoader.exists(NOTEBOOK_ICON) else null, false)
	await _talk("opening.c3s", "farm", [
		MainStory._narr(Loc.wrap("ui.opening.notebook_slip", "翻看本子还是崭新的，头页夹着张折叠便条，正是爷爷的亲笔。")),
	])
	await _open_journal()  # 纸条的字就是手记扉页（ui.journal.flyleaf）；从这一刻起手记就是自己的了
	await _talk("opening.c3c", "farm", [
		MainStory._say(MAYOR, "藤野宗平", Loc.wrap("ui.opening.mayor_handbook", "日后若碰着拿不准的活计，尽可翻阅你奶奶留下的手记——就搁老屋爷爷旧书桌抽屉里。里头全是她算着你要回来一笔一划留的营生诀窍；后半本还空着呢，往后领悟新门道自己接着补满呗！")),
		MainStory._say(MAYOR, "藤野宗平", Loc.wrap("ui.opening.mayor_rest", "头一晚先安安心心歇踏实咯。明儿天亮往后，咱一步步稳着来！")),
	])
	await _fade(1.0, 0.3)
	_clear_props()
	if dusk_tween != null and dusk_tween.is_valid(): dusk_tween.kill()
	tint.material = null
	if is_instance_valid(sky): sky.queue_free()


## 村长把东西交到主角手里（奶奶的信、爷爷的新笔记本；2026-11-13 用户第二次意见，11-16 本子也照这样递）：
## 第一次村长先走到主角身边；从怀里拿出来（合抱）、朝主角伸手递过来，东西从村长手里挪到主角胸前，主角低头看一眼收起来，
## 屏幕右下角轻轻出一个小图标（不写字）。东西的小图是 tex（没有图就只演动作）。
func _hand_over(tex: Texture2D, first: bool) -> void:
	var me: Vector2 = farm.player.position
	var spot := me + Vector2(18, 0)
	var m: Vector2 = mayor_pos if mayor_pos != Vector2.ZERO else spot
	_cast({MAYOR: m.round()})
	farm.player.facing = Vector2.RIGHT
	farm.player.queue_redraw()
	if first:
		while m.distance_to(spot) > 0.5:
			await get_tree().process_frame
			m = m.move_toward(spot, WALK_SPEED * get_process_delta_time())
			_cast({MAYOR: m.round()})
			_hold()
		await _wait(0.3)
	var item: Sprite2D = null
	farm.story_pose(MAYOR, 6, -1)
	_sfx("paper_rustle", -6.0)
	if tex != null:
		item = Sprite2D.new()
		item.texture = tex
		item.scale = Vector2.ONE * (9.0 / maxf(1.0, float(maxi(tex.get_width(), tex.get_height()))))
		item.position = m + Vector2(-2, -15)
		item.z_index = 40
		item.modulate.a = 0.0
		farm.area_roots[farm.area].add_child(item)
		item.create_tween().tween_property(item, "modulate:a", 1.0, 0.3)
	await _wait(0.6)
	farm.story_pose(MAYOR, 13, -1)
	if item != null: item.create_tween().tween_property(item, "position", m + Vector2(-10, -14), 0.3).set_trans(Tween.TRANS_SINE)
	await _wait(0.45)
	# 主角面朝村长往前伸手半步、双手接住：东西从村长手里挪到主角胸前手的位置（站姿，不举过头顶）
	await _nudge(me, me + Vector2(3, 0), 0.25)
	if item != null: item.create_tween().tween_property(item, "position", me + Vector2(9, -11), 0.3).set_trans(Tween.TRANS_SINE)
	_sfx("paper_rustle", -8.0)
	await _wait(0.35)
	farm.story_pose(MAYOR, -1, -1)
	# 收回半步，捧在胸前低头看
	await _nudge(me + Vector2(3, 0), me, 0.25)
	farm.player.facing = Vector2.DOWN
	farm.player.queue_redraw()
	if item != null: item.create_tween().tween_property(item, "position", me + Vector2(0, -9), 0.25)
	await _wait(0.9)
	if item != null:
		var tw := item.create_tween().set_parallel(true)
		tw.tween_property(item, "scale", item.scale * 0.4, 0.3)
		tw.tween_property(item, "modulate:a", 0.0, 0.3)
		await _wait(0.35)
		item.queue_free()
	_corner_icon(tex)
	farm.player.facing = Vector2.RIGHT
	farm.player.queue_redraw()
	await _wait(0.4)


## 主角原地挪一点（接东西时往前伸手半步、再收回），不换走路帧。
func _nudge(from: Vector2, to: Vector2, seconds: float) -> void:
	var u := 0.0
	while u < 1.0:
		await get_tree().process_frame
		u = minf(1.0, u + get_process_delta_time() / seconds)
		farm.player.position = from.lerp(to, u * u * (3.0 - 2.0 * u))
		farm.player.moving = false
		_hold()
	farm.session.set_player_position(to)


## 屏幕右下角轻轻出一个小图标（收到东西的提示，不写字）：淡入、停一会、淡出。
func _corner_icon(icon: Texture2D) -> void:
	if icon == null: return
	var pic := TextureRect.new()
	pic.texture = icon
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := get_viewport().get_visible_rect().size
	pic.size = Vector2(44, 44)
	pic.position = vp - Vector2(44 + 28, 44 + 28)
	pic.modulate.a = 0.0
	layer.add_child(pic)
	layer.move_child(pic, shade.get_index())
	var tw := pic.create_tween()
	tw.tween_property(pic, "modulate:a", 0.9, 0.3)
	tw.parallel().tween_property(pic, "position:y", pic.position.y - 6.0, 0.3)
	tw.tween_interval(1.6)
	tw.tween_property(pic, "modulate:a", 0.0, 0.5)
	tw.tween_callback(pic.queue_free)


## 扬起一小团灰（打扫时）：几片烟雾图半透明地往上飘、散开、淡掉。世界坐标。
func _dust(at: Vector2, n: int = 3) -> void:
	for i in n:
		var path := "res://assets/map_format/fx/smoke_%d.png" % (i % 3)
		if not ResourceLoader.exists(path): continue
		var s := Sprite2D.new()
		s.texture = load(path)
		s.scale = Vector2.ONE * (10.0 / float(s.texture.get_width()))
		s.position = at + Vector2(randf_range(-6, 6), randf_range(-2, 2))
		s.modulate = Color(0.9, 0.85, 0.75, 0.0)
		s.z_index = 25
		farm.area_roots["home"].add_child(s)
		var tw := s.create_tween().set_parallel(true)
		tw.tween_property(s, "modulate:a", 0.55, 0.15)
		tw.tween_property(s, "position", s.position + Vector2(randf_range(-6, 6), -10), 0.9)
		tw.tween_property(s, "scale", s.scale * 1.8, 0.9)
		tw.chain().tween_property(s, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(s.queue_free)


## 傍晚（主管第三轮：原来发灰发绿像脏滤镜）：乘法把整幅压成橙金色，上方叠一层橙粉天光；12 秒里慢慢变暗、变粉。
func _dusk() -> void:
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	tint.material = mul
	tint.color = Color(1.0, 0.9, 0.78)
	var g := Gradient.new()
	g.set_color(0, Color(0.2, 0.08, 0.08, 1.0))
	g.set_color(1, Color(0.0, 0.0, 0.0, 1.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	sky = TextureRect.new()
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sky.material = add
	layer.add_child(sky)
	layer.move_child(sky, tint.get_index() + 1)
	dusk_tween = tint.create_tween()
	dusk_tween.tween_property(tint, "color", Color(0.94, 0.76, 0.7), 12.0)


func _place_props() -> void:
	for e in FARM_PROPS:
		if not ResourceLoader.exists(str(e[0])): continue
		var s := Sprite2D.new()
		s.texture = load(str(e[0]))
		s.scale = Vector2.ONE * float(e[2])
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
		s.position = e[1]
		s.z_index = 0
		farm.area_roots["farm"].add_child(s)
		props.append(s)


func _clear_props() -> void:
	for s in props:
		if is_instance_valid(s): s.queue_free()
	props.clear()


## 夜里屋里的油灯暖光：书架那边一圈柔和的暖色（叠加混合），人物、抽屉、笔记本看得清。
func _add_lamp(at: Vector2) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.5, 0.6))
	g.set_color(1, Color(1.0, 0.7, 0.4, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	lamp = Sprite2D.new()
	lamp.texture = tex
	lamp.scale = Vector2(0.42, 0.34)  # 世界单位：光圈约 100×90，罩住书架前一小片（2026-11-13：原来比整间屋大，推近后整屏发白）
	lamp.position = at
	lamp.z_index = 20
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lamp.material = mat
	if farm.area_roots.has("home"): farm.area_roots["home"].add_child(lamp)


## 抽屉里拿出来的笔记本：在主角头上方浮起来（手记的图标）。
func _show_book(at: Vector2) -> void:
	var tex: Texture2D = load("res://assets/ui/ur_book_cover.png") if ResourceLoader.exists("res://assets/ui/ur_book_cover.png") else null
	if tex == null: return
	book = Sprite2D.new()
	book.texture = tex
	book.scale = Vector2.ONE * (18.0 / maxf(1.0, tex.get_width()))
	book.position = at + Vector2(0, 8)
	book.z_index = 30
	farm.area_roots["home"].add_child(book)
	var tw := book.create_tween()
	tw.tween_property(book, "position", at, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## C4 第一晚（夜里）：抽屉里两本笔记（爷爷的旧观察笔记、奶奶的持家手记；新笔记本 2026-11-16 起改在农场门口由村长交），灯暗。
func _first_night() -> void:
	# 2026-11-16 主管转用户：第一晚进屋说一句“今天太累了，先睡吧”，自己走到床边躺下，屏幕慢慢黑下来，直接接第 1 天早上醒来；
	# 不放标题卡，不在这里拉抽屉（抽屉挪到第 1 天玩家自己拉，farm._open_drawer）。
	var audio = _audio()
	if audio != null:
		audio.pop_music("op_village"); audio.push_music("op_village_night")
		audio.ambient(["amb_frogs", "amb_old_house"], 1.0)
	music_now = "op_village_night"
	# 进屋前先记开场看过：这一步会摆上爷爷留下的旧家具（game_session.FIRST_NIGHT_DECOR），第一晚屋里就看得到
	farm._finish_opening_story()
	var door := Vector2(144, 200)
	_goto("home", door, Vector2.UP)
	if dusk_tween != null and dusk_tween.is_valid(): dusk_tween.kill()
	tint.color = Color(0.05, 0.08, 0.22, 0.42)
	_add_lamp(Vector2(8 * 16 + 8, 2 * 16 + 4))  # 爷爷留下的落地灯（新档默认摆在书架右边，见 game_session.FIRST_NIGHT_DECOR）
	_sfx("door_close", -6.0)
	await _fade(0.0, CUT_IN)
	# 走过门垫再开口，给下方对白框留出脚边的地面。
	await _walk(door + Vector2(0, -54), Vector2.INF, 0.7)
	await _wait(0.3)
	await _talk("opening.c4", "home", [MainStory._narr(Loc.wrap("ui.opening.too_tired", "今儿累散架了，先合眼好好睡去吧。"))], [])
	# 走到床边躺下：用家里座位表里的床（坐卧那套），先走到床边能躺的位置，再躺上去
	var bed := {}
	for seat in farm.session.seats("home"):
		if str(seat.get("pose", "")) == "lie":
			bed = seat
			break
	if not bed.is_empty():
		var at: Vector2 = bed.pos
		var cells: Rect2i = bed.cells
		var side := Vector2((cells.position.x + cells.size.x) * 16.0 + 6.0, (cells.position.y + cells.size.y * 0.5) * 16.0 + 6.0)
		await _walk(Vector2(side.x, farm.player.position.y), Vector2.INF, 0.7)
		await _walk(side, Vector2.INF, 0.7)
		farm.player.facing = Vector2.LEFT
		farm.player.queue_redraw()
		await _wait(0.35)
		farm.focused = true
		farm._sit_on(bed)
		farm.focused = false
		farm._apply_seat()
		_sfx("cloth_rustle" if audio != null and audio.has_sfx("cloth_rustle") else "paper_rustle", -10.0)
	await _wait(1.0)
	# 屏幕慢慢黑下来
	var u := 0.0
	while u < 1.0:
		await get_tree().process_frame
		u = minf(1.0, u + get_process_delta_time() / 2.2)
		shade.color.a = u * u * (3.0 - 2.0 * u)
		_hold()
	if audio != null: audio.pop_music("op_village_night"); audio.ambient([], 1.5)
	await _wait(0.8)
	farm.session.stand()
	farm.player.seat_pose = ""


## 翻开手记到扉页（爷爷夹在新笔记本里的纸条），看完接着演。2026-11-16 从第一晚挪到农场门口村长交本子之后。
func _open_journal() -> void:
	if farm.has_method("open_journal_intro"):
		var opened := [false]
		farm.focused = true
		journal_open = true
		farm.open_journal_intro(func(): opened[0] = true)
		while not opened[0]:
			await get_tree().process_frame
			layer.visible = true
			farm.canvas.visible = true
			if farm.hud != null: farm.hud.visible = false  # 只露手记，不露快捷栏、状态卡（2026-11-16 走查）
			tint.visible = false  # 手记开着时不压暗色调，免得看不清扉页
		tint.visible = true
		farm.canvas.visible = false
		journal_open = false
		farm.focused = false
